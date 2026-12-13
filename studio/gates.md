# Release gates

A failed mandatory gate stops progression. No agent can waive a gate; only fixing the cause or
removing the feature clears it.

| # | Gate | Type | Passes when | Enforced by |
|---|------|------|-------------|-------------|
| 1 | Merge | Automatic | Secret scan, task schema, task scope, StyLua, Selene, Lune tests (incl. purity), Rojo build, place check and tool tests pass; reviewed by a non-author | `ci.yml`, branch protection |
| 2 | Release candidate | Automatic | `v*` tag on main builds with the commit's build stamp (a public target, one whose name ends in `production`, refuses any other ref); the file passes the place check and the tool tests before upload; manifest records commit, stamp, artifact hash, test counts, the saved and the published version | `publish.yml` |
| 3 | Staging | Automatic + check | Candidate is uploaded to the staging experience (separate DataStores) as a saved version, which no player gets; that version passes the check on Roblox (stamp, scripts, every `Shared` and `Kit` module loads, via Open Cloud Luau execution); only then is the same file published, and the published version passes the same check; servers restarted where the target says so, otherwise by hand | `publish.yml` (staging) |
| 4 | Playtest | Human | SHANNON or testers confirm the core loop on PC and mobile in staging | Decision card + note in `release/` |
| 5 | Production | Human | SHANNON approves the production environment run for the same tag. The run then goes the way of gate 3: saved, checked on Roblox, published, checked again, servers restarted | GitHub environment reviewers, `publish.yml` |

Always human-approved, regardless of gate: spending money, paid products, credential or
permission changes, player-data migrations.

## Publish targets

The targets are the environments listed in `publish.yml`; `tools/publish-target.mjs` says which game each one
builds and whether a publish restarts the running servers (decision 0169). A target that is not in that table
publishes nothing. A public target (`production`, `stations-production`) also needs, on GitHub: required reviewers,
the environment variable `ROBLOX_PROJECT` naming the game it builds, and its place id in the repository variable
`ROBLOX_PUBLIC_PLACE_IDS`. A place on that list is refused to every other target, so a public place is reached only
with a release tag on main and SHANNON's approval.

## Milestone checkpoints

Human approvals are batched: one checkpoint per milestone, with every pending decision listed and a
recommendation for each (CLAUDE.md, "Milestone checkpoints"). Gates 4 and 5, design decisions and
the greybox feel gate are asked at their checkpoint, never skipped. Irreversible steps (publish,
spend, credentials, data migration) wait for the checkpoint answer; reversible work continues on the
recommended option.

## Not yet automated (planned)

- Luau strict type check with luau-lsp (M1)
- In-engine and multiplayer tests in Studio or via Open Cloud Luau execution (M3)
- Gameplay smoke test after publish (M4). The check on Roblox verifies the build and loads the rules modules
  (`ReplicatedStorage.Shared` and `Kit`). It does not start the game: Luau execution runs no server or client script,
  so a server script that fails when it starts still passes every gate but the playtest (gate 4).
