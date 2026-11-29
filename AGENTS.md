# Energy X agent instructions

Read the [constitution](.specify/memory/constitution.md), your issue and the contracts it names before changing files. Then:

- Work only on your assigned issue, in your own worktree and feature branch (`feature/T1xx-short-name`, cut from `develop`).
- Write the failing test first. Implement until your scoped tests are green. Run only the tests your issue names.
- No stubs, no TODOs, no dead code, no round-trips. Ship the complete behaviour of your issue or report why you can't.
- Change only your owned paths. Anything else you find necessary becomes a new issue: create it, comment on your own issue, tell the coordinator. If your issue depends on it, wait for the coordinator's go.
- Port from the reference files instead of inventing: screens and copy from the prototype, numbers from the vectors, shapes from the contracts.
- Never print, log, commit or paste credentials. Tests run without credentials and without network.
- Commit and push your branch. Report issue ID, commit SHA, commands with pass counts, and open questions.

Coordinator: [COORDINATOR.md](COORDINATOR.md). Worker: [WORKER.md](WORKER.md).
