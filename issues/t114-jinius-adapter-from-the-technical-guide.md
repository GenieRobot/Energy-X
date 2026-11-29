# T114 · Jinius adapter from the technical guide

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 3 | opus | 40 min | [T111](t111-provider-base-result-operation-record-http-simul.md) | FR-05, FR-06 |

**External gate:** Needs the Jinius technical guide and credentials. Without it, deliver everything the unit tests cover and say so in the hand-back.

## Owned paths

- `app/services/energy_x/providers/jinius.rb`
- `test/services/energy_x/providers/jinius_test.rb`
- `test/fixtures/files/energy_x/jinius/`
- `docs/integrations/jinius.md`
- `docs/validation/jinius-sandbox.md`

## Read first

- [Jinius document](../docs/integrations/jinius.md)
- `docs/integrations/source/jinius-technical-guide.pdf` (supplied by the project owner, not in the repository)

## Build

1. First fill the contract table in `docs/integrations/jinius.md` from the guide: base URL, authentication, the operation chosen for a pack reservation and why, request fields, responses. If the guide is missing or documents no fitting operation, say so in the hand-back and build the simulated path only.
2. `Providers::Jinius.order(offer:, customer:, reference:)` → Result. Simulated mode: `Providers::Simulated.result(provider: "jinius", route: "POST order", detail: "<offer name> <kWh> kWh")`.
3. Live mode: authenticate and call exactly the documented operation; `route` is the documented method and path; `reference` the provider's id for the created object.
4. `docs/validation/jinius-sandbox.md`: date, environment, normalized result of one live order. No secrets.

## Tests first

- Simulated mode returns completed, mode `simulated`, no connection.
- Live mode with a scripted connection and fixtures shaped as the guide documents: requests in order, fields mapped as the table says, Result completed with the fixture's reference.
- A 4xx → `refused`; a timeout after sending → `unknown`.

## Scoped command

```sh
bin/rails test test/services/energy_x/providers/jinius_test.rb
```

## Acceptance

- [ ] Green without network
- [ ] The contract table in the Jinius document is filled, or the hand-back states why not

## Workflow

- Branch `feature/T114-jinius-adapter-from-the` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
