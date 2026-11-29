# T110 · Chain client over JSON-RPC

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | sonnet | 30 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md), [T109](t109-contract-energyxledger-on-anvil.md) | FR-08 |

## Owned paths

- `app/services/energy_x/chain.rb`
- `test/services/energy_x/chain_test.rb`

## Read first

- [chain document](../docs/integrations/chain.md)
- `chain/README.md` for the selectors

## Build

1. `EnergyX::Chain.available?`: chain mode live and `eth_chainId` answers within 1 s.
2. `Chain.mint!(to:, token_id:, amount:)` and `Chain.anchor!(digest_hex:)`: build call data (selector + 32-byte big-endian words, address left-padded), `eth_sendTransaction` from `CHAIN_FROM` to `CHAIN_CONTRACT`, fetch the receipt, return `{tx_hash:, block_number:}`; raise `Chain::Error` on an RPC error or a receipt with status 0.
3. The transport is injectable (`Chain.transport = ->(payload) { … }`) and defaults to `Net::HTTP` with 1 s open and 3 s read timeouts.

## Tests first

- Call data for `mint!(to: "0x" + "11"*20, token_id: 1, amount: 250)` equals selector + three expected words; for `anchor!` selector + digest.
- With a recording transport: one `eth_sendTransaction` and one `eth_getTransactionReceipt`; the returned hash and block are parsed from hex.
- An RPC error response raises `Chain::Error`.
- `available?` is false when chain mode is off, without any call.

## Scoped command

```sh
bin/rails test test/services/energy_x/chain_test.rb
```

## Acceptance

- [ ] Green without Anvil

## Workflow

- Branch `feature/T110-chain-client-over-json-r` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
