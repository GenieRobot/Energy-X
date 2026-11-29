module EnergyX
  # Hash-chained audit log. Every record's hash covers the previous record's
  # hash, so changing any stored text breaks every hash after it.
  module Audit
    GENESIS_PREV_HASH = "0" * 64
    ANCHOR_PREFIX = "Ledger events ".freeze

    module_function

    # Appends a record inside the caller's transaction. The last record is
    # locked so two writers cannot take the same seq.
    def record(kind:, text:, step:)
      AuditRecord.transaction do
        last = AuditRecord.order(seq: :desc).lock.first
        seq = last ? last.seq + 1 : 1
        prev_hash = last ? last[:hash] : GENESIS_PREV_HASH
        AuditRecord.create!(
          seq: seq, kind: kind, text: text, step: step,
          prev_hash: prev_hash, hash: hash_for(prev_hash, seq, kind, text, step)
        )
      end
    end

    # Writes an hour anchor covering the ledger events written since the
    # previous hour anchor. Returns nil when there are no new events.
    def anchor_hour(step:)
      AuditRecord.transaction do
        covered_id = covered_ledger_id
        events = LedgerEvent.where("id > ?", covered_id).order(:id).pluck(:text)
        return nil if events.empty?

        digest = Digest::SHA256.hexdigest(events.join("|"))
        anchor = record(
          kind: "Anchor",
          text: "#{ANCHOR_PREFIX}#{clock(step - 4)}–#{clock(step)} · digest #{digest[0, 12]}",
          step: step
        )
        ActiveSupport::Notifications.instrument(
          "energy_x.hour_anchored", audit_seq: anchor.seq, digest_hex: digest
        )
        anchor
      end
    end

    # Recomputes every hash in seq order and checks each prev_hash link.
    def intact?
      expected_prev = GENESIS_PREV_HASH
      AuditRecord.order(:seq).each do |rec|
        return false unless rec[:prev_hash] == expected_prev
        return false unless rec[:hash] == hash_for(rec[:prev_hash], rec.seq, rec.kind, rec.text, rec.step)
        expected_prev = rec[:hash]
      end
      true
    end

    def hash_for(prev_hash, seq, kind, text, step)
      Digest::SHA256.hexdigest("#{prev_hash}|#{seq}|#{kind}|#{text}|#{step}")
    end

    # Highest ledger event id already covered by the previous hour anchor:
    # the newest event written at or before that anchor's step. Zero when
    # no anchor exists yet.
    def covered_ledger_id
      previous = AuditRecord.where(kind: "Anchor").where("text LIKE ?", "#{ANCHOR_PREFIX}%")
                            .order(seq: :desc).first
      return 0 unless previous

      LedgerEvent.where("step <= ?", previous.step).maximum(:id) || 0
    end

    # Step index to clock time, as the prototype shows it: 15 minutes a step, 96 steps a day.
    def clock(step)
      minutes = (step % 96) * 15
      format("%02d:%02d", minutes / 60, minutes % 60)
    end
  end
end
