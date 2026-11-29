require "test_helper"

class PhoneTest < ViewComponent::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [1600, 900]

  PROBE = <<~HTML.html_safe
    <section data-phone-screen="home"><button type="button" data-action="phone#app" data-phone-app-param="boc">BoC</button></section>
    <section data-phone-screen="boc" hidden>BoC screen</section>
  HTML

  # Capybara 3.40 resets Chrome with a CDP origin of "*", which Chrome 158 rejects.
  # Each test visits its own page, so the reset is skipped.
  def after_teardown
    Capybara.current_session.instance_variable_set(:@touched, false)
    super
  end

  def open_phone(detail)
    page.execute_script("document.dispatchEvent(new CustomEvent('phone:open', {detail: #{detail.to_json}}))")
  end

  test "phone:open opens the phone on the requested app and position" do
    with_rendered_component_path(render_inline(PhoneComponent.new) { PROBE }, layout: "application") do |path|
      visit path
      assert_selector "#phone[data-phone-state=hidden]", visible: :all
      open_phone(app: "boc", left: 70)
      assert_selector "#phone[data-phone-state=open][data-phone-app=boc]"
      assert_equal "70px", page.evaluate_script("document.getElementById('phone').style.left")
    end
  end

  test "Escape closes the phone" do
    with_rendered_component_path(render_inline(PhoneComponent.new) { PROBE }, layout: "application") do |path|
      visit path
      open_phone(app: "home", left: 590)
      assert_selector "#phone[data-phone-state=open]"
      find("#phone button", text: "Home").send_keys(:escape)
      assert_selector "#phone[data-phone-state=hidden]", visible: :all
    end
  end

  test "Escape closes the phone when the focus is outside it" do
    with_rendered_component_path(render_inline(PhoneComponent.new) { PROBE }, layout: "application") do |path|
      visit path
      open_phone(app: "home", left: 590)
      assert_selector "#phone[data-phone-state=open]"
      find("body").send_keys(:escape)
      assert_selector "#phone[data-phone-state=hidden]", visible: :all
    end
  end

  test "Put away closes and Home returns to the home app" do
    with_rendered_component_path(render_inline(PhoneComponent.new) { PROBE }, layout: "application") do |path|
      visit path
      open_phone(app: "boc", left: 70)
      assert_selector "#phone[data-phone-state=open]"
      sleep 1.5 # the phone rises with a tilt; a click during the animation can land beside the key
      click_button "Home"
      assert_selector "#phone[data-phone-app=home]"
      click_button "Put away"
      assert_selector "#phone[data-phone-state=hidden]", visible: :all
    end
  end

  test "PHONE_MOTION carries the contract values" do
    with_rendered_component_path(render_inline(PhoneComponent.new) { PROBE }, layout: "application") do |path|
      visit path
      ms = page.evaluate_async_script(<<~JS)
        const done = arguments[arguments.length - 1]
        import("controllers/phone_motion_controller").then((m) => done([m.PHONE_MOTION.rise[0].ms, m.PHONE_MOTION.tilt.ms, m.PHONE_MOTION.drop.ms]))
      JS
      assert_equal [280, 820, 340], ms
    end
  end

  test "Tab reaches Home and Put away" do
    with_rendered_component_path(render_inline(PhoneComponent.new) { PROBE }, layout: "application") do |path|
      visit path
      open_phone(app: "home", left: 70)
      assert_selector "#phone[data-phone-state=open]"
      find("#phone button", text: "BoC").send_keys(:tab)
      assert_equal "Home", page.evaluate_script("document.activeElement.textContent.trim()")
      page.driver.browser.action.send_keys(:tab).perform
      assert_equal "Put away", page.evaluate_script("document.activeElement.textContent.trim()")
    end
  end
end
