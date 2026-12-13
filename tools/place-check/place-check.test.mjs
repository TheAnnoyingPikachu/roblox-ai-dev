// node --test tools/   (CI runs it after the place builds, so the end-to-end case runs there)
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { expectations } from "./expectations.mjs";
import { TARGETS, target } from "../publish-target.mjs";
import { buildScript, readTask } from "../verify-publish.mjs";
import { stampText } from "../write-build-info.mjs";

const SHA = "0123456789abcdef0123456789abcdef01234567";

test("expectations cover every project node, scripts per mapped folder and the stamp", () => {
  const spec = expectations("garden.project.json");
  const byPath = new Map(spec.expect.map((e) => [e.path.join("."), e]));
  assert.ok(byPath.get("ServerScriptService.Garden").scripts >= 6);
  assert.equal(byPath.get("ReplicatedStorage.BuildInfo").stamp, true);
  assert.equal(byPath.get("ServerScriptService.BuildStamp").scripts, 1);
  assert.ok(byPath.has("ReplicatedStorage.Kit"));
});

test("every project carries the stamp and the stamp scripts", () => {
  for (const p of ["default", "relay", "night", "garden", "stations"]) {
    const paths = expectations(`${p}.project.json`).expect.map((e) => e.path.join("."));
    for (const want of ["ReplicatedStorage.BuildInfo", "ReplicatedStorage.Kit", "ServerScriptService.BuildStamp", "StarterPlayer.StarterPlayerScripts.BuildStamp"])
      assert.ok(paths.includes(want), `${p}: ${want}`);
  }
});

test("stampText needs a full sha and no separators", () => {
  assert.equal(stampText({ sha: SHA.toUpperCase(), time: "t", ref: "r", run: "1" }), `sha=${SHA};time=t;ref=r;run=1\n`);
  assert.throws(() => stampText({ sha: "abc", time: "t" }));
  assert.throws(() => stampText({ sha: SHA, time: "t", ref: "a;b" }));
});

test("readTask maps Open Cloud task states", () => {
  assert.deepEqual(readTask({ state: "QUEUED" }), { done: false });
  assert.deepEqual(readTask({ state: "PROCESSING" }), { done: false });
  const failed = readTask({ state: "FAILED", error: { code: "SCRIPT_ERROR", message: "boom" } });
  assert.equal(failed.ok, false);
  assert.match(failed.error, /SCRIPT_ERROR boom/);
  const good = readTask({ state: "COMPLETE", output: { results: [JSON.stringify({ ok: true, problems: [] })] } });
  assert.equal(good.ok, true);
  const bad = readTask({ state: "COMPLETE", output: { results: [JSON.stringify({ ok: false, problems: ["missing X"] })] } });
  assert.equal(bad.ok, false);
  assert.equal(readTask({ state: "COMPLETE", output: { results: ["not json"] } }).ok, false);
});

// Runs the exact script verify-publish sends to Roblox, under Lune, with HttpService swapped for
// serde (Lune has no HttpService) and `require` of a ModuleScript swapped for running its Source
// (Lune cannot require an instance; "./X" is a sibling, as on Roblox). `setup` is Luau that makes `game`.
const REQUIRE = `local lune = require
local luau = lune("@lune/luau")
local loaded = {}
local function require(m)
	if type(m) == "string" then
		return lune(m)
	end
	local key = m:GetFullName()
	if loaded[key] == nil then
		local env = { script = m }
		env.require = function(x)
			return require(if type(x) == "string" then m.Parent:FindFirstChild((string.gsub(x, "^%./", ""))) else x)
		end
		loaded[key] = { luau.load(m.Source, { debugName = key, environment = env })() }
	end
	return loaded[key][1]
end`;
function runScript(setup, spec, sha) {
  const script = buildScript(readFileSync("tools/place-check/checker.luau", "utf8"), spec, sha);
  const shimmed = script.replace(
    'local HttpService = game:GetService("HttpService")',
    'local serde = require("@lune/serde")\nlocal HttpService = { JSONDecode = function(_, s) return serde.decode("json", s) end, JSONEncode = function(_, v) return serde.encode("json", v) end }',
  );
  const file = join(mkdtempSync(join(tmpdir(), "verify-")), "run.luau");
  writeFileSync(file, `local roblox = require("@lune/roblox")\n${setup}\n${REQUIRE}\nlocal out = (function(game)\n${shimmed}\nend)(game)\nprint(out)\n`);
  return JSON.parse(execFileSync("lune", ["run", file]).toString());
}

