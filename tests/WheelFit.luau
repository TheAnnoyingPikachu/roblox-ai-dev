--!strict
-- Fits the Wheel Duel campaign's foe sizes with bots (decision 0199, P9). Not a spec: it is run by hand,
--   lune run tests/WheelFit table [seeds]            the bots' win rates, rounds and stars of each region as the tables stand
--   lune run tests/WheelFit fit [from] [to] [seeds]  bisects every battle's foe health and hit to the targets below
--   lune run tests/WheelFit probe <region>           one region's win rate across a sweep of sizes
--   lune run tests/WheelFit levels [seeds]           the good bot's win rates of each region for teams of other levels
--   lune run tests/WheelFit campaign [seeds] [level] how often a whole region's walk is cleared, with health carried between levels
--   lune run tests/WheelFit refit [from] [to] [seeds] scales each region's hit so the good bot clears a walk at TARGET.clear (prints DMG rows)
--   lune run tests/WheelFit modes [seeds]            the bounty under each twist and the ten-floor tower, by the bots (P12; `WheelMode`)
-- `fit` prints the tables as P9 fitted them, level by level from full health. The stored `HP` is `fit 1 10 150` (other seed
-- counts give slightly different numbers); the stored `DMG` is that `fit` table then `refit 1 10 150` (P10a), which scales the
-- STORED `DMG` in place (so a fresh `fit` is pasted in first) until a walk with health carried clears at `TARGET.clear`.
-- `table` and `campaign` are the decision's bot tables; their seeds are the fit's, so they are in-sample: use the specs for
-- fresh dice.

local process = require("@lune/process")

local RumbleData = require("../src/shared/RumbleData")
local StationProgress = require("../src/shared/StationProgress")
local W = require("../src/shared/WheelDuelRules")
local WheelCampaign = require("../src/shared/WheelCampaign")
local WheelMode = require("../src/shared/WheelMode")
local WheelRun = require("../src/shared/WheelRun")
local WheelShow = require("../src/shared/WheelShow")

local Policy = {
	perfect = { hit = 1, aim = 1 },
	good = { hit = 0.7, aim = 0.7 },
	mid = { hit = 0.4, aim = 0.4 },
	poor = { hit = 0.25, aim = 0.25 },
}

-- The bot's own dice (the run's Rng is never touched).
local function dice(seed: number): () -> number
	local x = seed * 7919 + 1
	return function()
		x = (x * 48271) % 2147483647
		return x / 2147483647
	end
end

type Result = { won: boolean, rounds: number, stars: number, lost: number }
type Size = { hp: number, dmg: number }

-- One battle played by `policy` with `team`, to its end (a fight past 40 rounds is given up). `lost` is the team's
-- health gone at the end, as a share of its whole.
local function play(
	stage: number,
	level: number,
	team: any,
	titan: number?,
	policy: any,
	seed: number,
	size: Size?
): Result
	local fighters = WheelShow.fighters(team, titan)
	local opts = WheelCampaign.options(stage, level)
	assert(opts, "a battle")
	if size then
		opts.foeHp, opts.foeDmg = size.hp, size.dmg
	end
	local run = W.new(fighters, seed, opts)
	assert(run, "a run")
	local rnd = dice(seed)
	for _ = 1, 20000 do
		if run.phase == "over" or run.round > 40 then
			break
		end
		local ok = W.apply(run, WheelShow.bot(run, policy, rnd))
		assert(ok, "the bot's input was refused")
	end
	local hp, max = 0, 0
	for _, u in run.me do
		hp += u.hp
		max += u.maxHp
	end
	local won = run.result == "won"
	return {
		won = won,
		rounds = run.round,
		stars = WheelCampaign.stars(if won then "won" else "lost", run.stats, stage),
		lost = 1 - hp / max,
	}
end

type Rate = { win: number, rounds: number, stars: number, lost: number }

