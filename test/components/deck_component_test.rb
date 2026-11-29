require "test_helper"

class DeckComponentTest < ViewComponent::TestCase
  test "renders ten labelled dots and the first slide label" do
    render_inline(DeckComponent.new)

    dots = page.all("button[aria-label^='Go to slide']")
    assert_equal 10, dots.size
    assert_equal "Go to slide 1: Solar for everyone", dots.first["aria-label"]
    assert_equal "Go to slide 10: The key to Cyprus", dots.last["aria-label"]
    assert_text "1 / 10 · Solar for everyone"
  end

  test "carries the slide table as JSON with the phone cues" do
    render_inline(DeckComponent.new)

    slides = JSON.parse(page.find("[data-deck-slides]", visible: :all)["data-deck-slides"])
    assert_equal %w[key waste fund night ledger city grid biz road close], slides.map { |s| s["id"] }
    assert_equal({ "app" => "jinius", "left" => 590 }, slides[3]["phone"])
    assert_nil slides[4]["window"]
  end

  test "has navigation, reset form and hidden free-play switcher" do
    render_inline(DeckComponent.new)

    assert_selector "button[aria-label='Previous slide']", text: "‹"
    assert_selector "button[aria-label='Next slide']", text: "›"
    assert_selector "form[action='/run/reset'] button", text: "Reset"
    assert_selector "[data-deck-target=switcher][style*='display:none']", visible: :all
    %w[Phone Project\ page New\ project Pool Ledger Business Smart\ City Blackout].each do |name|
      assert_selector "[data-deck-target=switcher] button", text: name, visible: :all
    end
  end
end