// publish.yml runs this file again after its build with CHECK_PLACE=build/place.rbxl and its PROJECT,
// so the script it is about to send has passed on the very file it is about to upload.
const place = process.env.CHECK_PLACE ?? "build/garden.rbxl";
const project = process.env.CHECK_PLACE ? process.env.PROJECT : "garden.project.json";
test("the Luau execution script verifies a built place and loads its modules", { skip: !existsSync(place) && `${place} not built` }, () => {
  const run = (sha) => runScript(`local game = roblox.deserializePlace(require("@lune/fs").readFile(${JSON.stringify(place)}))`, expectations(project), sha);
  const plain = run(null);
  assert.equal(plain.ok, true, JSON.stringify(plain.problems));
  // what the PROJECT maps under Shared and Kit: Animal Stations ships only its own rules, not all of src/shared
  const rules = expectations(project).expect.filter((e) => e.path[0] === "ReplicatedStorage" && ["Shared", "Kit"].includes(e.path[1]));
  assert.equal(plain.loaded, rules.reduce((n, e) => n + (e.scripts ?? 0), 0));
  const wrong = run("ffffffffffffffffffffffffffffffffffffffff");
  assert.equal(wrong.ok, false);
  assert.match(wrong.problems.join(" "), /build stamp/);
});

test("the Luau execution script fails a version with a module that does not load", () => {
  const setup = `local game = roblox.Instance.new("DataModel")
local shared = roblox.Instance.new("Folder")
shared.Name = "Shared"
shared.Parent = game:GetService("ReplicatedStorage")
for name, source in { Good = 'return require("./Other").n + 1', Other = "return { n = 1 }", Broken = 'error("boom")', Typo = 'return require("./Missing")' } do
	local m = roblox.Instance.new("ModuleScript")
	m.Name = name
	m.Source = source
	m.Parent = shared
end`;
  const out = runScript(setup, { project: "x", expect: [] }, null);
  assert.equal(out.ok, false);
  assert.equal(out.loaded, 2);
  assert.equal(out.problems.length, 2);
  assert.match(out.problems.join("\n"), /ReplicatedStorage\.Shared\.Broken does not load: .*boom/);
  assert.match(out.problems.join("\n"), /ReplicatedStorage\.Shared\.Typo does not load/);
});

test("publish targets: each builds its own game, and a public target must name it", () => {
  const options = /options: \[([^\]]+)\]/.exec(readFileSync(".github/workflows/publish.yml", "utf8"))[1].split(",").map((s) => s.trim());
  assert.deepEqual(options.sort(), Object.keys(TARGETS).sort());
  for (const name of options) {
    const game = /^(\w+)-/.exec(name)?.[1] ?? "default";
    assert.equal(TARGETS[name].project, `${game}.project.json`, name);
  }
  const live = { declared: "animal-stations\r\n", placeId: "222", publicIds: "111, 222\n" };
  assert.deepEqual(target("stations-staging"), { project: "stations.project.json", restart: false, name: "animal-stations" });
  assert.deepEqual(target("stations-staging", { placeId: "333", publicIds: live.publicIds }).restart, false);
  assert.deepEqual(target("stations-production", live), { project: "stations.project.json", restart: true, name: "animal-stations" });
  assert.throws(() => target("stations-production", { ...live, declared: "" }), /must set the variable ROBLOX_PROJECT to "animal-stations"/);
  // REL-1: Animal Stations' place set up on the target that builds Bake Rush.
  assert.throws(() => target("production", live), /builds "roblox-studio-pilot"/);
  assert.throws(() => target("stations-staging", { declared: "egg-garden" }), /builds "animal-stations"/);
  // REL-1: the public place reached through a target with no tag rule and no reviewer.
  assert.throws(() => target("stations-staging", { placeId: "222", publicIds: live.publicIds }), /only a production target may publish to it/);
  assert.throws(() => target("stations-production", { ...live, publicIds: "" }), /ROBLOX_PUBLIC_PLACE_IDS/);
  assert.throws(() => target("stations-production", { ...live, placeId: "22" }), /ROBLOX_PUBLIC_PLACE_IDS/);
  assert.throws(() => target("stations-production", { ...live, placeId: "", publicIds: "" }), /ROBLOX_PUBLIC_PLACE_IDS/);
  assert.throws(() => target("stations-live"), /unknown target/);
  assert.throws(() => target("toString"), /unknown target/);
});

