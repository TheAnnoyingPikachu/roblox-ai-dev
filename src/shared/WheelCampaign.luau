--!strict
-- The hundred fights of the Wheel Duel campaign (decision 0199, P9): for each battle of the ten regions of ten, its
-- foes, their reels, how hard they are sized, and what the stars ask. Pure data and small functions, built beside the
-- live card combat's tables (`RumbleData.STAGES`, `RumbleCampaign`) and never reaching them: nothing in the game
-- calls this yet (P10's glue will), so no remote, request or save changes here.
--
-- A level is one fight (decision 2). The foes of a region are its pools' (`RumbleData.STAGES`: who it fights at levels
-- 1 to 3, 4 to 6 and 7 to 10, its elites, its boss), so the War Map's names and the Legion's looks carry over. The
-- first six battles are short (one foe, then two); from the seventh a fight is three. From level 4 the last foe is an
-- elite; level 10 is the region's boss and two of its guards, as in v5's third fight.
--
-- Foes are sized by the battle's number, not by the team (assumption of 0199, decision 0188): a region asks for an
-- animal level (`RumbleData.NEEDS`) and `HP` and `DMG` are fitted with bots so that a team of the War Map's reference
-- animals at that level clears a regular level most of the time when a human pressing 70% of its beats plays it.
-- `tests/WheelFit.luau` makes the tables again (the stored `HP` is `fit 1 10 150`; the stored `DMG` is that, then
-- `refit 1 10 150`, so a walk of a region with health carried is cleared as `TARGET.clear` says: decision 0199, P10a);
-- `WheelCampaign.spec` and `WheelRun.spec` hold the bots' win and clear rates in their bands.
-- Every number is a draft, to be retuned with the owner's notes.

local LevelRules = require("./LevelRules")
local RumbleData = require("./RumbleData")
local StationConfig = require("./StationConfig")
local StationRules = require("./StationRules")
local W = require("./WheelDuelRules")

local WheelCampaign = {}

WheelCampaign.REGIONS, WheelCampaign.LEVELS = #RumbleData.STAGES, RumbleData.LEVELS

-- v5's health by foe tier (grunt, brute, guard, captain), times the foe's kind (the card combat's health shares:
-- an archer is frail, an ogre or a dragon tough, a golem the toughest).
WheelCampaign.TIER = { grunt = 60, elite = 110, guard = 90, boss = 260 }
WheelCampaign.KIND_HP = { knight = 1, archer = 0.7, mage = 0.8, ogre = 1.5, cavalry = 1.1, golem = 2, dragon = 1.6 }

-- The foes of each fight, by battle number: one, one, then two up to the sixth, then three.
local function countOf(n: number, level: number): number
	if level >= WheelCampaign.LEVELS or n >= 7 then
		return 3
	end
	return if n <= 2 then 1 else 2
end

-- Region 1's levels that bring a new Legion foe in, so it is met for sure: the first foe of the fight.
local INTRODUCES = { [3] = "cavalry", [5] = "heavy_knight", [7] = "battle_priest" } :: { [number]: string }

