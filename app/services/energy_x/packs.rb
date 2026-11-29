module EnergyX
  # EnergyPass packs: the offers a customer can order from the phone, and the
  # crowd of Jinius customers who reserve more packs once a pack is seeded.
  module Packs
    OFFERS_PATH = Rails.root.join("config/energy_x/offers.json")
    CUSTOMER_NAME = "Ελένη".freeze
    CROWD_WH_PER_UNIT = 90_000_000
    CROWD_WH_PER_CUSTOMER = 225_000

    module_function

    def offers
      JSON.parse(File.read(OFFERS_PATH))
    end

    # Reserves one pack for the customer. Writes nothing for an unknown offer.
    def order!(run:, offer_id:, provider_operation: nil)
      offer = offers.find { |candidate| candidate["id"] == offer_id }
      raise ArgumentError, "unknown offer #{offer_id}" unless offer

      wh = offer["wh_month"]
      PackOrder.transaction do
        run.lock!
        lot_ref = format("lot-%06d", PackOrder.where(kind: "you").count + 1)
        order = PackOrder.create!(
          kind: "you", customers: 1, offer_id: offer["id"], wh_month: wh,
          lot_ref: lot_ref, provider_operation: provider_operation
        )

        state = run.state
        run.update!(state: state.merge(
          "ert" => state["ert"] + wh,
          "ert_issued" => state["ert_issued"] + wh,
          "pack_wh" => state["pack_wh"] + wh,
          "pack_customers" => state["pack_customers"] + 1,
          "pack_seeded" => true
        ))

        text = "#{CUSTOMER_NAME} · #{offer['name']} · +#{kwh_text(wh)} kWh a month · #{lot_ref}"
        Audit.record(kind: "Reservation", text: text, step: run.step_index)
        LedgerEvent.create!(step: run.step_index, kind: "Reservation", text: text)
        order
      end
    end

    # One beat of crowd demand: once a pack is seeded, the crowd reserves up to
    # 90 MWh per unit, drawing from the run's PRNG. Does nothing otherwise.
    def crowd_step!(run:)
      PackOrder.transaction do
        run.lock!
        state = run.state
        target = state["units"] * CROWD_WH_PER_UNIT
        if state["pack_seeded"] && state["pack_wh"] < target
          prng = Prng.new(state["prng"])
          add = [target - state["pack_wh"], (target / 8.0 * (0.7 + 0.6 * prng.rand)).round].min
          customers = [1, (add + CROWD_WH_PER_CUSTOMER / 2) / CROWD_WH_PER_CUSTOMER].max

          PackOrder.create!(
            kind: "crowd", customers: customers, offer_id: nil, wh_month: add,
            lot_ref: format("crowd-%06d", PackOrder.where(kind: "crowd").count + 1)
          )
          run.update!(state: state.merge(
            "pack_wh" => state["pack_wh"] + add,
            "pack_customers" => state["pack_customers"] + customers,
            "prng" => prng.state
          ))

          tenths = (add + 50_000) / 100_000
          LedgerEvent.create!(
            step: run.step_index, kind: "Reservation",
            text: "#{customers} more customers · +#{tenths / 10}.#{tenths % 10} MWh a month via Jinius"
          )
        end
      end
    end

    def kwh_text(wh)
      (wh / 1000).to_s.gsub(/\B(?=(\d{3})+(?!\d))/, ",")
    end
  end
end
