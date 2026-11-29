require "application_system_test_case"

class ClockTest < ApplicationSystemTestCase
  setup do
    EnergyX::Seed.call
    Capybara.enable_aria_label = true
  end

  def clock_text = find("#hud div[style*='font-size:28px']").text

  def step_index = find("#hud", visible: :all)["data-step-index"].to_i

  # Free play has no clock window, so every beat sends the chosen speed.
  def open_without_window
    execute_script("document.getElementById('demo').dispatchEvent(new CustomEvent('clock:window', { detail: { from: null, to: null } }))")
  end

  test "the clock runs, pauses and runs faster at 16x" do
    visit root_path
    start = clock_text
    assert_no_selector "#hud div[style*='font-size:28px']", exact_text: start, wait: 2

    click_on "Pause"
    assert_selector "button[aria-label='Play']"
    sleep 0.6
    paused = step_index
    sleep 1.4
    assert_equal paused, step_index
    assert_equal paused, find("#demo")["data-clock-index-value"].to_i

    open_without_window
    click_on "1×"
    click_on "Play"
    slow_start = step_index
    sleep 2
    slow = step_index - slow_start

    click_on "16×"
    assert_selector "#demo[data-clock-speed='16']"
    fast_start = step_index
    sleep 2
    fast = step_index - fast_start

    assert_operator slow, :>, 0
    assert_operator fast, :>, slow * 4
  end

  test "the page scales the stage and copies hud state onto demo" do
    visit root_path
    assert_selector "#demo[data-has-battery]"
    assert_match(/scale\(/, evaluate_script("document.getElementById('demo').style.transform"))
    first = step_index
    assert_selector "#demo:not([data-clock-index-value='#{first}'])", wait: 3
  end
end
