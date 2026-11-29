require "application_system_test_case"

# The golden walkthrough of the pitch: ten slides with ›, invest from the phone,
# reserve a pack, the ledger checks, a grid fault, and free play at the end.
class DemoWalkthroughTest < ApplicationSystemTestCase
  setup do
    @modes = %w[BOC JINIUS NOKIA CHAIN].to_h { |name| ["ENERGY_X_#{name}_MODE", ENV["ENERGY_X_#{name}_MODE"]] }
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

  test "the ten slides of the pitch, with the phone, a fault and free play" do
    visit "/"

    assert_slide 1
    assert_text "No roof?"

    next_slide 2
    assert_text "Curtailment right now"

    next_slide 3
    assert_phone_at_rest
    within("#project-page") { assert_text "Open · waiting for the first investor" }
    within("#phone") do
      click_on "Invest · mock"
      assert_selector "[data-phone-screen='boc']", visible: true
      click_on "Invest €250"
    end
    within("#project-page") do
      assert_text "Created · payment"
      assert_text "Funded", wait: 10
    end

    next_slide 4
    assert_phone_at_rest app: "jinius"
    within("#phone-jinius-offers") do
      find(:xpath, ".//span[normalize-space()='Home evening']/ancestor::div[.//button][1]").click_on "Reserve"
    end
    within("#pool") { assert_text "EnergyPass reserved", wait: 15 }

    next_slide 5
    within("[data-slide='ledger']") { assert_selector :xpath, ".//*[normalize-space(text())='OK']", count: 3 }

    next_slide 6
    next_slide 7
    within("[data-slide='grid']") do
      click_on "Simulate grid failure"
      assert_text "SUPPLY RESTORED", wait: 15
    end

    next_slide 8
    assert_text "How the money flows"
    next_slide 9
    within("[data-slide='road']") { assert_text "Roadmap" }
    next_slide 10
    assert_text "Energy X is the key to"

    click_on "Next slide"
    assert_selector "#demo[data-deck-mode-value='free']"
    assert_selector "[data-deck-target='switcher']", visible: true
    assert_no_selector "#status-line", visible: true
    assert_selector "[data-deck-target='free']", count: 8, visible: true

    click_on "Phone"
    assert_selector "[data-deck-target='free'][aria-pressed='true']", text: "Phone"
    within("#phone") { click_on "Put away" }
    assert_selector "[data-deck-target='free'][aria-pressed='false']", text: "Phone"

    click_on "New project"
    click_on "Launch project"
    assert_selector "#project-page", text: "EX-02-B", visible: :all, wait: 10
  end

  private

  def next_slide(number)
    click_on "Next slide"
    assert_slide number
  end

  # The phone rises with a tilt; a click during the animation lands beside the button.
  def assert_phone_at_rest(app: nil)
    assert_selector app ? "#phone[data-phone-state='open'][data-phone-app='#{app}']" : "#phone[data-phone-state='open']"
    page.document.synchronize do
      running = evaluate_script("document.getElementById('phone').getAnimations({ subtree: true }).filter((a) => a.playState === 'running').length")
      raise Capybara::ExpectationNotMet, "phone still animating" unless running.zero?
    end
  end

  def assert_slide(number)
    assert_selector "#demo[data-deck-slide-value='#{number}']"
  end
end
