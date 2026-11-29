module Phone
  class JiniusScreenComponent < ApplicationComponent
    OFFERS = [
      { id: "pkg-home-150kwh", name: "Home evening", what: "150 kWh a month · 18:00–23:00" },
      { id: "pkg-home-300kwh", name: "Home plus", what: "300 kWh a month · any time after sunset" },
      { id: "pkg-biz-1mwh", name: "Business", what: "1 MWh a month · evening opening hours" }
    ].freeze

    def initialize(snapshot:, event_keys:)
      super()
      @snapshot = snapshot
      @event_keys = event_keys
    end

    def jinius
      @snapshot.dig("api", "jinius")
    end

    def reserved_kwh
      kwh(@snapshot.dig("eleni", "ert_wh"))
    end

    def badge_style
      if jinius["mode"] == "live"
        "padding:3px 7px;border-radius:4px;background:#E5F4EE;color:#0E6B5A;font-size:10px;font-weight:700;letter-spacing:.6px"
      else
        "padding:3px 7px;border-radius:4px;background:#5A4512;color:#FFD983;font-size:10px;font-weight:700;letter-spacing:.6px"
      end
    end

    # Ελένη's newest lot for the offer, from her own pack orders.
    def lot_for(offer)
      mine = @snapshot.dig("packs", "mine") || []
      mine.reverse.find { |order| order["offer_id"] == offer[:id] }&.dig("lot_ref")
    end

    def event_key_for(offer)
      @event_keys.fetch(offer[:id])
    end
  end
end
