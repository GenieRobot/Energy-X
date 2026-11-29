# Energy X coordinator

The coordinator assigns, validates, integrates and closes. It does not implement.

1. **Publish.** Create one GitHub issue per file in `issues/` (T101–T133). Keep the T-IDs in the titles. Label by wave and priority from [tasks.md](specs/001-energy-x/tasks.md).
2. **Assign.** One agent per issue, model by the issue's `Model` line (haiku, sonnet or opus). Give each worker: issue, base SHA of `develop`, branch name, worktree path, database slug.
3. **Waves.** Start T101, T102 and T109 at once. When T101 is merged, start all of wave 2 in parallel. Start T103, T108 and T127 early against the contracts: they are the critical path. Start an issue as soon as its dependencies are merged; do not wait for the whole wave. Workers may develop against a contract before its implementer has merged, but merge order follows [dependency-graph.json](specs/001-energy-x/dependency-graph.json).
4. **Single owners.** T101 owns `Gemfile`, `Gemfile.lock`, `db/migrate`, `db/schema.rb`, `config/routes.rb` and the stylesheet. Nobody else edits them. A needed change is a new issue routed to the T101 worker.
5. **Validate.** For each hand-back: diff touches only owned paths; the issue's test command passes on the worker's branch; no `TODO`, `FIXME`, `skip`, `pending` or stub in the diff; no credential in the diff.
6. **Integrate.** Merge the feature branch into `develop` with `--no-ff` in dependency order, run the merged issue's scoped test on `develop`, close the issue with a comment (SHA, commands, results), remove the worktree and branch.
7. **Problems.** A failing merge or an out-of-scope need becomes a new issue with its own worker. Comment the dependency on the blocked issue and give the go signal when it is resolved.
8. **Clock.** Checkpoints at 0:25 (T101 merged), 1:20 (T103 merged), 1:50 (T108 merged), 2:30 (T127 and T128 merged), 3:00 (T130 green). The time boxes leave no slack and T131 falls after 3:00 unless work finishes early. If a checkpoint slips by more than 10 minutes, cut in this order: T132–T133, T115 (Nokia stays simulated), T114 live mode (Jinius stays simulated), anchoring in T129 (keep the mint), T113 (BoC stays simulated). Never cut T130.
9. **Release evidence.** `bin/rails energy_x:demo` passes, the system test in T130 passes, and [docs/validation/demo.md](docs/validation/demo.md) is walked once by a person.
