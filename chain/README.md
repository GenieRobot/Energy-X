# EnergyXLedger

Foundry project for the local Anvil ledger (chain-id 31337). OpenZeppelin contracts v5.1.0 and forge-std v1.9.7 are vendored under `lib/`.

| Function | Selector (`cast sig`) |
|---|---|
| `mint(address,uint256,uint256)` | `0x156e29f6` |
| `anchor(bytes32)` | `0xeecdf927` |

Test: `cd chain && forge test`

Deploy: `bin/rails energy_x:chain:deploy` (needs `CHAIN_RPC_URL` and `CHAIN_FROM`), which writes `CHAIN_CONTRACT` to `.env.local`.

ABI and bytecode for the Ruby client: `chain/out/EnergyXLedger.sol/EnergyXLedger.json` (after `forge build`).
