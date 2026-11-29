# Local chain · mint and anchor

One contract, `EnergyXLedger` (T109), on Anvil (`chain-id 31337`).

| Function | Who | Effect |
|---|---|---|
| `mint(address to, uint256 id, uint256 amount)` | owner only | ERC-1155 mint of project tokens (`id` = project token id, `amount` = euros) |
| `anchor(bytes32 digest)` | owner only | Emits `Anchored(bytes32 digest, uint256 at)` |

The contract extends OpenZeppelin `ERC1155` and `Ownable`. Tokens are not transferable in the demo (`_update` reverts unless minting).

`EnergyX::Chain` (T110) speaks JSON-RPC over `Net::HTTP` to `CHAIN_RPC_URL`: `eth_sendTransaction` from the unlocked Anvil account `CHAIN_FROM` to `CHAIN_CONTRACT`, then `eth_getTransactionReceipt`. Call data is the 4-byte selector plus 32-byte words; both functions have static arguments only. The selectors come from `cast sig` and are asserted in the Foundry test and the Ruby test. No private key is used or stored.

`EnergyX::ChainSync.drain` (T129) processes `chain_ops` rows with status `pending`: one mint per contribution of a project that went live, one anchor per hour record. Each row has a `dedupe_key`, so a retry never mints twice. With `ENERGY_X_CHAIN_MODE=off` or Anvil unreachable, rows stay `pending` and the ledger slide shows "chain: pending"; the demo continues.

Deploy: `bin/rails energy_x:chain:deploy` runs `forge create` with `--unlocked --from $CHAIN_FROM` and writes `CHAIN_CONTRACT` to `.env.local`.
