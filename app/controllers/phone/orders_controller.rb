module Phone
  class OrdersController < ApplicationController
    PROVIDER = "jinius".freeze
    CUSTOMER = "Ελένη Γεωργίου".freeze
    EVENT_KEY = /\A[0-9a-zA-Z]{1,64}\z/

    def create
      offer = EnergyX::Packs.offers.map { |o| o.to_h.with_indifferent_access }.find { |o| o[:id] == params[:offer_id].to_s }
      event_key = params[:event_key].to_s
      return head :unprocessable_entity unless offer && EVENT_KEY.match?(event_key)

      @log = order(offer, event_key)
      @snapshot = EnergyX::Snapshot.new(EnergyX::ReadModel.call)
      @event_keys = Phone::JiniusScreenComponent::OFFERS.to_h { |o| [o[:id], SecureRandom.hex(8)] }
      render formats: :turbo_stream
    end

    private

    # The provider call runs outside any transaction; the pack order follows in Packs' own.
    def order(offer, event_key)
      operation = EnergyX::Providers::Operation.run(provider: PROVIDER, action: "order", event_key: event_key) do
        EnergyX::Providers::Jinius.order(offer: offer, customer: CUSTOMER, reference: event_key)
      end

      if operation.status == "completed"
        pack = PackOrder.find_by(provider_operation_id: operation.id) || place(operation, offer)
        route = operation.mode == "live" ? "Jinius API · #{operation.route}" : "POST Jinius API · order"
        { line1: "#{route} → #{operation.http_status || 201}",
          line2: "#{operation.reference} · #{pack.lot_ref} · shown in the Energy X app", ok: true }
      else
        { line1: "Jinius API · #{operation.status}#{" → #{operation.http_status}" if operation.http_status}",
          line2: "Nothing reserved", ok: false }
      end
    end

    # The adapter does not know the lot; the stored detail gains it so the read model shows "<offer> <kWh> kWh · <lot>".
    def place(operation, offer)
      pack = EnergyX::Packs.order!(run: Run.find_by!(slug: "demo"), offer_id: offer[:id], provider_operation: operation)
      operation.update!(detail: "#{operation.detail} · #{pack.lot_ref}")
      pack
    end
  end
end
