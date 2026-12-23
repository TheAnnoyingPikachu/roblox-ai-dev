--!strict
-- Headless test runner: `lune run tests/run`.
-- Writes test-results.json (machine-readable evidence) and exits 1 on any failure.
-- Every *.spec.luau in tests/ must be listed in SPECS, so a spec can't be skipped silently.
--
-- Fast loop for one task: `lune run tests/run SaveStore Kit` runs only the specs whose file name
-- contains one of the arguments (a task file's `tests` list). CI always runs everything.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")

local SPECS = {
	["LiveTuning.spec.luau"] = function()
		require("./LiveTuning.spec")
	end,
	["Compile.spec.luau"] = function()
		require("./Compile.spec")
	end,
	["StationGoals.spec.luau"] = function()
		require("./StationGoals.spec")
	end,
	["StationNotices.spec.luau"] = function()
		require("./StationNotices.spec")
	end,
	["StationIntro.spec.luau"] = function()
		require("./StationIntro.spec")
	end,
	["BreachRules.spec.luau"] = function()
		require("./BreachRules.spec")
	end,
	["RumbleRules.spec.luau"] = function()
		require("./RumbleRules.spec")
	end,
	["RumbleData.spec.luau"] = function()
		require("./RumbleData.spec")
	end,
	["RumbleJudging.spec.luau"] = function()
		require("./RumbleJudging.spec")
	end,
	["RumbleCampaign.spec.luau"] = function()
		require("./RumbleCampaign.spec")
	end,
	["PowerFlipbooks.spec.luau"] = function()
		require("./PowerFlipbooks.spec")
	end,
	["StationRewards.spec.luau"] = function()
		require("./StationRewards.spec")
	end,
	["FishingRules.spec.luau"] = function()
		require("./FishingRules.spec")
	end,
	["TrainGames.spec.luau"] = function()
		require("./TrainGames.spec")
	end,
	["BroodGames.spec.luau"] = function()
		require("./BroodGames.spec")
	end,
	["DigRules.spec.luau"] = function()
		require("./DigRules.spec")
	end,
	["WaveRuns.spec.luau"] = function()
		require("./WaveRuns.spec")
	end,
	["RewardRules.spec.luau"] = function()
		require("./RewardRules.spec")
	end,
	["BakeRules.spec.luau"] = function()
		require("./BakeRules.spec")
	end,
	["SaveRules.spec.luau"] = function()
		require("./SaveRules.spec")
	end,
	["RelayRules.spec.luau"] = function()
		require("./RelayRules.spec")
	end,
	["StyleRules.spec.luau"] = function()
		require("./StyleRules.spec")
	end,
	["ProgressRules.spec.luau"] = function()
		require("./ProgressRules.spec")
	end,
	["Rng.spec.luau"] = function()
		require("./Rng.spec")
	end,
	["CombatRules.spec.luau"] = function()
		require("./CombatRules.spec")
	end,
	["WaveRules.spec.luau"] = function()
		require("./WaveRules.spec")
	end,
	["BossRules.spec.luau"] = function()
		require("./BossRules.spec")
	end,
	["BlessingRules.spec.luau"] = function()
		require("./BlessingRules.spec")
	end,
	["RunRules.spec.luau"] = function()
		require("./RunRules.spec")
	end,
	["MetaRules.spec.luau"] = function()
		require("./MetaRules.spec")
	end,
	["NightProgress.spec.luau"] = function()
		require("./NightProgress.spec")
	end,
	["GardenConfig.spec.luau"] = function()
		require("./GardenConfig.spec")
	end,
	["WorldRules.spec.luau"] = function()
		require("./WorldRules.spec")
	end,
	["GardenRules.spec.luau"] = function()
		require("./GardenRules.spec")
	end,
	["HatchRules.spec.luau"] = function()
		require("./HatchRules.spec")
	end,
	["GardenProgress.spec.luau"] = function()
		require("./GardenProgress.spec")
	end,
	["DashRules.spec.luau"] = function()
		require("./DashRules.spec")
	end,
	["TradeRules.spec.luau"] = function()
		require("./TradeRules.spec")
	end,
	["WheelRules.spec.luau"] = function()
		require("./WheelRules.spec")
	end,
	["WheelDuelRules.spec.luau"] = function()
		require("./WheelDuelRules.spec")
	end,
	["StationRules.spec.luau"] = function()
		require("./StationRules.spec")
	end,
	["TrainFx.spec.luau"] = function()
		require("./TrainFx.spec")
	end,
	["ValleyMap.spec.luau"] = function()
		require("./ValleyMap.spec")
	end,
	["LevelRules.spec.luau"] = function()
		require("./LevelRules.spec")
	end,
	["ArenaRules.spec.luau"] = function()
		require("./ArenaRules.spec")
	end,
	["LobbyRules.spec.luau"] = function()
		require("./LobbyRules.spec")
	end,
	["BattleRules.spec.luau"] = function()
		require("./BattleRules.spec")
	end,
	["StationProgress.spec.luau"] = function()
		require("./StationProgress.spec")
	end,
	["StationTrade.spec.luau"] = function()
		require("./StationTrade.spec")
	end,
	["StationReasons.spec.luau"] = function()
		require("./StationReasons.spec")
	end,
	["StationRelease.spec.luau"] = function()
		require("./StationRelease.spec")
	end,
	["StationSaves.spec.luau"] = function()
		require("./StationSaves.spec")
	end,
	["WheelQte.spec.luau"] = function()
		require("./WheelQte.spec")
	end,
	["WheelShow.spec.luau"] = function()
		require("./WheelShow.spec")
	end,
	["WheelCardLook.spec.luau"] = function()
		require("./WheelCardLook.spec")
	end,
	["WheelJudge.spec.luau"] = function()
		require("./WheelJudge.spec")
	end,
	["WheelStats.spec.luau"] = function()
		require("./WheelStats.spec")
	end,
	["WheelCampaign.spec.luau"] = function()
		require("./WheelCampaign.spec")
	end,
	["WheelRun.spec.luau"] = function()
		require("./WheelRun.spec")
	end,
	["WheelPay.spec.luau"] = function()
		require("./WheelPay.spec")
	end,
	["ReelCards.spec.luau"] = function()
		require("./ReelCards.spec")
	end,
	["WheelMode.spec.luau"] = function()
		require("./WheelMode.spec")
	end,
	["WheelLesson.spec.luau"] = function()
		require("./WheelLesson.spec")
	end,
	["WarCamp.spec.luau"] = function()
		require("./WarCamp.spec")
	end,
	["StationAssets.spec.luau"] = function()
		require("./StationAssets.spec")
	end,
	["AnimalMoves.spec.luau"] = function()
		require("./AnimalMoves.spec")
	end,
	["UiLayout.spec.luau"] = function()
		require("./UiLayout.spec")
	end,
	["FightFx.spec.luau"] = function()
		require("./FightFx.spec")
	end,
	["NightAssets.spec.luau"] = function()
		require("./NightAssets.spec")
	end,
	["GardenAssets.spec.luau"] = function()
		require("./GardenAssets.spec")
	end,
	["LoginRules.spec.luau"] = function()
		require("./LoginRules.spec")
	end,
	["Kit.spec.luau"] = function()
		require("./Kit.spec")
	end,
	["SaveStore.spec.luau"] = function()
		require("./SaveStore.spec")
	end,
	["Purity.spec.luau"] = function()
		require("./Purity.spec")
	end,
}

local T = require("./framework")

local unlisted = {}
for _, file in fs.readDir("tests") do
	if string.match(file, "%.spec%.luau$") and SPECS[file] == nil then
		table.insert(unlisted, file)
	end
end
if #unlisted > 0 then
	print(`ERROR: spec files not registered in tests/run.luau: {table.concat(unlisted, ", ")}`)
	process.exit(1)
end

local filters = process.args
local function selected(file: string): boolean
	if #filters == 0 then
		return true
	end
	for _, f in filters do
		if string.find(file, (string.gsub(f, "%.spec%.luau$", "")), 1, true) then
			return true
		end
	end
	return false
end

local loadErrors = {}
for file, load in SPECS do
	if not selected(file) then
		continue
	end
	local ok, err = pcall(load)
	if not ok then
		table.insert(loadErrors, `{file}: {err}`)
	end
end

local results = T.results()
local failed = 0
for _, result in results do
	if result.passed then
		print(`  PASS  {result.suite} > {result.name}`)
	else
		failed += 1
		print(`  FAIL  {result.suite} > {result.name}\n        {result.error}`)
	end
end
for _, err in loadErrors do
	print(`  ERROR {err}`)
end

local total = #results
print(`\n{total - failed}/{total} passed, {failed} failed, {#loadErrors} load errors`)

fs.writeFile(
	"test-results.json",
	serde.encode("json", {
		total = total,
		passed = total - failed,
		failed = failed,
		loadErrors = loadErrors,
		-- Non-empty means a partial run: not valid as task evidence (CLAUDE.md rule 3).
		filters = filters,
		results = results,
	}, true)
)

if failed > 0 or #loadErrors > 0 or total == 0 then
	process.exit(1)
end
