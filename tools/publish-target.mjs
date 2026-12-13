#!/usr/bin/env node
// node tools/publish-target.mjs   (env: TARGET, DECLARED, PLACE_ID, PUBLIC_PLACE_IDS)
// The publish targets (STATION-285). Each target declares the game it publishes and whether a
// publish restarts the running servers. publish.yml takes both from here: a target that is not
// listed publishes nothing, and no target falls back to another game's project.
// A target whose name ends in "production" is public. Two settings on GitHub must agree with it,
// or the run stops before anything is built or uploaded:
//   its environment's variable ROBLOX_PROJECT names the game it builds (the project file's "name");
//   the repository variable ROBLOX_PUBLIC_PLACE_IDS lists its place id. A place on that list is
//   refused to every other target, so a public place is reached only with a release tag and
//   SHANNON's approval, whatever ids a staging environment is given.
// Prints PROJECT=, PROJECT_NAME= and RESTART= lines for $GITHUB_ENV.
import { readFileSync } from "node:fs";
import { pathToFileURL } from "node:url";

export const TARGETS = {
  staging: { project: "default.project.json", restart: false },
  production: { project: "default.project.json", restart: false },
  "relay-staging": { project: "relay.project.json", restart: false },
  "night-staging": { project: "night.project.json", restart: false },
  "garden-staging": { project: "garden.project.json", restart: false },
  "stations-staging": { project: "stations.project.json", restart: false },
  "stations-production": { project: "stations.project.json", restart: true },
};

// `declared`, `placeId` and `publicIds` come from GitHub variables: pasted values, so trimmed.
export function target(environment, { declared, placeId, publicIds } = {}) {
  if (!Object.hasOwn(TARGETS, environment))
    throw new Error(`unknown target "${environment}": add it to TARGETS in tools/publish-target.mjs`);
  const t = TARGETS[environment];
  const name = JSON.parse(readFileSync(t.project, "utf8")).name;
  const live = environment.endsWith("production");
  const said = (declared ?? "").trim();
  if (live && !said)
    throw new Error(`${environment} is a public target: its GitHub environment must set the variable ROBLOX_PROJECT to "${name}"`);
  if (said && said !== name)
    throw new Error(`${environment} builds "${name}" (${t.project}), but its GitHub environment's ROBLOX_PROJECT says "${said}"`);
  const listed = (publicIds ?? "").split(/[\s,]+/).includes((placeId ?? "").trim() || "none");
  if (live && !listed)
    throw new Error(`${environment} is a public target: add its place id to the repository variable ROBLOX_PUBLIC_PLACE_IDS, so no other target can publish to that place`);
  if (!live && listed)
    throw new Error(`${environment} points at a public place (repository variable ROBLOX_PUBLIC_PLACE_IDS): only a production target may publish to it`);
  return { ...t, name };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const env = process.env;
  try {
    const t = target(env.TARGET, { declared: env.DECLARED, placeId: env.PLACE_ID, publicIds: env.PUBLIC_PLACE_IDS });
    console.error(`${env.TARGET}: publishes ${t.name} (${t.project}), restarts servers: ${t.restart}`);
    console.log(`PROJECT=${t.project}\nPROJECT_NAME=${t.name}\nRESTART=${t.restart}`);
  } catch (e) {
    console.error(`::error title=Publish target::${e.message}. Nothing was built or uploaded.`);
    process.exit(1);
  }
}
