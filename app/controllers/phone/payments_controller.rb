module Phone
  class PaymentsController < ApplicationController
    AMOUNTS_EUR = [50, 250, 1000].freeze
    EVENT_KEY = /\A[0-9a-zA-Z]{1,64}\z/
    PROVIDER = "boc".freeze

    def create
      amount_eur = Integer(params[:amount_eur].to_s, exception: false)
      event_key = params[:event_key].to_s
      return head :unprocessable_entity unless AMOUNTS_EUR.include?(amount_eur) && EVENT_KEY.match?(event_key)

      requested_cents = amount_eur * 100
      project = EnergyX::Funding.focus_project
      replay = ProviderOperation.find_by(provider: PROVIDER, event_key: event_key)

      if replay
        @log = pay(project, replay.amount_cents || requested_cents, requested_cents, event_key)
      elsif project.nil? || project.status != "funding" || project.goal_cents <= project.raised_cents
        @log = declined_log(project)
      else
        # The last payment is capped to what is still open.
        @log = pay(project, [ requested_cents, project.goal_cents - project.raised_cents ].min, requested_cents, event_key)
      end
      @declined = @log[:declined]

      @snapshot = EnergyX::Snapshot.new(EnergyX::ReadModel.call)
      @event_key = SecureRandom.hex(8)
      render formats: :turbo_stream
    end

    private

    def declined_log(project)
      text = project ? "Declined · funding goal reached · no payment made" : "Declined · no open project · no payment made"
      { line1: text, line2: "No payment made · nothing changed", ok: false, declined: text }
    end

    # The provider call runs outside any transaction; the contribution follows in Funding's own.
    def pay(project, amount_cents, requested_cents, event_key)
      operation = EnergyX::Providers::Operation.run(provider: PROVIDER, action: "payment", event_key: event_key, amount_cents: amount_cents) do
        EnergyX::Providers::Boc.pay(amount_cents: amount_cents, end_to_end_id: event_key, details: "Energy X #{project.code}")
      end

      if operation.status == "completed"
        begin
          unless Contribution.exists?(provider_operation_id: operation.id)
            EnergyX::Funding.contribute!(project: project, who: "Ελένη (you)", kind: "you", amount_cents: amount_cents, provider_operation: operation)
          end
        rescue EnergyX::Funding::Refused
          return declined_log(project)
        end
        invested = amount_cents < requested_cents ? "€#{amount_cents / 100} of €#{requested_cents / 100} invested · goal reached · " : ""
        { line1: "POST Bank of Cyprus API · /v1/payments → #{operation.http_status || 201} Created",
          line2: "#{invested}payment #{operation.reference} · held in custody", ok: true }
      elsif %w[pending unknown].include?(operation.status)
        { line1: "Bank of Cyprus API · pending — check before retrying", line2: operation.reference.presence || event_key, ok: false }
      else
        { line1: "Bank of Cyprus API · #{operation.http_status} #{operation.error}".strip, line2: "No payment made · nothing changed", ok: false }
      end
    end
  end
end
