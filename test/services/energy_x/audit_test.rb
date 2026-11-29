require "test_helper"

class EnergyX::AuditTest < ActiveSupport::TestCase
  ZEROS = "0" * 64

  def ledger!(step:, kind:, text:)
    LedgerEvent.create!(step: step, kind: kind, text: text)
  end

  test "three records chain correctly and the genesis hash is the documented one" do
    genesis = EnergyX::Audit.record(kind: "Genesis", text: "Energy X audit chain started", step: 24)
    second = EnergyX::Audit.record(kind: "Purchase", text: "Ελένη · €250 reserved", step: 25)
    third = EnergyX::Audit.record(kind: "Mint", text: "ERC-1155 EX-01-B · 100000000 tokens", step: 26)

    assert_equal 1, genesis.seq
    assert_equal ZEROS, genesis[:prev_hash]
    assert_equal Digest::SHA256.hexdigest("#{'0' * 64}|1|Genesis|Energy X audit chain started|24"), genesis[:hash]

    assert_equal 2, second.seq
    assert_equal genesis[:hash], second[:prev_hash]
    assert_equal Digest::SHA256.hexdigest("#{genesis[:hash]}|2|Purchase|Ελένη · €250 reserved|25"), second[:hash]

    assert_equal 3, third.seq
    assert_equal second[:hash], third[:prev_hash]
    assert_equal Digest::SHA256.hexdigest("#{second[:hash]}|3|Mint|ERC-1155 EX-01-B · 100000000 tokens|26"), third[:hash]

    assert EnergyX::Audit.intact?
  end

  test "changing one record's text makes the chain not intact" do
    EnergyX::Audit.record(kind: "Genesis", text: "Energy X audit chain started", step: 24)
    EnergyX::Audit.record(kind: "Purchase", text: "Ελένη · €250 reserved", step: 25)
    EnergyX::Audit.record(kind: "Mint", text: "ERC-1155 EX-01-B", step: 26)
    assert EnergyX::Audit.intact?

    AuditRecord.find_by!(seq: 2).update_column(:text, "Ελένη · €2,500 reserved")

    assert_not EnergyX::Audit.intact?
  end

  test "anchor_hour writes one record and one notification, then nil without new events" do
    ledger!(step: 25, kind: "Charge", text: "+562,500 EAT minted · 63 kWh conversion loss")
    ledger!(step: 27, kind: "Delivery", text: "12 kWh streetlights · 3 kWh EnergyPass · 0 kWh grid export")
    texts = LedgerEvent.order(:id).pluck(:text)

    notes = []
    subscriber = ActiveSupport::Notifications.subscribe("energy_x.hour_anchored") do |*, payload|
      notes << payload
    end

    anchor = EnergyX::Audit.anchor_hour(step: 28)

    assert_equal "Anchor", anchor.kind
    assert_equal 28, anchor.step
    digest = Digest::SHA256.hexdigest(texts.join("|"))
    assert_equal "Ledger events 06:00–07:00 · digest #{digest[0, 12]}", anchor.text
    assert_equal 1, notes.size
    assert_equal anchor.seq, notes.first[:audit_seq]
    assert_equal digest, notes.first[:digest_hex]

    assert_nil EnergyX::Audit.anchor_hour(step: 32)
    assert_equal 1, notes.size
    assert_equal 1, AuditRecord.where("text LIKE ?", "Ledger events %").count
    assert EnergyX::Audit.intact?
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
  end

  test "anchor_hour returns nil when there are no ledger events" do
    assert_nil EnergyX::Audit.anchor_hour(step: 28)
    assert_equal 0, AuditRecord.count
  end

  test "the next anchor covers only ledger events written after the previous anchor" do
    ledger!(step: 25, kind: "Charge", text: "first hour")
    EnergyX::Audit.anchor_hour(step: 28)
    ledger!(step: 29, kind: "Curtail", text: "second hour")

    second = EnergyX::Audit.anchor_hour(step: 32)

    digest = Digest::SHA256.hexdigest("second hour")
    assert_equal "Ledger events 07:00–08:00 · digest #{digest[0, 12]}", second.text
  end
end
