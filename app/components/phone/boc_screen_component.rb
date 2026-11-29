module Phone
  class BocScreenComponent < ApplicationComponent
    AMOUNTS = [50, 250, 1000].freeze
    DEFAULT_AMOUNT = 250

    attr_reader :event_key

    def initialize(snapshot:, event_key:, declined: nil)
      super()
      @snapshot = snapshot
      @event_key = event_key
      @declined = declined
    end

    def project
      @snapshot.dig("project") || {}
    end

    def boc
      @snapshot.dig("api", "boc")
    end

    def project_live?
      project["status"] == "live"
    end

    def badge_style
      if boc["mode"] == "live"
        "padding:3px 7px;border-radius:4px;background:#E5F4EE;color:#0E6B5A;font-size:10px;font-weight:700;letter-spacing:.6px"
      else
        "padding:3px 7px;border-radius:4px;background:#5A4512;color:#FFD983;font-size:10px;font-weight:700;letter-spacing:.6px"
      end
    end

    def chip_style(amount)
      chosen = amount == DEFAULT_AMOUNT
      "height:46px;border-radius:10px;border:1px solid #0E6B5A;background:#{chosen ? '#0E6B5A' : '#FFFFFF'};color:#{chosen ? '#FFFFFF' : '#14212B'};font-weight:700;font-size:15px;cursor:pointer;display:flex;align-items:center;justify-content:center;position:relative"
    end

    def declined?
      @declined.present?
    end

    def declined_text
      @declined
    end

    def show_result?
      boc.present? && !declined?
    end

    def completed?
      boc["status"] == "completed"
    end

    def eleni_tokens
      number_with_delimiter(@snapshot.dig("eleni", "tokens").to_i)
    end

    def other_head
      "Not completed · #{boc['status']}"
    end

    def other_note
      parts = [ ("HTTP #{boc['http_status']}" if boc["http_status"]), (boc["reference"].presence), mode_badge(boc["mode"]) ]
      parts << boc["error"] if boc["error"].present?
      parts.compact.join(" · ")
    end

    def result_head
      "#{project_live? ? 'Confirmed' : 'Reserved'} · #{eur(boc['amount_cents'])} · #{boc['reference']}"
    end

    def result_note
      if project_live?
        "#{number_with_delimiter(boc['amount_cents'] / 100)} tokens minted to your wallet"
      else
        "Held in custody at Bank of Cyprus until the project is funded"
      end
    end
  end
end
