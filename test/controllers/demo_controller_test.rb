require "test_helper"

class DemoControllerTest < ActionDispatch::IntegrationTest
  SLIDE_IDS = %w[key waste fund night ledger city grid biz road close].freeze

  setup { EnergyX::Seed.call }

  test "the page renders every slide, the phone, the hud and the ten dots" do
    get root_path

    assert_response :ok
    assert_select "main#demo[data-controller='deck clock'][data-deck-slide-value='1'][data-deck-mode-value='story']"
    assert_select "#demo[data-clock-index-value='192'][data-clock-url-value='/run/advance']"
    SLIDE_IDS.each { |id| assert_select "#demo [data-slide='#{id}']", minimum: 1 }
    assert_select "section[data-slide]", 9
    assert_select "#phone", 1
    assert_select "#phone-log", 1
    assert_select "#hud[data-step-index='192']", 1
    assert_select "[data-deck-target='dot']", 10
    assert_select "#twin img", 3
    assert_select "#phone [data-phone-screen]", 3
    assert_select "footer #status-line + .deck"
  end

  test "every live stream target exists once on the page" do
    get root_path

    RunsControllerTest::LIVE_IDS.each { |id| assert_select "##{id}", 1 }
  end

  test "each render carries fresh phone event keys" do
    get root_path
    first = css_select("input[name='event_key']").map { |input| input["value"] }
    get root_path
    second = css_select("input[name='event_key']").map { |input| input["value"] }

    assert_equal 4, first.uniq.size
    assert_empty first & second
  end
end
