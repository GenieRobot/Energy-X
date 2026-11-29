require "test_helper"

class RunsControllerTest < ActionDispatch::IntegrationTest
  LIVE_IDS = %w[hud pool charts waste-live project-page ledger city grid status-line phone-boc-progress].freeze

  setup { EnergyX::Seed.call }

  def run_row = Run.find_by!(slug: "demo")

  def stream_targets
    Nokogiri::HTML5.fragment(response.body).css("turbo-stream").map { |stream| stream["target"] }
  end

  test "advance with the current index moves the run and streams every live panel" do
    index = run_row.step_index
    post run_advance_path, params: { steps: 4, expected_index: index, slide: 1 }

    assert_response :ok
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_equal LIVE_IDS.sort, stream_targets.sort
    assert Nokogiri::HTML5.fragment(response.body).css("turbo-stream").all? { |stream| stream["method"] == "morph" }
    assert_equal index + 4, run_row.step_index
  end

  test "advance publishes beat_committed with the new step index" do
    index = run_row.step_index
    payloads = []
    callback = ->(*, payload) { payloads << payload }
    ActiveSupport::Notifications.subscribed(callback, "energy_x.beat_committed") do
      post run_advance_path, params: { steps: 2, expected_index: index }
    end

    assert_equal [ { step_index: index + 2 } ], payloads
  end

  test "a stale index answers 409 with the streams and does not move the run" do
    index = run_row.step_index
    post run_advance_path, params: { steps: 4, expected_index: index - 1 }

    assert_response :conflict
    assert_equal LIVE_IDS.sort, stream_targets.sort
    assert_equal index, run_row.step_index
  end

  test "steps above 16 are clamped to 16" do
    index = run_row.step_index
    post run_advance_path, params: { steps: 99, expected_index: index }

    assert_equal index + 16, run_row.step_index
  end

  test "slide 3 creates the demo project once" do
    assert_difference -> { Project.count }, 1 do
      post run_advance_path, params: { steps: 1, expected_index: run_row.step_index, slide: 3 }
      post run_advance_path, params: { steps: 1, expected_index: run_row.step_index, slide: 4 }
    end
    assert_equal "funding", Project.sole.status
  end

  test "slides before 3 create no project" do
    assert_no_difference -> { Project.count } do
      post run_advance_path, params: { steps: 1, expected_index: run_row.step_index, slide: 2 }
    end
  end

  test "reset returns the run to step 192" do
    post run_advance_path, params: { steps: 8, expected_index: run_row.step_index }
    post run_reset_path

    assert_response :ok
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_equal 192, run_row.step_index
  end

  test "blackout sets the fault phase" do
    post run_blackout_path

    assert_response :ok
    assert_equal "fault", run_row.state.dig("blackout", "phase")
    assert_includes stream_targets, "grid"
  end

  test "finish_funding makes the demo project live" do
    post run_finish_funding_path

    assert_response :ok
    assert_equal "live", Project.sole.status
    assert_equal "live", Nokogiri::HTML5.fragment(response.body).at_css("#project-page")["data-project-status"]
  end
end
