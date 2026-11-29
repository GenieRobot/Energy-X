# Energy X worker

1. Read [AGENTS.md](AGENTS.md), your issue, and the contracts and reference files it links.
2. Set up your worktree as in the [quickstart](specs/001-energy-x/quickstart.md) with your own database slug.
3. Write the tests in your issue's `Tests first` section. Run them and see them fail.
4. Implement in your owned paths only. Port from the prototype and the reference; keep names, ids and copy exactly as the contracts state them.
5. Iterate until the issue's command is green. Run nothing broader than that command.
6. Commit, push, and hand back: issue ID, branch, SHA, the command and its pass counts, anything you could not do and why.

Rules that bite here:

- Integers only in the engine. Wh, cents, micro-euro. No floats in persisted values.
- A database write that must not happen twice takes an `event_key` with a unique index.
- No network call inside a database transaction. Provider calls happen before or after.
- A provider result that is unknown is stored as `unknown`. Never retry a payment create automatically.
- Components render from the snapshot only. A component never queries the database.
- DOM ids and data attributes in the [web contract](specs/001-energy-x/contracts/web.md) are fixed. Other issues target them.
