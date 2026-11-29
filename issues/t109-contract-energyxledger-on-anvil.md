# T109 · Contract: EnergyXLedger on Anvil

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 1 | sonnet | 25 min | none | FR-08 |

## Owned paths

- `chain/foundry.toml`
- `chain/src/EnergyXLedger.sol`
- `chain/test/EnergyXLedger.t.sol`
- `chain/remappings.txt`
- `chain/lib/`
- `chain/README.md`
- `lib/tasks/energy_x_chain.rake`

## Read first

- [chain document](../docs/integrations/chain.md)

## Build

1. Foundry project under `chain/`, Solidity 0.8.30, OpenZeppelin contracts 5.x vendored under `chain/lib/` at a pinned tag.
2. `EnergyXLedger is ERC1155, Ownable`: `mint(address,uint256,uint256)` owner only; `anchor(bytes32)` owner only emitting `Anchored(bytes32 digest, uint256 at)`; `_update` reverts unless `from == address(0)`.
3. `chain/README.md`: the two selectors from `cast sig`, written out.
4. Rake task `energy_x:chain:deploy`: runs `forge create` with `--rpc-url $CHAIN_RPC_URL --unlocked --from $CHAIN_FROM`, parses the address, writes or replaces `CHAIN_CONTRACT=` in `.env.local`, prints the address.

## Tests first

- Forge tests: owner mints and balance is correct; non-owner mint reverts; transfer reverts; `anchor` emits the event; non-owner anchor reverts; the selectors equal the constants written in the README.

## Scoped command

```sh
cd chain && forge test
```

## Acceptance

- [ ] `forge test` green
- [ ] Deploy task prints an address against a running Anvil

## Workflow

- Branch `feature/T109-contract-energyxledger-o` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
