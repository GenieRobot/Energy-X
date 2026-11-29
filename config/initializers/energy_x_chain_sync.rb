# Wires the ledger notifications to the chain outbox. Reloads re-run this block.
Rails.application.config.to_prepare do
  EnergyX::ChainSync.subscribe!
end
