require "test_helper"

# Chrome 158 rejects Capybara 3.40's wildcard origin in its between-test storage reset.
Capybara::Selenium::Driver::ChromeDriver.prepend(Module.new do
  def execute_cdp(command, **params)
    return if command == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super
  end
end)

class DeckTest < ActionDispatch::SystemTestCase
  include ViewComponent::SystemTestHelpers

  # ViewComponent::TestHelpers replaces `page` with a static node; system tests need the browser session.
  def page = Capybara.current_session

  driven_by :selenium, using: :headless_chrome, screen_size: [ 1600, 900 ]

  setup { Capybara.enable_aria_label = true }

  def open_deck(project_status: "none")
    html = <<~HTML
      <div id="demo" data-controller="deck" data-deck-slide-value="1" data-deck-mode-value="story">
        <div id="twin"></div>
        <div id="hud" data-minute="720"></div>
        <div id="project-page" data-project-status="#{project_status}"></div>
        <div id="phone" data-phone-state="hidden"></div>
        <footer>#{ApplicationController.render(DeckComponent.new, layout: false)}</footer>
      </div>
    HTML
    with_rendered_component_path(Nokogiri::HTML5.fragment(html), layout: "application") do |path|
      visit path
      assert_selector "#demo[data-deck-slide-value='1']"
      record_events
      yield
    end
  end

  def record_events
    page.execute_script(<<~JS)
      window.seen = [];
      ["twin:cue", "phone:open", "phone:close", "clock:window"].forEach((name) =>
        document.addEventListener(name, (e) => window.seen.push({ name, detail: e.detail })))
    JS
  end

  def seen(name) = page.evaluate_script("window.seen.filter((e) => e.name === '#{name}')")

  test "next moves from slide 1 to 2 and updates label and value" do
    open_deck do
      click_button "Next slide"
      assert_selector "#demo[data-deck-slide-value='2']"
      assert_text "2 / 10 · Wasted sun"
      assert_equal "waste", seen("twin:cue").last["detail"]["slide"]
      assert_equal({ "from" => 11, "to" => 13.5 }, seen("clock:window").last["detail"])
    end
  end

  test "past slide ten enters free play and shows the switcher, previous returns to slide ten" do
    open_deck do
      11.times { click_button "Next slide" }
      assert_selector "#demo[data-deck-mode-value='free']"
      assert_button "Project page"
      assert_text "Free play"
      click_button "Previous slide"
      assert_selector "#demo[data-deck-mode-value='story'][data-deck-slide-value='10']"
      assert_no_button "Project page"
    end
  end

  test "phone cues fire on slides 3 and 4" do
    open_deck do
      2.times { click_button "Next slide" }
      assert_selector "#demo[data-deck-slide-value='3']"
      assert_equal({ "app" => "home", "left" => 70 }, seen("phone:open").last["detail"])
      click_button "Next slide"
      assert_equal({ "app" => "jinius", "left" => 590 }, seen("phone:open").last["detail"])
      closes = seen("phone:close").size
      click_button "Next slide"
      assert_equal closes + 1, seen("phone:close").size
    end
  end

  test "dots jump to a slide" do
    open_deck do
      click_button "Go to slide 7: Grid resilience (bonus)"
      assert_text "7 / 10 · Grid resilience (bonus)"
    end
  end
end