-- The `k`th of a battle's foes from `list`: a start fixed by the battle's number (no dice, the same fight every
-- time) and moving on between battles, then the list in turn, so a fight of up to as many foes as the list has never
-- repeats one.
local function pickFrom(list: { string }, n: number, k: number): string
	local start = math.floor((n * 0.6180339887 % 1) * #list) -- (the golden ratio's steps spread any list evenly)
	return list[(start + k - 1) % #list + 1]
end

local function valid(stage: number, level: number): boolean
	return type(stage) == "number"
		and type(level) == "number"
		and stage == math.floor(stage)
		and level == math.floor(level)
		and stage >= 1
		and stage <= WheelCampaign.REGIONS
		and level >= 1
		and level <= WheelCampaign.LEVELS
end

local function foeOf(id: string, tier: string, boss: boolean?): W.Foe
	local cfg = StationConfig.foe(id)
	local kind = WheelCampaign.KIND_HP[if cfg then cfg.kind else "knight"] or 1
	return {
		id = id,
		name = if cfg then cfg.name else id,
		hp = math.max(1, math.round(WheelCampaign.TIER[tier] * kind)),
		boss = if boss then true else nil,
	}
end

-- The foes of battle (`stage`, `level`) in the order they stand, or nil outside the ten regions of ten.
function WheelCampaign.foes(stage: number, level: number): { W.Foe }?
	if not valid(stage, level) then
		return nil
	end
	local st = RumbleData.STAGES[stage]
	local n = RumbleData.number(stage, level)
	local pool = st.pools[math.min(#st.pools, (level - 1) // 3 + 1)]
	local out: { W.Foe } = {}
	if level == WheelCampaign.LEVELS then -- the boss and two of its guard
		table.insert(out, foeOf(pickFrom(pool, n, 1), "guard"))
		table.insert(out, foeOf(st.boss, "boss", true))
		table.insert(out, foeOf(pickFrom(pool, n, 2), "guard"))
		return out
	end
	for k = 1, countOf(n, level) do
		table.insert(out, foeOf(pickFrom(pool, n, k), "grunt"))
	end
	if level >= 4 then -- the last foe of the later levels is an elite
		local list = st.elites or pool
		out[#out] = foeOf(pickFrom(list, n, #out), "elite") -- (the place it takes: not a repeat of the foes before it)
	end
	local intro = if stage == 1 then INTRODUCES[level] else nil
	if intro then
		out[1] = foeOf(intro, "grunt")
	end
	return out
end

-- The Legion's reels, five of them: v5's three fights' (the outer ring, the barricade, the captain), then two harder
-- ones with fewer Skulls that the later regions meet. A Skull on its reel is a turn it loses.
WheelCampaign.REELS = {
	{
		top = { "eclaw", "eclaw", "egore", "ebite", "skull" },
		bot = { "skull", "fizzle", "dbl", "amp3", "fizzle", "skull", "half", "fizzle" },
	},
	{
		top = { "eclaw", "egore", "ebite", "ebite", "skull" },
		bot = { "skull", "fizzle", "dbl", "amp3", "amp3", "half", "fizzle", "skull" },
	},
	{
		top = { "eclaw", "egore", "ebite", "ebite", "eclaw", "skull" },
		bot = { "fizzle", "dbl", "amp3", "amp3", "half", "amp3", "skull", "dbl" },
	},
	{
		top = { "eclaw", "egore", "ebite", "ebite", "eclaw", "ebite" },
		bot = { "dbl", "amp3", "amp3", "half", "amp3", "dbl", "fizzle", "skull" },
	},
	{
		top = { "ebite", "eclaw", "ebite", "egore", "ebite", "ebite" },
		bot = { "amp3", "amp3", "dbl", "amp3", "half", "amp3", "dbl", "skull" },
	},
} :: { { top: { string }, bot: { string } } }

-- Which reels a battle's foes spin: one more every two regions and one more from level 7; a boss's are never under the
-- captain's (the third).
function WheelCampaign.rank(stage: number, level: number): number
	local rank = 1 + (stage - 1) // 2 + (if level >= 7 then 1 else 0)
	if level == WheelCampaign.LEVELS then
		rank = math.max(3, rank)
	end
	return math.min(#WheelCampaign.REELS, rank)
end

-- What the sizes were fitted to (`tests/WheelFit.luau` solves for them; the specs hold bands around them): for a good player (a
-- bot pressing 70% of its beats) at the animal level the region asks, in each level of a region, the rounds a won
-- fight takes (`short`: region 1's, whose first six battles have one or two foes), the share of the team's average
-- health one unparried hit of a plain foe takes before the region's `ease`, and, over the nine regular levels, the share
-- of fights won (`win`) and, of the boss's, `boss`. `clear` (P10a) is what `DMG` was last scaled to: the share of whole
-- walks of a region, health carried, that the good player clears. That refit made each level easier than `win` and
-- `boss` say (the good bot now wins 96% to 99% of the regular levels and 82% to 95% of the bosses), so the specs hold
-- bands, not those two numbers.
WheelCampaign.TARGET = {
	rounds = { 2, 2, 2.5, 3, 3, 3.5, 3.5, 4, 4, 5 },
	short = { 1.4, 1.5, 2, 2.5, 2.5, 3, 3.5, 4, 4, 5 },
	hit = { 0.3, 0.34, 0.38, 0.42, 0.46, 0.5, 0.54, 0.58, 0.62, 0.75 },
	win = 0.88,
	boss = 0.6,
	clear = 0.5,
}

-- How much health the foes have and how hard they hit in each battle (`HP[stage][level]`, `DMG[stage][level]`:
-- multipliers on the fight's own tiers and on v5's foe hit of 14). Fitted with `tests/WheelFit.luau`, which says how.
WheelCampaign.HP = {
	{ 10.5, 7.34, 3.01, 4.18, 5.61, 4.88, 4.01, 6.85, 5.91, 3.12 },
	{ 1.45, 1.34, 3.23, 4.07, 3.77, 5.2, 4.99, 7.82, 5.9, 4.78 },
	{ 5.87, 5.86, 12.5, 13.3, 13.3, 15.3, 13.6, 17.6, 20, 8.87 },
	{ 5.91, 6.01, 14.8, 14.7, 14.2, 17.7, 18.6, 19.8, 24.3, 16 },
	{ 7.32, 7.37, 17.4, 15.4, 12.1, 18.2, 16.7, 18.7, 21.4, 11.3 },
	{ 7.87, 7.92, 18.9, 12.4, 16.8, 17.6, 15, 27.5, 15.7, 13.7 },
	{ 8.61, 8.33, 18.2, 18.4, 16.1, 20.5, 21.4, 22.9, 24.1, 19 },
	{ 8.61, 8.75, 16.3, 25.3, 15.7, 22, 25.6, 21.1, 27.1, 15.4 },
	{ 8.64, 9.69, 20.8, 21.1, 23.9, 17.5, 25.4, 25.4, 21.1, 14 },
	{ 9.04, 10.4, 23.7, 15.3, 22.1, 28.3, 23.5, 22.7, 27.8, 17.9 },
} :: { { number } }
WheelCampaign.DMG = {
	{ 5.65, 6.41, 7.17, 7.93, 8.69, 9.4, 10.2, 10.9, 11.7, 5.18 },
	{ 7.66, 8.69, 9.71, 10.7, 11.8, 12.8, 13.8, 14.8, 15.9, 6.88 },
	{ 22.9, 25.9, 28.9, 32, 35, 38.1, 41.1, 44.2, 47.2, 27 },
	{ 30.3, 34.3, 38.3, 42.4, 46.5, 50.5, 54.5, 58.6, 62.6, 29.5 },
	{ 26.4, 29.9, 33.4, 36.9, 40.5, 44, 47.5, 51, 54.5, 28.8 },
	{ 33.2, 37.7, 42.1, 46.5, 51, 55.4, 59.9, 64, 68.9, 40.4 },
	{ 30.3, 34.3, 38.4, 42.4, 46.4, 50.5, 54.8, 58.6, 62.4, 29.8 },
	{ 33.1, 37.5, 41.9, 46.3, 50.8, 55.2, 59.7, 64.2, 68.7, 39 },
	{ 41, 46.4, 51.9, 57.2, 62.8, 68.5, 73.6, 79.3, 84.9, 48.6 },
	{ 45, 51, 56.9, 62.9, 68.9, 74.8, 80.8, 86.8, 93.3, 50.9 },
} :: { { number } }

-- The multipliers a run's `foeHp` and `foeDmg` take for battle (`stage`, `level`).
function WheelCampaign.size(stage: number, level: number): (number, number)
	return WheelCampaign.HP[stage][level], WheelCampaign.DMG[stage][level]
end

-- The fight, as `WheelDuelRules.new` takes it, or nil outside the ten regions of ten. The damage index is the boss's
-- (v5's third fight hits at x1.5), else the first fight's.
function WheelCampaign.fight(stage: number, level: number): W.Fight?
	local foes = WheelCampaign.foes(stage, level)
	if foes == nil then
		return nil
	end
	local reels = WheelCampaign.REELS[WheelCampaign.rank(stage, level)]
	local names = LevelRules.STAGE_NAMES
	return {
		name = string.upper(`{names[stage]} {level}`),
		foes = foes,
		top = table.clone(reels.top),
		bot = table.clone(reels.bot),
		index = if level == WheelCampaign.LEVELS then 2 else 0,
	}
end

-- What `WheelDuelRules.new` takes beside the fighters for battle (`stage`, `level`): the one fight and its sizing.
function WheelCampaign.options(stage: number, level: number): W.Options?
	local fight = WheelCampaign.fight(stage, level)
	if fight == nil then
		return nil
	end
	local hp, dmg = WheelCampaign.size(stage, level)
	return { fights = { fight }, foeHp = hp, foeDmg = dmg }
end

-- The animals the War Map's hint measures a region by (`RumbleData.odds`): the reference species, every stat trained
-- to the level the region asks for, three of them in regions 1 and 2 (no Titan yet), else four with the last the Titan.
-- Returns the team and the Titan's place, if any.
function WheelCampaign.reference(stage: number, level: number?): ({ StationRules.Owned }, number?)
	local need = level or RumbleData.NEEDS[stage]
	local team: { StationRules.Owned } = {}
	for k, species in RumbleData.REFERENCE do
		if stage <= 2 and k > 3 then
			break
		end
		local trained: any = {}
		for _, stat in StationConfig.STATS do
			trained[stat] = need
		end
		table.insert(team, {
			s = species,
			stats = StationRules.versionStats(species) :: StationConfig.Stats,
			trained = trained,
		})
	end
	return team, if stage <= 2 then nil else #team
end

-- The stars of a fight (decision 0167 G's three, with the third now the share of QTE beats landed in place of the score
-- gauge): one for the win, one more if nobody was knocked out, one more if the share of beats landed (the player's own
-- QTEs and its parries) reaches the region's `THIRD`. A lost fight has none. `stats` is `WheelDuelRules`' run stats
-- at the end of the fight.
WheelCampaign.THIRD = { 0.6, 0.65, 0.7, 0.75, 0.8, 0.85, 0.85, 0.85, 0.85, 0.85 } :: { number }
function WheelCampaign.stars(
	result: string,
	stats: { qtes: number, landed: number, fell: number },
	stage: number
): number
	if result ~= "won" then
		return 0
	end
	local share = if stats.qtes > 0 then stats.landed / stats.qtes else 0
	return 1 + (if stats.fell == 0 then 1 else 0) + (if share >= WheelCampaign.THIRD[stage] then 1 else 0)
end

return WheelCampaign
