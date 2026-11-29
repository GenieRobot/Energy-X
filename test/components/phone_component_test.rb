require "test_helper"

class PhoneComponentTest < ViewComponent::TestCase
  test "renders the dialog root hidden on the home app" do
    render_inline(PhoneComponent.new)

    phone = page.find("#phone")
    assert_equal "dialog", phone[:role]
    assert_equal "Phone mockup with two mock apps", phone["aria-label"]
    assert_equal "hidden", phone["data-phone-state"]
    assert_equal "home", phone["data-phone-app"]
  end

  test "renders 24 depth layers" do
    render_inline(PhoneComponent.new)

    assert_selector "#phone .ph-layer", count: 24
  end

  test "renders Home and Put away buttons" do
    render_inline(PhoneComponent.new)

    assert_selector "#phone button", text: "Home"
    assert_selector "#phone button", text: "Put away"
  end

  test "renders the initial two line log" do
    render_inline(PhoneComponent.new)

    assert_selector "#phone-log", text: "No request sent yet"
    assert_selector "#phone-log", text: "Requests go to the Bank of Cyprus and Jinius APIs"
  end

  test "yields its content into the screen area" do
    render_inline(PhoneComponent.new) { '<div id="screen-probe">hello</div>'.html_safe }

    assert_selector "#phone .ph-screen #screen-probe", text: "hello"
  end
end
