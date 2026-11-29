require "test_helper"

class EnergyX::ChainSyncTest < ActiveSupport::TestCase
  Sync = EnergyX::ChainSync

  setup do
    Sync.subscribe!
    @project = Project.create!(code: "EX-01-B", slug: "ex-01-b", name: "Solar-side battery", category: "B",
                               site: "Next to PV plant 1", capacity_wh: 5_000_000, goal_cents: 100_000_000,
                               token_id: 1, status: "live")
    23.times do |i|
      @project.contributions.create!(who: "holder #{i}", kind: "citizen", amount_cents: 250_00 + i * 100,
                                     wallet: "0x" + format("%040x", i + 1))
    end
    @sent = []
    @available = true
    @fail = false
    sent = @sent
    me = self
    @chain = Module.new do
      const_set(:Error, EnergyX::Chain::Error)
      define_singleton_method(:available?) { me.instance_variable_get(:@available) }
      define_singleton_method(:mint!) do |to:, token_id:, amount:|
        raise EnergyX::Chain::Error, "boom" if me.instance_variable_get(:@fail)
        sent << [ :mint, to, token_id, amount ]
        { tx_hash: "0x" + "ab" * 32, block_number: sent.size }
      end
      define_singleton_method(:anchor!) do |digest_hex:|
        sent << [ :anchor, digest_hex ]
        { tx_hash: "0x" + "cd" * 32, block_number: 99 }
      end
    end
    Sync.const_set(:Chain, @chain)
  end

  teardown { Sync.send(:remove_const, :Chain) }

  def go_live
    ActiveSupport::Notifications.instrument("energy_x.project_live", project_id: @project.id)
  end

  test "project_live creates one mint row per contribution, once" do
    go_live
    go_live
    assert_equal 23, ChainOp.where(kind: "mint").count
    first = @project.contributions.order(:id).first
    op = ChainOp.find_by!(dedupe_key: "mint:#{first.id}")
    assert_equal({ "wallet" => first.wallet, "token_id" => 1, "euros" => 250 }, op.payload)
    assert_equal "pending", op.status
  end

  test "hour_anchored creates one anchor row once" do
    2.times { ActiveSupport::Notifications.instrument("energy_x.hour_anchored", audit_seq: 7, digest_hex: "ab" * 32) }
    assert_equal 1, ChainOp.where(kind: "anchor", dedupe_key: "anchor:7").count
  end

  test "drain confirms in id order up to the limit and never resends" do
    go_live
    assert_equal 5, Sync.drain(limit: 5)
    assert_equal 5, @sent.size
    assert_equal ChainOp.order(:id).limit(5).map { |o| o.payload["wallet"] }, @sent.map { |s| s[1] }
    confirmed = ChainOp.where(status: "confirmed")
    assert_equal 5, confirmed.count
    assert confirmed.all? { |o| o.tx_hash.present? && o.block_number.present? }
    assert_equal 18, Sync.drain
    assert_equal 0, Sync.drain
    assert_equal 23, @sent.size
  end

  test "drain sends anchors" do
    ActiveSupport::Notifications.instrument("energy_x.hour_anchored", audit_seq: 3, digest_hex: "ef" * 32)
    assert_equal 1, Sync.drain
    assert_equal [ [ :anchor, "ef" * 32 ] ], @sent
  end

  test "beat_committed drains" do
    go_live
    ActiveSupport::Notifications.instrument("energy_x.beat_committed", step_index: 4)
    assert_equal 23, ChainOp.where(status: "confirmed").count
  end

  test "unavailable chain returns 0 and leaves rows pending" do
    go_live
    @available = false
    assert_equal 0, Sync.drain
    assert_equal 23, ChainOp.where(status: "pending").count
    assert_empty @sent
  end

  test "three errors mark a row failed" do
    ActiveSupport::Notifications.instrument("energy_x.hour_anchored", audit_seq: 1, digest_hex: "11" * 32)
    go_live
    @fail = true
    2.times { Sync.drain(limit: 1) }
    op = ChainOp.where(kind: "mint").order(:id).first
    assert_equal [ 2, "pending" ], [ op.attempts, op.status ]
    Sync.drain(limit: 1)
    assert_equal [ 3, "failed" ], [ op.reload.attempts, op.status ]
    @fail = false
    Sync.drain
    assert_equal "failed", op.reload.status
  end
end
