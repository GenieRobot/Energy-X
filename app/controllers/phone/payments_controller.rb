module Phone
  class PaymentsController < ApplicationController
    AMOUNTS_EUR = [50, 250, 1000].freeze
    EVENT_KEY = /\A[0-9a-zA-Z]{1,64}\z/
    PROVIDER = "boc".freeze

    def create
      amount_eur = Integer(params[:amount_eur].to_s, exception: false)
      event_key = params[:event_key].to_s
      return head :unprocessable_entity unless AMOUNTS_EUR.include?(amount_eur) && EVENT_KEY.match?(event_key)

      amount_cents = amount_eur * 100
      project = EnergyX::Funding.focus_project
      replay = ProviderOperation.exists?(provider: PROVIDER, event_key: event_key)

      if !replay && (project.nil? || project.status != "funding" || amount_cents > project.goal_cents - project.raised_cents)
        @log = declined_log(project)
      else
        @log = pay(project, amount_cents, event_key)
      end

      @snapshot = EnergyX::Snapshot.new(EnergyX::ReadModel.call)
      @event_key = SecureRandom.hex(8)
      render formats: :turbo_stream
    end

    private

    def declined_log(project)
      text = project ? "Declined · amount would exceed the project target" : "Declined · no open project"
      { line1: text, line2: "No payment made · nothing changed", ok: false }
    end

    # The provider call runs outside any transaction; the contribution follows in Funding's own.
    def pay(project, amount_cents, event_key)
      operation = EnergyX::Providers::Operation.run(provider: PROVIDER, action: "payment", event_key: event_key, amount_cents: amount_cents) do
        EnergyX::Providers::Boc.pay(amount_cents: amount_cents, end_to_end_id: event_key, details: "Energy X #{project.code}")
      end

      if operation.status == "completed"
        unless Contribution.exists?(provider_operation_id: operation.id)
          EnergyX::Funding.contribute!(project: project, who: "Ελένη (you)", kind: "you", amount_cents: amount_cents, provider_operation: operation)
        end
        { line1: "POST Bank of Cyprus API · /v1/payments → #{operation.http_status || 201} Created",
          line2: "payment #{operation.reference} · held in custody", ok: true }
      elsif %w[pending unknown].include?(operation.status)
        { line1: "Bank of Cyprus API · pending — check before retrying", line2: operation.reference.presence || event_key, ok: false }
      else
        { line1: "Bank of Cyprus API · #{operation.http_status} #{operation.error}".strip, line2: "No payment made · nothing changed", ok: false }
      end
    end
  end
end
