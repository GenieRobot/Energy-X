# T121 · Slide 3: ProjectPageComponent

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P0 | 2 | haiku | 25 min | [T101](t101-foundation-schema-routes-config-styles-shared-he.md) | FR-09 |

## Owned paths

- `app/components/project_page_component.rb`
- `app/components/project_page_component.html.erb`
- `test/components/project_page_component_test.rb`

## Read first

- [porting guide](../docs/reference/README.md)
- [prototype](../docs/reference/prototype/Main.dc.html) lines 284–312 and `fp`, `apiBoc`, `feed` in `renderVals`
- [snapshot contract](../specs/001-energy-x/contracts/snapshot.md) (keys: `project`, `api.boc`)
- [web contract](../specs/001-energy-x/contracts/web.md) (ids, data attributes)

## Build

1. Root `<div id="project-page" data-project-status>` at right 16, top 96, bottom 84, width 740: `PUBLIC` badge, name, `ERC-1155 · <code>`, meta line, percent, `€raised of €goal · n holders`, bar, status line, `BANK OF CYPRUS API · LAST RESPONSE` with mode badge and response line, the feed (who, kind, amount, `#<audit_seq> <hash8>`).
2. Status line: `none` → `Create a project in the admin view first`; funding unseeded → `Open · waiting for the first investor`; funding seeded → `Funding · money held in custody at Bank of Cyprus until the goal is met`; live → `Funded · ERC-1155 tokens minted · asset live`.
3. Response line: nil → `no request yet · waiting for the first payment from the phone`; completed → `<http> Created · payment <reference> · €<amount>.00 · held in custody until funded`, or `… · confirmed · <euros> tokens minted` when the project is live; other statuses → `<status> · <error>` in `#FFB59E`.

## Tests first

- Fixture: `100%`, `Funded`, `LIVE SANDBOX`, the reference, `confirmed · 250 tokens minted`, two feed rows.
- Unseeded funding project: `0%`, the waiting status, the waiting response line, no badge.
- `data-project-status` reflects the status.

## Scoped command

```sh
bin/rails test test/components/project_page_component_test.rb
```

## Acceptance

- [ ] Green
- [ ] Renders from the snapshot only; no database access in the component

## Workflow

- Branch `feature/T121-slide-3-projectpagecompo` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
