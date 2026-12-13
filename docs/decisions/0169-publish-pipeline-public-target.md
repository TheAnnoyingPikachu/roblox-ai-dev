# 0169: The publish pipeline: a public target for Animal Stations, and a build is checked before it goes live

Date: 2026-12-12. Status: accepted for the pipeline code (SHANNON, 2026-12-09, on the QA cards REL-1 and REL-17:
"Fix it as suggested"); nothing here publishes anything. Task: STATION-285. Findings: REL-1, REL-17, REL-22 of the
sweep of 9 December. Why now: SHANNON, 2026-12-08: "this public beta needs to be extremely well polished".

## What changed

1. **A public target for this game.** `stations-production` is a new target of the Publish workflow. It builds
   `stations.project.json`. Before, the only public target was `production`, which builds Bake Rush.
2. **Each target declares its game.** `tools/publish-target.mjs` lists every target with the project it builds
   and whether a publish restarts servers. A target that is not listed publishes nothing; before, every unknown
   name built Bake Rush.
3. **A public target (a name ending in `production`) must pass four checks before anything is built:**
   - the ref is a `v*` tag;
   - the tag's commit is on main (gate 2 always said so; nothing checked it);
   - its GitHub environment's variable `ROBLOX_PROJECT` names the game the target builds;
   - its place id is in the repository variable `ROBLOX_PUBLIC_PLACE_IDS`.
4. **A public place is closed to every other target.** A place id on `ROBLOX_PUBLIC_PLACE_IDS` is refused to any
   target that is not public. So giving a staging environment the public place's ids publishes nothing.
5. **Saved, checked, then published.** The workflow uploads the file as a saved version (no player gets it), checks
   that version on Roblox, and only then uploads the same file as the published version, which it checks again.
6. **The check loads the rules.** On Roblox it now also requires every ModuleScript under
   `ReplicatedStorage.Shared` and `ReplicatedStorage.Kit` (61 today) and fails on any error, naming the module.
7. **Restarting servers is declared per target.** `stations-production`: on. Every other target: off, unless its
   environment sets `ROBLOX_RESTART_SERVERS` to `true`, as before. A restart that was due and failed now fails the
   run (before: a warning).
8. **Small gaps (REL-22).** CI's hash file covers `build/stations.rbxl`. The toolchain installer is fetched at
   rokit v1.2.0's commit and asked for version 1.2.0 (before: whatever rokit's main branch held). The publish job
   runs the tool tests, after its build, with the check's own script run on the file it is about to upload.

## What Roblox's Open Cloud allows

Read on 2026-12-12 from Roblox's Cloud reference (pages dated 2026-12-11).

- Fact: the upload call the workflow already used takes `versionType=Saved`: "the place file should be saved, but
  not published". Same scope as before (`universe-places:write`).
- Fact: Luau execution can run on one named version of a place. It can "invoke any module scripts". It does not
  run the place's server or client scripts, and physics does not run.
- Fact: a saved version can be published without a second upload (`assets/v1 ...:changeState`). Not used: the page
  does not say it works for places, it needs a scope (`asset:write`) no key here has, and it could not be tried.
- Chosen: upload the same file twice. The manifest records both version numbers.
- Assumption: Luau execution accepts a version that is saved and not published. The page says "a specific place
  version" and no more. If it refuses, the run stops before publishing.
- Fact: the restart call with an empty body restarts only servers on an older version, at once. It can also wait
  1 to 60 minutes (`bleedOffServers`).

## What a player in an old server sees after a publish

- Fact (Roblox, "Release game updates"): after a restart Roblox stops sending new players to the old servers,
  then teleports the players of each old server, together, to a server on the new version.
- With the restart on (`stations-production`): the player is pulled out in the middle of what they were doing
  and arrives in the new build. The old server saves on closing (25 seconds allowed) and a campaign run is kept
  for an hour (REL-17, read from the code). There is no warning in the game.
- With the restart off: old servers keep the old build until they empty. After an update that raises
  `StationProgress.VERSION`, a player who saved on a new server and lands in an old one is kicked with "A new
  update is out. Please rejoin to play it." and can land there again (REL-17).
