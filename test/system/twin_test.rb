require "application_system_test_case"

# The live 3D island (opt-in): the twin controller mounts a scene module over the images,
# forwards slide cues, and falls back to the images when the module fails.
class TwinTest < ApplicationSystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1600, 900 ] do |options|
    %w[--use-gl=angle --use-angle=swiftshader --enable-unsafe-swiftshader --ignore-gpu-blocklist].each { |arg| options.add_argument(arg) }
    options.add_option("goog:loggingPrefs", { browser: "ALL" })
  end

  setup do
    @modes = %w[BOC JINIUS NOKIA CHAIN].to_h { |name| [ "ENERGY_X_#{name}_MODE", ENV["ENERGY_X_#{name}_MODE"] ] }
    @modes.each_key { |key| ENV[key] = "simulated" }
    EnergyX::Seed.call
    EnergyX::Funding.ensure_demo_project!
    @aria_label = Capybara.enable_aria_label
    Capybara.enable_aria_label = true
  end

  teardown do
    @modes.each { |key, value| ENV[key] = value }
    Capybara.enable_aria_label = @aria_label
  end

  STAND_IN = <<~JS.freeze
    window.twinCalls = [];
    export function mount(element) { window.twinCalls.push({ name: "mount", tag: element.tagName }) }
    export function cue(detail) { window.twinCalls.push({ name: "cue", slide: detail.slide }) }
    export function setMinute(minute) { window.twinCalls.push({ name: "setMinute", minute }) }
    export function setUnits() {}
    export function setBlackout() {}
  JS

  THROWING = <<~JS.freeze
    export function mount() { throw new Error("no scene") }
    export function cue() {}
  JS

  def attach_twin(source)
    page.execute_script(<<~JS, source)
      const url = URL.createObjectURL(new Blob([arguments[0]], { type: "text/javascript" }));
      const twin = document.getElementById("twin");
      twin.setAttribute("data-twin-module-value", url);
      twin.setAttribute("data-twin-3d", "on");
      twin.setAttribute("data-controller", "twin");
    JS
  end

  def calls(name) = page.evaluate_script("(window.twinCalls || []).filter((c) => c.name === '#{name}')")

  test "without the switch the page keeps its images and has no canvas" do
    visit "/"
    assert_selector "#demo[data-deck-slide-value='1']"
    assert_no_selector "#twin[data-controller]"
    assert_no_selector "#twin canvas"
    assert_selector "#twin img", visible: :all, minimum: 1
  end

  test "a stand-in scene is mounted on a canvas and a slide change calls cue with the slide id" do
    visit "/"
    assert_selector "#demo[data-deck-slide-value='1']"
    attach_twin(STAND_IN)

    assert_selector "#twin[data-twin-live] canvas"
    assert_equal "CANVAS", calls("mount").first["tag"]
    assert_equal "key", calls("cue").last["slide"]
    assert calls("setMinute").any?

    click_button "Next slide"
    assert_selector "#demo[data-deck-slide-value='2']"
    assert_equal "waste", calls("cue").last["slide"]
  end

  test "a scene that throws on mount leaves the images visible" do
    visit "/"
    assert_selector "#demo[data-deck-slide-value='1']"
    attach_twin(THROWING)

    assert_no_selector "#twin canvas"
    assert_no_selector "#twin[data-twin-live]"
    visible = page.evaluate_script("[...document.querySelectorAll('#twin img')].filter((img) => img.style.opacity === '1').length")
    assert_equal 1, visible
  end

  test "the real page with ?twin=3d draws the island without console errors" do
    visit "/?twin=3d"
    assert_selector "#twin[data-twin-3d='on'][data-twin-live] canvas"
    size = page.evaluate_script("(() => { const c = document.querySelector('#twin canvas'); return [c.width, c.height, c.clientWidth, c.clientHeight] })()")
    assert size.all?(&:positive?), "canvas has no size: #{size.inspect}"

    click_button "Next slide"
    assert_selector "#demo[data-deck-slide-value='2']"
    assert_selector "#twin[data-twin-live] canvas"

    severe = page.driver.browser.logs.get(:browser).select { |entry| entry.level == "SEVERE" }
    script_errors = severe.reject { |entry| entry.message.include?("Failed to load resource") }
    assert_empty script_errors.map(&:message)
  end
end