-- `policy` over `seeds` fixed seeds of one battle at `size` (the tables' own when nil), for the reference team of
-- `stage` (at the level `need`, when given). `rounds` is the mean of the wins'.
local function measure(stage: number, level: number, policy: any, seeds: number, size: Size?, need: number?): Rate
	local team, titan = WheelCampaign.reference(stage, need)
	local won, rounds, stars, lost = 0, 0, 0, 0
	for seed = 1, seeds do
		local r = play(stage, level, team, titan, policy, seed * 131 + level, size)
		lost += r.lost
		stars += r.stars
		if r.won then
			won += 1
			rounds += r.rounds
		end
	end
	return {
		win = won / seeds,
		rounds = if won > 0 then rounds / won else 0,
		stars = stars / seeds,
		lost = lost / seeds,
	}
end

-- Bisects in logs: the value in `lo`..`hi` at which `f` crosses `target` (`f` rises with it when `up`).
local function solve(f: (number) -> number, lo: number, hi: number, target: number, up: boolean): number
	for _ = 1, 14 do
		local mid = math.sqrt(lo * hi)
		if (f(mid) > target) == up then
			hi = mid
		else
			lo = mid
		end
	end
	return math.sqrt(lo * hi)
end

-- What each battle should be like: `WheelCampaign.TARGET`. Each region's `ease` then scales the hit so the good bot wins
-- the regular levels at `win` on average, and the boss's own ease so it wins that at `boss`.
local TARGET = WheelCampaign.TARGET
local ROUNDS, SHORT, HIT, WIN, BOSS = TARGET.rounds, TARGET.short, TARGET.hit, TARGET.win, TARGET.boss

-- A plain foe's hit at multiplier 1 in the rules (`K.damage.FOE_BASE`).
local FOE_BASE = W.K.damage.FOE_BASE

-- The average health and guard of the region's reference team.
local function teamOf(stage: number): (number, number)
	local team, titan = WheelCampaign.reference(stage)
	local fighters = WheelShow.fighters(team, titan)
	local hp, guard = 0, 0
	for _, f in fighters do
		hp += f.hp / #fighters
		guard += (f.guard or 0) / #fighters
	end
	return hp, guard
end

-- A region walked from level 1 by `policy` through `WheelRun` (the health carried, healed and floored, the boss's one
-- retry) until it is cleared or lost, for the reference team at animal level `need` (the region's own when nil). Returns
-- whether it was cleared and the fights it took.
local function walk(stage: number, policy: any, seed: number, need: number?): (boolean, number)
	local team, titan = WheelCampaign.reference(stage, need)
	local run = WheelRun.new(stage, #team, 0) :: WheelRun.Run
	local fought = 0
	while true do
		local level = WheelRun.level(run, team, titan) :: WheelRun.Level
		fought += 1
		assert(fought <= WheelRun.LEVELS + 1, "a walk is ten levels and at most the boss's retry")
		local rules = W.new(level.fighters, seed * 1000 + fought, level.opts)
		assert(rules, "a level makes a run")
		local rnd = dice(seed * 1000 + fought)
		local verdict = WheelRun.verdict(rules)
		for _ = 1, 20000 do
			if verdict ~= nil then
				break
			end
			assert(W.apply(rules, WheelShow.bot(rules, policy, rnd)), "the bot's input was refused")
			verdict = WheelRun.verdict(rules)
		end
		local out =
			WheelRun.finish(run, verdict or "lost", rules.stats, WheelRun.shares(rules), fought) :: WheelRun.Outcome
		if out.run == nil then
			return out.kind == "cleared", fought
		end
		run = out.run
	end
end

-- One level (a bounty's with its twist, a tower floor) played to its end by `policy`: "won" or "lost", and the rules' run.
local function fightOf(level: WheelRun.Level, policy: any, seed: number): (string, any)
	local rules = W.new(level.fighters, seed, level.opts)
	assert(rules, "a level makes a run")
	local rnd = dice(seed)
	local verdict = WheelRun.verdict(rules)
	for _ = 1, 20000 do
		if verdict ~= nil then
			break
		end
		assert(W.apply(rules, WheelShow.bot(rules, policy, rnd)), "the bot's input was refused")
		verdict = WheelRun.verdict(rules)
	end
	return verdict or "lost", rules
end

-- A tower climb of region `stage` by `policy` for the reference team at animal level `need`: whether all ten floors were
-- won (a loss ends it) and how many were.
local function climb(stage: number, need: number, policy: any, seed: number): (boolean, number)
	local team, titan = WheelCampaign.reference(stage, need)
	local run = WheelRun.new(stage, #team, 0) :: WheelRun.Run
	local won = 0
	while true do
		local level = WheelRun.level(run, team, titan) :: WheelRun.Level
		local verdict, rules = fightOf(level, policy, seed * 1000 + run.level)
		local out = WheelMode.finish(run, verdict, rules.stats, WheelRun.shares(rules), 0) :: WheelRun.Outcome
		if out.kind == "lost" then
			return false, won
		end
		won += 1
		if out.run == nil then
			return true, won
		end
		run = out.run
	end
end

local mode = process.args[1] or "table"

if mode == "probe" then
	local stage = tonumber(process.args[2]) or 1
	print(`region {stage}: the good bot by size (hp = dmg^2)`)
	for _, d in { 0.5, 1, 2, 3, 4, 6, 8, 12 } do
		local size = { hp = d * d, dmg = d }
		local reg, boss = { win = 0, rounds = 0 }, measure(stage, 10, Policy.good, 40, size)
		for level = 1, 9 do
			local m = measure(stage, level, Policy.good, 20, size)
			reg.win += m.win / 9
			reg.rounds += m.rounds / 9
		end
		print(
			string.format(
				"dmg x%.1f hp x%.1f: regular %.0f%% (%.1f rounds), boss %.0f%% (%.1f rounds)",
				d,
				d * d,
				reg.win * 100,
				reg.rounds,
				boss.win * 100,
				boss.rounds
			)
		)
	end
elseif mode == "fit" then
	local from, to = tonumber(process.args[2]) or 1, tonumber(process.args[3]) or WheelCampaign.REGIONS
	local seeds = tonumber(process.args[4]) or 60
	local out: { [number]: { hp: { number }, dmg: { number } } } = {}
	for stage = from, to do
		local avgHp, avgGuard = teamOf(stage)
		out[stage] = { hp = {}, dmg = {} }
		local base = avgHp / (FOE_BASE * (1 - avgGuard))
		local hps = {}
		for level = 1, WheelCampaign.LEVELS do
			local rounds = if stage == 1 then SHORT[level] else ROUNDS[level]
			hps[level] = solve(function(x: number): number
				return measure(stage, level, Policy.good, seeds, { hp = x, dmg = 0.05 }).rounds
			end, 0.2, 400, rounds, true)
		end
		local function dmgOf(level: number, ease: number): Size
			return { hp = hps[level], dmg = HIT[level] * base * ease }
		end
		local function regular(ease: number): number
			local sum = 0
			for level = 1, 9 do
				sum += measure(stage, level, Policy.good, seeds, dmgOf(level, ease)).win / 9
			end
			return sum
		end
		local ease = solve(regular, 0.05, 20, WIN, false)
		local boss = solve(function(x: number): number
			return measure(stage, 10, Policy.good, seeds, dmgOf(10, x)).win
		end, 0.05, 20, BOSS, false)
		print(
			string.format("region %d: team hp %.0f guard %.2f; ease %.2f boss %.2f", stage, avgHp, avgGuard, ease, boss)
		)
		for level = 1, WheelCampaign.LEVELS do
			local size = dmgOf(level, if level == 10 then boss else ease)
			out[stage].hp[level], out[stage].dmg[level] = size.hp, size.dmg
			local m = measure(stage, level, Policy.good, seeds, size)
			print(
				string.format(
					"  %d %2d hp %.3f dmg %.3f -> win %.2f rounds %.2f lost %.2f",
					stage,
					level,
					size.hp,
					size.dmg,
					m.win,
					m.rounds,
					m.lost
				)
			)
		end
	end
	for _, name in { "hp", "dmg" } do
		print("WheelCampaign." .. string.upper(name) .. " = {")
		for stage = from, to do
			local cells = {}
			for level = 1, WheelCampaign.LEVELS do
				table.insert(cells, string.format("%.3g", (out[stage] :: any)[name][level]))
			end
			print("\t{ " .. table.concat(cells, ", ") .. " },")
		end
		print("}")
	end
elseif mode == "campaign" then
	-- how often a walk of a whole region (a loss goes back to level 1, the boss has one retry) is cleared, by each bot
	local seeds = tonumber(process.args[2]) or 60
	local need = tonumber(process.args[3])
	print("region | cleared % of walks (mean fights a walk) by the perfect / good / middling bot")
	for stage = 1, WheelCampaign.REGIONS do
		local cells = {}
		for _, name in { "perfect", "good", "mid" } do
			local cleared, fights = 0, 0
			for seed = 1, seeds do
				local ok, n = walk(stage, Policy[name], seed, need)
				cleared += if ok then 1 else 0
				fights += n
			end
			table.insert(cells, string.format("%3.0f%% (%4.1f)", cleared / seeds * 100, fights / seeds))
		end
		print(string.format("%2d  %s", stage, table.concat(cells, "   ")))
	end
elseif mode == "modes" then
	-- P12: the bounty of each region (levels 4 to 8, the reference team of the region's own level, from full health) under
	-- each twist, and the ten-floor tower (the reference team of the region's own level and of the next region's)
	local seeds = tonumber(process.args[2]) or 30
	print(
		"bounty | region | the good bot's win % by twist: none / Iron Legion / Fury / Drought (levels 4 to 8 averaged)"
	)
	for stage = 1, WheelCampaign.REGIONS do
		local p = StationProgress.defaults(0)
		p.best = (stage - 1) * WheelRun.LEVELS
		local team, titan = WheelCampaign.reference(stage)
		local plain = 0
		for level = 4, 8 do
			plain += measure(stage, level, Policy.good, seeds).win / 5
		end
		local cells = { string.format("%3.0f", plain * 100) }
		for twist = 0, 2 do
			local rate = 0
			for day = twist, 14, 3 do -- (five days of each twist, one for each level)
				local level = WheelMode.bountyLevel(p, day, team, titan) :: WheelRun.Level
				local won = 0
				for seed = 1, seeds do
					local verdict = fightOf(level, Policy.good, seed * 131 + level.level)
					won += if verdict == "won" then 1 else 0
				end
				rate += won / seeds / 5
			end
			table.insert(cells, string.format("%3.0f", rate * 100))
		end
		print(string.format("%2d      %s", stage, table.concat(cells, "  ")))
	end
	print(
		"tower | region | climbs of ten floors cleared % (mean floors won) by the perfect / good / mid bot, for a team of the region's level | of the next region's"
	)
	for stage = 1, WheelCampaign.REGIONS - 1 do -- (the tower's region is the one under the highest: never the tenth)
		local need = RumbleData.NEEDS
		local row = {}
		for _, level in { need[stage], need[math.min(stage + 1, WheelCampaign.REGIONS)] } do
			local cells = {}
			for _, name in { "perfect", "good", "mid" } do
				local cleared, floors = 0, 0
				for seed = 1, seeds do
					local ok, n = climb(stage, level, Policy[name], seed)
					cleared += if ok then 1 else 0
					floors += n
				end
				table.insert(cells, string.format("%3.0f%% (%4.1f)", cleared / seeds * 100, floors / seeds))
			end
			table.insert(row, table.concat(cells, "  "))
		end
		print(string.format("%2d      %s", stage, table.concat(row, "  |  ")))
	end
elseif mode == "refit" then
	-- scales each region's whole row of `DMG` so that the good bot clears a walk of the region at `TARGET.clear`, with the
	-- health carried between levels (the per-level tables above were fitted level by level, from full health)
	local from, to = tonumber(process.args[2]) or 1, tonumber(process.args[3]) or WheelCampaign.REGIONS
	local seeds = tonumber(process.args[4]) or 150
	local target = WheelCampaign.TARGET.clear
	local rows: { string } = {}
	for stage = from, to do
		local row = WheelCampaign.DMG[stage]
		local base = table.clone(row)
		local function clearAt(k: number): number
			for level = 1, #base do
				row[level] = base[level] * k
			end
			local cleared = 0
			for seed = 1, seeds do
				cleared += if walk(stage, Policy.good, seed) then 1 else 0
			end
			return cleared / seeds
		end
		local k = solve(clearAt, 0.1, 1.5, target, false)
		local at = clearAt(k)
		local text = {}
		for level = 1, #base do
			text[level] = string.format("%.3g", row[level])
		end
		table.insert(rows, "\t{ " .. table.concat(text, ", ") .. " },")
		print(string.format("region %2d: hit x%.3f, the good bot clears %.0f%% of %d walks", stage, k, at * 100, seeds))
		for level = 1, #base do
			row[level] = base[level] -- (put the table back: a run of this tool changes nothing)
		end
	end
	print("WheelCampaign.DMG = {")
	for _, r in rows do
		print(r)
	end
	print("}")
elseif mode == "levels" then
	-- the good bot's win % on levels 1 to 9 (and the boss) of each region, for reference teams of other animal levels
	local seeds = tonumber(process.args[2]) or 30
	local teams = { 0, 4, 8, 16, 24, 36, 42, 70 }
	print("region | team level: " .. table.concat(teams, "      "))
	for stage = 1, WheelCampaign.REGIONS do
		local cells = {}
		for _, team in teams do
			local reg = 0
			for level = 1, 9 do
				reg += measure(stage, level, Policy.good, seeds, nil, team).win / 9
			end
			local boss = measure(stage, 10, Policy.good, seeds, nil, team).win
			table.insert(cells, string.format("%3.0f/%3.0f", reg * 100, boss * 100))
		end
		print(string.format("%2d (needs %2d)  %s", stage, RumbleData.NEEDS[stage], table.concat(cells, "  ")))
	end
elseif mode == "table" then
	local seeds = tonumber(process.args[2]) or 40
	print("region | win % of perfect / good / mid / poor on levels 1-9 and the boss | good: rounds, stars")
	for stage = 1, WheelCampaign.REGIONS do
		local cells = {}
		for _, name in { "perfect", "good", "mid", "poor" } do
			local reg = 0
			for level = 1, 9 do
				reg += measure(stage, level, Policy[name], seeds, nil).win / 9
			end
			local boss = measure(stage, 10, Policy[name], seeds, nil).win
			table.insert(cells, string.format("%3.0f/%3.0f", reg * 100, boss * 100))
		end
		local rounds, stars = 0, 0
		for level = 1, 10 do
			local m = measure(stage, level, Policy.good, seeds, nil)
			rounds += m.rounds / 10
			stars += m.stars / 10
		end
		print(string.format("%2d  %s | %.1f rounds, %.2f stars", stage, table.concat(cells, "  "), rounds, stars))
	end
end
