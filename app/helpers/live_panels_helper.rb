# Turbo streams for every id marked "in advance streams" in the web contract.
module LivePanelsHelper
  def live_panel_streams(snapshot)
    safe_join([
      morph_stream("hud", HudComponent.new(snapshot:)),
      morph_stream("pool", PoolComponent.new(snapshot:)),
      morph_stream("charts", ChartsComponent.new(snapshot:)),
      morph_stream("waste-live", WasteSlideComponent.new(snapshot:)),
      morph_stream("project-page", ProjectPageComponent.new(snapshot:)),
      morph_stream("ledger", LedgerSlideComponent.new(snapshot:)),
      morph_stream("city", CitySlideComponent.new(snapshot:)),
      morph_stream("grid", GridSlideComponent.new(snapshot:)),
      morph_stream("status-line", StatusLineComponent.new(snapshot:)),
      morph_stream("phone-boc-progress", boc_progress(snapshot))
    ], "\n")
  end

  private

  def morph_stream(id, content)
    turbo_stream.replace(id, content, method: :morph)
  end

  # The progress card lives inside the BoC screen; render the screen and keep only that card.
  def boc_progress(snapshot)
    screen = render(Phone::BocScreenComponent.new(snapshot:, event_key: nil))
    Nokogiri::HTML5.fragment(screen).at_css("#phone-boc-progress").to_html.html_safe
  end
end
