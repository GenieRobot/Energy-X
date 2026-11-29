require "test_helper"

class EnergyX::FundingTest < ActiveSupport::TestCase
  setup do
    @run = Run.create!(slug: "demo", step_index: 30, state: {})
    @project = EnergyX::Funding.ensure_demo_project!
  end

  def lives
    events = []
    sub = ActiveSupport::Notifications.subscribe("energy_x.project_live") { |*, payload| events << payload }
    yield
    events
  ensure
    ActiveSupport::Notifications.unsubscribe(sub)
  end

  test "demo project and focus" do
    assert_equal "EX-01-B", @project.code
    assert_equal "ex-01-b", @project.slug
    assert_equal "Solar-side battery · Next to PV plant 1", @project.name
    assert_equal 100_000_000, @project.goal_cents
    assert_equal 1, @project.token_id
    assert_equal @project, EnergyX::Funding.focus_project
    assert_equal @project, EnergyX::Funding.ensure_demo_project!
    assert_equal 1, AuditRecord.where(kind: "ProjectCreated").count
  end

  test "category C project name and goal" do
    c = EnergyX::Funding.create_project!(category: "C", capacity_wh: 10_000_000, site: "Dhekelia")
    assert_equal "EX-02-C", c.code
    assert_equal "Grid-side battery · Dhekelia", c.name
    assert_equal 200_000_000, c.goal_cents
  end

  test "crowd does nothing before a you contribution, then funds exactly to the goal" do
    EnergyX::Funding.crowd_step!(run: @run)
    assert_equal 0, @project.reload.raised_cents

    EnergyX::Funding.contribute!(project: @project, who: "Ελένη", kind: "you", amount_cents: 25_000)
    assert @project.reload.seeded
    assert_equal 250, @run.reload.state["eleni_tokens"]
    assert_equal "Ελένη · €250 reserved · EX-01-B", LedgerEvent.find_by(kind: "Contribution").text

    events = lives do
      12.times do
        EnergyX::Funding.crowd_step!(run: @run)
        assert_operator @project.reload.raised_cents, :<=, 100_000_000
      end
    end
    @project.reload
    assert_equal 100_000_000, @project.raised_cents
    assert_equal "live", @project.status
    assert_equal @project.contributions.count, @project.holders_count
    assert_equal 1, @run.reload.state["units"]
    assert_equal 1, AuditRecord.where(kind: "Mint").count
    assert_equal 1, LedgerEvent.where(kind: "Live").count
    assert_equal [ { project_id: @project.id } ], events
    assert EnergyX::Audit.intact?
  end

  test "refuses above the remaining amount and after live, writing nothing" do
    assert_raises(EnergyX::Funding::Refused) do
      EnergyX::Funding.contribute!(project: @project, who: "Ελένη", kind: "you", amount_cents: 100_000_001)
    end
    assert_equal 0, Contribution.count
    assert_equal 0, @project.reload.raised_cents

    EnergyX::Funding.contribute!(project: @project, who: "Ελένη", kind: "you", amount_cents: 100_000_000)
    assert_equal "live", @project.reload.status
    before = AuditRecord.count
    assert_raises(EnergyX::Funding::Refused) do
      EnergyX::Funding.contribute!(project: @project, who: "Μαρία", kind: "citizen", amount_cents: 1_000)
    end
    assert_equal before, AuditRecord.count
    assert_equal 1, Contribution.count
  end

  test "finish! on an unseeded project makes it live" do
    refute @project.seeded
    EnergyX::Funding.finish!(run: @run)
    assert_equal "live", @project.reload.status
    assert_equal 100_000_000, @project.raised_cents
    assert_equal 1, @run.reload.state["units"]
  end

  test "wallets are 42 characters and stable per name" do
    a = EnergyX::Funding.contribute!(project: @project, who: "Μαρία", kind: "citizen", amount_cents: 1_000)
    b = EnergyX::Funding.contribute!(project: @project, who: "Μαρία", kind: "citizen", amount_cents: 1_000)
    assert_equal 42, a.wallet.length
    assert_match(/\A0x\h{40}\z/, a.wallet)
    assert_equal a.wallet, b.wallet
  end
end