- Not seen by anyone yet: either case on a real server.
- Not built: a notice in the game. A delayed restart fires `DataModel.ServerRestartScheduled` on the old servers,
  so the game could show a countdown. That is game code and one field in the restart call: a later task.

## SHANNON's checklist (by hand: no agent can do these)

Creator Hub:

1. Decide which experience is the public one. Decision 0121, answer 44: the beta experience becomes the public
   one. Note its universe id and its start place id.
2. If that is the experience `stations-staging` publishes to today: make or pick a second, private experience for
   testing, and note its ids.
3. Create an API key for the public experience: under your own account, allowed on that one experience only, with
   `universe-places:write` (upload), `universe.place.luau-execution-session:write` (the check) and
   `universe:write` (restart servers). Assumption: Roblox's newer guide names a separate permission to publish
   (`universe:publish`); the call the workflow uses lists only `universe-places:write`. Add both.
4. Set Max Players on the public place as on the staging place (a place file cannot carry it).

GitHub, repository Settings:

5. Environments > New environment, named exactly `stations-production`.
6. In it: Required reviewers, yourself. Deployment branches and tags: "Selected branches and tags", one tag rule,
   `v*`, no branch rule.
7. In it, variables: `ROBLOX_UNIVERSE_ID`, `ROBLOX_PLACE_ID` (the public experience's), and `ROBLOX_PROJECT` with
   the value `animal-stations`. Secret: `ROBLOX_API_KEY`, the key of step 3.
8. Secrets and variables > Actions > Variables > Repository variables: `ROBLOX_PUBLIC_PLACE_IDS`, with the public
   place id.
9. If step 2 applied: give `stations-staging` the test experience's ids and a key for the test experience, and
   delete the old key in Creator Hub. From step 8 on, a `stations-staging` run that still points at the public
   place is refused; staging publishes stop until this step is done.
10. Bake Rush's `production` environment needs `ROBLOX_PROJECT` = `roblox-studio-pilot` and its place id on the
    list of step 8 before its next run. Nothing to do until then.

A public release is then: merge to main, tag main `v<number>`, run Publish from that tag with `stations-production`,
approve it. Rule 7 stands: no agent starts or approves that run without SHANNON.

## Not exercised

The workflow was not run: no agent may publish. What stands behind each part:

| Part | Checked how | Watch on the first real run |
|---|---|---|
| Both workflow files | parsed with a YAML parser; not linted for GitHub's expressions | any step that fails to start |
| Tag rule, tag on main | the step's script run by hand against this repo: a branch, a tag on main, a tag on a side branch | it uses the job's own token, not a person's |
| Target table, the two GitHub variables | tool tests | the "Target" step's line in the log |
| Pinned installer | the script at that commit equals today's main; release 1.2.0 has the Linux file | "Looking for rokit release with tag 'v1.2.0'" |
| Upload as saved, publish | the steps' scripts run with a stand-in for `curl` | HTTP 200 and a version number from `versionType=Saved`, never used here before |
| The check loads the modules | the exact script run under Lune on the built place (61 modules load; a broken one is named) | that Roblox accepts a saved version, and "61 Shared and Kit modules load" |
| The tool around the check | run with a stand-in for the network: pass, a module that fails, a timeout, a refused key | the same messages, for real |
| Restart | the step's script with a stand-in | HTTP 200 (needs `universe:write`); have someone in an old server and write down what they see |

Do the first real run on `stations-staging`, from main: it takes every new step but the four checks of a public
target and the restart.

## Still open

- The check does not start the game. A server or client script that fails when it starts passes every automatic
  gate (REL-17's own example). Only a playtest catches it (gate 4, REL-15).
- A failed module's error text is not fetched from Roblox; the run names the module only.
- Manifests are still kept only in the run's artifact, which expires (REL-17).
- The save store (SRV-7) is not touched. The pipeline passes nothing about the store into the build: the game
  picks it from its own universe id (`Saves.suffix`). If the later task wants the build told which store to use,
  the place is beside the build stamp (`tools/write-build-info.mjs`), with the value declared per target in
  `tools/publish-target.mjs`. The check on Roblox must keep to `Shared` and `Kit`: Luau execution on the public
  place can reach the real stores.
