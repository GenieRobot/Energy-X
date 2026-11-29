require "test_helper"

class EnergyX::SnapshotTest < ActiveSupport::TestCase
  def snapshot
    EnergyX::Snapshot.new(JSON.parse(file_fixture("energy_x/snapshot.json").read))
  end

  test "the fixture loads" do
    assert_kind_of Hash, snapshot[:pool]
    assert_kind_of Integer, snapshot.dig(:pool, :stored_wh)
  end

  test "dig and [] accept strings or symbols" do
    assert_equal snapshot[:pool]["stored_wh"], snapshot.dig("pool", "stored_wh")
    assert_equal snapshot["pool"], snapshot[:pool]
    assert_equal snapshot.dig("run", "clock"), snapshot.dig(:run, :clock)
    assert_equal snapshot.dig("history", 0, "step"), snapshot.dig(:history, 0, :step)
  end
end
