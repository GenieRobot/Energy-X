# T132 · Admin: new project panel in free play

| Priority | Wave | Model | Time box | Depends on | Requirements |
|---|---|---|---|---|---|
| P1 | 8 | sonnet | 30 min | [T127](t127-demo-page-run-endpoints-and-clock.md) | US9 |

## Owned paths

- `app/components/admin/new_project_component.rb`
- `app/components/admin/new_project_component.html.erb`
- `app/controllers/admin/projects_controller.rb`
- `app/views/admin/projects/create.turbo_stream.erb`
- `test/components/admin/new_project_component_test.rb`
- `test/controllers/admin/projects_controller_test.rb`

## Read first

- [prototype](../docs/reference/prototype/Main.dc.html) lines 236–283 (panel) and 58–65 (map hotspots), `spotsFor` 597–601
- [web contract](../specs/001-energy-x/contracts/web.md)

## Build

1. Panel with the `ADMIN` badge: category B or C, capacity 5, 10, 15 or 20 MWh, three site buttons per category (B: `Next to PV plant 1–3`; C: `Grid node A`, `Grid node B`, `Free site`), build preview, goal `capacity × €200,000 per MWh`, **Launch project**. No solar asset type.
2. `Admin::ProjectsController#create` → `Funding.create_project!`, streams `project-page` and `status-line`. The page section for the panel is added by a follow-up request to the T127 owner (new issue), not by editing `show.html.erb` here.

## Tests first

- Component: the two selects, three site buttons for the chosen category, the goal `€1,000,000` for 5 MWh.
- Request: creates `EX-02-C` with goal 200,000,000 cents for 10 MWh category C and sets it as focus.

## Scoped command

```sh
bin/rails test test/components/admin/new_project_component_test.rb test/controllers/admin/projects_controller_test.rb
```

## Acceptance

- [ ] Green

## Workflow

- Branch `feature/T132-admin-new-project-panel` from `develop`, in your own worktree. Commit and push.
- Tests first: write the tests above, run the scoped command, see them fail, then build.
- Run only the scoped command. Do not edit files outside **Owned paths**.
- No stubs, no dead code, no TODOs, no credentials in code, logs, fixtures or output.
- Work outside this scope: open a new issue, comment here, report to the coordinator. If this issue depends on it, wait for the go signal.
- Hand back: branch, commit SHA, scoped command output, open points.
