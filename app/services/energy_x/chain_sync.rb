module EnergyX
  # Outbox between the ledger and the local chain. Notifications only write
  # chain_ops rows; drain sends them when the chain answers.
  module ChainSync
    MAX_ATTEMPTS = 3
    SUBSCRIPTIONS = {
      "energy_x.project_live" => ->(payload) { ChainSync.enqueue_mints(payload.fetch(:project_id)) },
      "energy_x.hour_anchored" => ->(payload) { ChainSync.enqueue_anchor(payload.fetch(:audit_seq), payload.fetch(:digest_hex)) },
      "energy_x.beat_committed" => ->(_payload) { ChainSync.drain }
    }.freeze

    module_function

    # Idempotent: a second call replaces nothing and adds no second subscriber.
    def subscribe!
      unsubscribe!
      @subscribers = SUBSCRIPTIONS.map do |name, handler|
        ActiveSupport::Notifications.subscribe(name) { |*, payload| handler.call(payload) }
      end
    end

    def unsubscribe!
      Array(@subscribers).each { |subscriber| ActiveSupport::Notifications.unsubscribe(subscriber) }
      @subscribers = []
    end

    def enqueue_mints(project_id)
      project = Project.find(project_id)
      project.contributions.order(:id).each do |contribution|
        create_op("mint", "mint:#{contribution.id}",
                  wallet: contribution.wallet, token_id: project.token_id, euros: contribution.amount_cents / 100)
      end
    end

    def enqueue_anchor(audit_seq, digest_hex)
      create_op("anchor", "anchor:#{audit_seq}", digest_hex: digest_hex)
    end

    # Sends up to limit pending rows in id order. Returns the number confirmed.
    def drain(limit: 30)
      return 0 unless Chain.available?

      confirmed = 0
      ChainOp.where(status: "pending").order(:id).limit(limit).each do |op|
        confirmed += 1 if send_op(op)
      end
      confirmed
    end

    def send_op(op)
      result = transmit(op)
      op.update!(status: "confirmed", tx_hash: result[:tx_hash], block_number: result[:block_number])
      true
    rescue Chain::Error
      attempts = op.attempts + 1
      op.update!(attempts: attempts, status: attempts >= MAX_ATTEMPTS ? "failed" : "pending")
      false
    end

    def transmit(op)
      payload = op.payload
      if op.kind == "mint"
        Chain.mint!(to: payload["wallet"], token_id: payload["token_id"], amount: payload["euros"])
      else
        Chain.anchor!(digest_hex: payload["digest_hex"])
      end
    end

    def create_op(kind, dedupe_key, payload)
      ChainOp.find_or_create_by!(dedupe_key: dedupe_key) { |op| op.kind = kind; op.payload = payload }
    rescue ActiveRecord::RecordNotUnique
      ChainOp.find_by!(dedupe_key: dedupe_key)
    end
  end
end