test("publish.yml publishes only after the saved version is verified", () => {
  const yml = readFileSync(".github/workflows/publish.yml", "utf8");
  const at = (s) => {
    assert.ok(yml.includes(s), s);
    return yml.indexOf(s);
  };
  const order = ["run: node tools/publish-target.mjs", "versionType=Saved", "VERSION: ${{ steps.save.outputs.version }}", "versionType=Published", "VERSION: ${{ steps.publish.outputs.version }}", ":restartServers"].map(at);
  assert.deepEqual(order, [...order].sort((a, b) => a - b));
  assert.equal(yml.split("versionType=").length, 3);
  assert.ok(!/continue-on-error/.test(yml));
});

import { checkScope, globToRegExp } from "../check-scope.mjs";

test("globToRegExp handles *, ** and folder prefixes", () => {
  assert.ok(globToRegExp("src/kit/*.luau").test("src/kit/RateLimit.luau"));
  assert.ok(!globToRegExp("src/kit/*.luau").test("src/kit/sub/X.luau"));
  assert.ok(globToRegExp("src/kit/**").test("src/kit/sub/X.luau"));
  assert.ok(globToRegExp("src/kit/").test("src/kit/a/b.luau"));
  assert.ok(globToRegExp("docs/**/*.md").test("docs/a/b/c.md"));
  assert.ok(globToRegExp("docs/**/*.md").test("docs/c.md"));
  assert.ok(!globToRegExp("ci.yml").test("ciXyml"));
  assert.ok(globToRegExp("src/**/x.luau").test("src/x.luau"));
  assert.ok(globToRegExp("src/**/x.luau").test("src/a/b/x.luau"));
  assert.ok(!globToRegExp("src/**/x.luau").test("src/evilx.luau"));
});

test("checkScope enforces the changed tasks' files", () => {
  const tasks = {
    "studio/tasks/X-001.json": { task_id: "X-001", files: ["src/kit/**"], tests: ["Kit.spec.luau"] },
    "studio/tasks/OLD-001.json": { task_id: "OLD-001" },
  };
  const load = (f) => tasks[f];
  assert.equal(checkScope(["src/kit/A.luau"], load).ok, false); // no task file changed
  const ok = checkScope(["studio/tasks/X-001.json", "src/kit/A.luau", "tests/Kit.spec.luau", "tests/run.luau"], load);
  assert.equal(ok.ok, true);
  const out = checkScope(["studio/tasks/X-001.json", "src/garden/Profiles.luau"], load);
  assert.equal(out.ok, false);
  assert.deepEqual(out.outside, ["src/garden/Profiles.luau"]);
  const legacy = checkScope(["studio/tasks/OLD-001.json", "anything.txt"], load);
  assert.equal(legacy.ok, true);
  assert.deepEqual(legacy.legacy, ["OLD-001"]);
  // A legacy task alongside a scoped one does not switch enforcement off (QA on PR #16).
  const mixed = checkScope(["studio/tasks/OLD-001.json", "studio/tasks/X-001.json", "src/garden/Profiles.luau", "src/kit/A.luau"], load);
  assert.equal(mixed.ok, false);
  assert.deepEqual(mixed.outside, ["src/garden/Profiles.luau"]);
});
