require "test_helper"

class StaticSlidesTest < ViewComponent::TestCase
  test "key slide renders the headline and the three tiles" do
    render_inline KeySlideComponent.new

    assert_text "No roof? Everyone can now invest in solar."
    assert_text "INCLUSION"
    assert_text "EFFICIENCY"
    assert_text "CLIMATE"
  end

  test "business slide renders the money flow and the four numbers" do
    render_inline BusinessSlideComponent.new

    assert_text "How the money flows"
    assert_text "€1M"
    assert_text "€98k"
    assert_text "€200k revenue"
    assert_text "7.6%"
    assert_no_text "grant"
  end

  test "roadmap renders seven milestones ending with the joke" do
    render_inline RoadmapSlideComponent.new

    assert_text "Roadmap"
    milestones = [
      ["1", "Hackathon demo · real sandboxes, local chain"],
      ["2", "Found the company"],
      ["3", "Licences · storage, EnergyPass, tokens"],
      ["4", "First container next to a solar park"],
      ["5", "More projects · Category C"],
      ["6", "Energy X Fund · secondary token market"],
      ["7", "World domination (joke)"]
    ]
    milestones.each do |number, text|
      assert_text number
      assert_text text
    end
  end

  test "close slide renders the headline and the closing line" do
    render_inline CloseSlideComponent.new

    assert_text "Energy X is the key to"
    assert_text "I still don’t own a roof"
  end

  test "static slides take no arguments and render no inline opacity or pointer-events" do
    [KeySlideComponent, BusinessSlideComponent, RoadmapSlideComponent, CloseSlideComponent].each do |klass|
      html = render_inline(klass.new).to_html
      assert_no_match(/opacity:/, html, klass.name)
      assert_no_match(/pointer-events:/, html, klass.name)
    end
  end
end
