require "test_helper"

class Admin::NewProjectComponentTest < ViewComponent::TestCase
  test "panel has the admin badge, category and capacity selects and the launch button" do
    render_inline(Admin::NewProjectComponent.new)

    assert_selector "div#new-project"
    assert_text "ADMIN"
    assert_selector "select#acat option", count: 2
    assert_selector "select#acap option", count: 4
    assert_selector "select#acap option[value='20']", text: "20 MWh"
    assert_no_text "Solar system"
    assert_selector "button", text: "Launch project"
  end

  test "three site buttons per category" do
    render_inline(Admin::NewProjectComponent.new)

    assert_selector "[data-sites='B'] input[name=site]", count: 3
    assert_selector "[data-sites='B']", text: "Next to PV plant 3"
    assert_selector "[data-sites='C'] input[name=site]", count: 3
    assert_selector "[data-sites='C']", text: "Grid node A"
    assert_selector "[data-sites='C']", text: "Grid node B"
    assert_selector "[data-sites='C']", text: "Free site"
  end

  test "exactly one site is checked, in the first category, so the default launch is valid" do
    render_inline(Admin::NewProjectComponent.new)

    assert_selector "input[name=site][checked]", count: 1
    assert_selector "[data-sites='B'] input[name=site][checked][value='Next to PV plant 1']"
  end

  test "goal is capacity times 200,000 euro per MWh" do
    render_inline(Admin::NewProjectComponent.new)

    assert_selector "[data-preview='5']", text: "€1,000,000"
    assert_selector "[data-preview='20']", text: "€4,000,000"
  end
end
