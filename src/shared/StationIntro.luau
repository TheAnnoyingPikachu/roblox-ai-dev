--!strict
-- The intro (decisions 0116, 0158, 0170 and 0185): a new player is shown round their ranch, borrows the Professor's
-- team for one short turn-based battle that cannot be lost, then is walked through the ranch: buy three starter eggs, hatch them, train one, see
-- the menus, upgrade the Hatchery, open the War Map. Pure rules, no Roblox APIs: who is lent, the battle, the
-- steps, what each one needs and what it pays. The save records `intro` (the battle is won) and `tour` (the step
-- after it, 0 when there is none left).

local LevelRules = require("./LevelRules")
local Rng = require("./Rng")
local RumbleRules = require("./RumbleRules")
local StationConfig = require("./StationConfig")
local StationProgress = require("./StationProgress")
local StationRules = require("./StationRules")

local StationIntro = {}

type Profile = StationProgress.Profile

-- One of each class, and the Titan. Each has all three of its card attacks baked (PowerFlipbooks), so the first
-- card a player ever plays is a real one (QA sweep, REL-4: the Sphinx Jackal and the Gemshell Tortoise that stood
-- here are retired, StationConfig.RETIRED, and have none).
StationIntro.TEAM = {
	{ s = "jackal", v = "pharaoh_jackal" },
	{ s = "tortoise", v = "island_tortoise" },
	{ s = "flamingo", v = "phoenix_flamingo" },
	{ s = "elephant", v = "war_elephant" },
}
-- The one battle: moves and each class's press, the dodge when the Legion hits back, then a power card and its
-- chain. `lessons` are taught in order (the HUD walks through them; each waits until it is done). It cannot be lost
-- (`immortal`), and a Miss press still lands at `floor` of its damage, so it ends whatever is pressed.
StationIntro.LESSONS =
	{ "moves", "tap", "stop", "combo", "mash", "dodge", "hand", "card", "chain", "guard", "item", "heavy", "rumble" }
StationIntro.ITEMS = { "pods" } -- the item lesson's
StationIntro.SCRIPT = {
	foes = { "shadow_knight", "shadow_knight" },
	hand = { "a1", "d1", "u1" },
	immortal = true,
	health = 4,
	floor = 0.6,
	ready = 3, -- RUMBLE! is full on the third turn, and no knight falls before it
	hp = 3.3, -- a knight's health is over what four free moves on turn 1 deal: the card on turn 2 has a foe
} :: RumbleRules.Script

-- What RumbleRules.new takes for the battle (the server's Rumble.start makes it from these with its own seed).
function StationIntro.options(): RumbleRules.Options
	return { scripted = StationIntro.SCRIPT }
end

-- The battle for the Professor's team (the Titan last), from `seed` (it only draws who each foe attacks and the
-- presses' keys).
function StationIntro.rumble(seed: number): RumbleRules.Battle
	local team = StationIntro.team()
	return RumbleRules.new(team, #team, StationIntro.ITEMS, seed, StationIntro.options())
end

-- Where the camera stands and looks while the Professor talks about the castle: the first arena (World.FIELD,
-- 970 studs north of the hub) and Battlefield's castle on its rock shelf, 205 studs further.
StationIntro.CASTLE_FROM = { 60, 62, -1000 }
StationIntro.CASTLE_AT = { 0, 62, -1250 }

-- The starter eggs (decisions 0154 and 0170): Meadow Eggs the new player buys, hatching in a few seconds, whose
-- animals are rolled from StationConfig.STARTER_EGG (every animal): an Attack, then a Defence, then a Utility one,
-- and that last is AT_LEAST or rarer when neither of the others is.
StationIntro.EGG = "meadow"
StationIntro.EGGS = 3
StationIntro.AT_LEAST = "rare"
StationIntro.ROLES = { "attack", "defense", "utility" }
StationIntro.COINS = 300 -- for winning the battle: the three eggs (decision 0170)
StationIntro.UPGRADE_GIFT = 400 -- the Professor's, for the Hatchery's first level
StationIntro.END_COINS = 300 -- at the end: a new player finishes with what the old intro gave
StationIntro.TRAIN_SECONDS = 20 -- the tutorial's first training level lands in this

-- The steps after the battle, in order; the save's `tour` is the one the player is at.
StationIntro.STEPS = { "welcome", "buy", "hatch", "team", "train", "menus", "collect", "upgrade", "map" }
-- How long a player must have been at a step before the server lets them past it undone (nobody is trapped).
StationIntro.PASS_AFTER = 60

-- The loan team as fighters, each at level 1.
function StationIntro.team(): { StationRules.Owned }
	local team = {}
	for _, a in StationIntro.TEAM do
		local trained = {} :: any
		for _, stat in StationConfig.STATS do
			trained[stat] = 1
		end
		table.insert(team, {
			s = a.s,
			v = a.v,
			stats = StationRules.versionStats(a.s, a.v) :: StationConfig.Stats,
			trained = trained,
		})
	end
	return team
end

-- The Professor's loan (decision 0119; SHANNON, 2026-11-24: "Wave 10 boss, then daily", and 2026-11-25: the player
-- picks, it replaces one animal, at max level, for one wave). The first is for the first boss (LOAN_WAVE); after
-- it has been used, one a day (UTC). The legend fights in place of one of the player's own animals (a Titan for
-- the War Elephant, never a Titan for the others) for that wave only: it is never owned, only met.
StationIntro.LOAN_WAVE = LevelRules.BOSS_EVERY

function StationIntro.today(now: number): number
	return math.floor(now / 86400)
end

-- Which loan `p` may take for `wave` now: "boss", "daily" or nil.
function StationIntro.loanFor(p: Profile, wave: number, now: number): string?
	if not p.loan.boss then
		return if wave == StationIntro.LOAN_WAVE then "boss" else nil
	end
	return if p.loan.day ~= StationIntro.today(now) then "daily" else nil
end

-- Legend `k` of TEAM as the loan lends it: every stat at MAX_LEVEL.
function StationIntro.lent(k: number): StationRules.Owned?
	local a = StationIntro.TEAM[k]
	if a == nil then
		return nil
	end
	local trained = {} :: any
	for _, stat in StationConfig.STATS do
		trained[stat] = StationConfig.STAR_FROM -- level 70, no stars: the intro was tuned for it
	end
	return { s = a.s, v = a.v, stats = StationRules.versionStats(a.s, a.v) :: StationConfig.Stats, trained = trained }
end

-- Whether legend `k` may stand in for the player's fighter `replaces` (an animal id) at `wave`: (ok, code).
function StationIntro.canLend(p: Profile, k: number, replaces: number, wave: number, now: number): (boolean, string?)
	local legend = StationIntro.lent(k)
	if legend == nil then
		return false, "loan"
	elseif StationIntro.loanFor(p, wave, now) == nil then
		return false, "loan_used"
	end
	for _, a in StationProgress.fighters(p) do
		if a.id == replaces then
			local titan = StationRules.role(legend) == StationConfig.TITAN
			if titan ~= (StationRules.role(a) == StationConfig.TITAN) then
				return false, "loan_titan"
			end
			return true, nil
		end
	end
	return false, "loan_slot"
end

-- The loan is used (when its wave starts): the boss's is done, the day is today's, the legend is met.
function StationIntro.useLoan(
	p: Profile,
	k: number,
	replaces: number,
	wave: number,
	now: number
): (Profile, boolean, string?)
	local ok, code = StationIntro.canLend(p, k, replaces, wave, now)
	if not ok then
		return p, false, code
	end
	p.loan = { boss = true, day = StationIntro.today(now) }
	local a = StationIntro.TEAM[k]
	return StationProgress.meet(p, a.s, a.v), true, nil
end

local function rank(a: StationRules.Owned): number
	return table.find(StationConfig.RARITIES, StationRules.rarity(a)) or 0
end

-- The animals a new player holds: hatched, and still in their eggs.
local function held(p: Profile): { StationRules.Owned }
	local out: { StationRules.Owned } = {}
	for _, a in p.animals do
		table.insert(out, a :: any)
	end
	for _, e in p.eggs do
		table.insert(out, (e :: any).animal)
	end
	return out
end

-- What the next starter egg holds, for a player who has `have`: the first class of ROLES they lack, and for the
-- last of them AT_LEAST or rarer when they have none so rare. Rolled with `rng` (the server's).
function StationIntro.starterFor(rng: Rng.State, have: { StationRules.Owned }): (StationRules.Owned, Rng.State)
	local has: { [string]: boolean } = {}
	local best = 0
	for _, a in have do
		has[StationRules.role(a)] = true
		best = math.max(best, rank(a))
	end
	local want = StationIntro.ROLES[#StationIntro.ROLES]
	local missing = 0
	for i = #StationIntro.ROLES, 1, -1 do
		if not has[StationIntro.ROLES[i]] then
			want, missing = StationIntro.ROLES[i], missing + 1
		end
	end
	local least = table.find(StationConfig.RARITIES, StationIntro.AT_LEAST) :: number
	local need = if missing <= 1 and best < least then least else 0
	local out: StationRules.Owned
	for _ = 1, 4000 do -- (a cap only so a changed table can never hang the server; the spec checks it)
		local a
		a, rng = StationRules.hatchFrom(StationConfig.STARTER_EGG, rng)
		out = a :: StationRules.Owned
		if StationRules.role(out) == want and rank(out) >= need then
			break
		end
	end
	return out, rng
end

-- All three, as the three buys roll them.
function StationIntro.starters(rng: Rng.State): ({ StationRules.Owned }, Rng.State)
	local out: { StationRules.Owned } = {}
	for k = 1, StationIntro.EGGS do
		out[k], rng = StationIntro.starterFor(rng, out)
	end
	return out, rng
end

-- What stands at each stop of the ranch tour right now (decision 0185), in the order of HudIntro's first bubbles: the
-- ranch, the Hatchery, the meadow and Barn, the training grounds.
function StationIntro.ranchNow(p: Profile): { string }
	local built, nested, busy = 0, 0, 0
	for _, level in p.upgrades do
		built += level :: number
	end
	for _, e in p.eggs do
		nested += if (e :: any).since then 1 else 0
	end
	for _, a in p.animals do
		busy += if a.at then 1 else 0
	end
	local barn = math.min(StationProgress.value(p, "barn"), StationProgress.MAX_ANIMALS)
	return {
		if built == 0 then "Brand new: nothing upgraded yet" else `Upgrade levels bought: {built}`,
		`{StationProgress.value(p, "hatchery")} nests, {if nested == 0 then "all empty" else `{nested} with an egg`}`,
		`Animals: {#p.animals} of {barn}`,
		if busy == 0 then "All quiet: nobody is training" else `Training now: {busy}`,
	}
end

-- The battle is won: the intro is marked done, the tour starts, the coins for the eggs and the nine starter cards
-- (decision 0167 F) are given. Once.
function StationIntro.finish(p: Profile): (Profile, boolean, string?)
	if p.intro then
		return p, false, "intro_done"
	end
	p.intro, p.tour = true, 1
	p.coins += StationIntro.COINS
	StationProgress.addCards(p, StationProgress.STARTER_CARDS)
	return p, true, nil
end

-- The Wheel's lesson (decision 0199, P13): the scripted fight that cannot be lost (`WheelLesson`). Once the Wheel is open a new
-- player's intro battle is it; a player who finished the intro and its tour on the card combat is owed it once, which the
-- save's `lesson` records. (The card intro's `finish` does not set it: a save that played the card intro is owed.)
function StationIntro.lessonOwed(p: Profile): boolean
	return p.intro and StationIntro.step(p) == nil and not p.lesson
end

-- The lesson is won: a new player's intro is done as `finish` does it (the coins, the cards, the tour begins), the borrowed
-- legends are met (decision 0118) and the flag is set; a player who has the intro gets the flag and nothing else (it pays
-- nothing). Once: a save with the flag is refused
-- "lesson_done" and nothing changes, so a replay pays nothing. The boolean says the intro was done by it.
function StationIntro.finishLesson(p: Profile): (Profile, boolean, string?)
	if p.lesson then
		return p, false, "lesson_done"
	end
	local first = not p.intro
	if first then
		StationIntro.finish(p)
		for _, a in StationIntro.TEAM do
			StationProgress.meet(p, a.s, a.v)
		end
	end
	p.lesson = true
	return p, first, nil
end

-- Where `p` is: "battle", one of STEPS, or nil when the intro is finished.
function StationIntro.step(p: Profile): string?
	if not p.intro then
		return "battle"
	end
	return StationIntro.STEPS[p.tour]
end

-- A battle that cannot start must not hold a new player: once it has been refused (`code`) for GIVE_UP seconds,
-- counted from `since`, the next refusal passes it over (it counts as won). Not for a player in a wave run, whose
-- refusal is their own doing.
StationIntro.GIVE_UP = 30
function StationIntro.passOver(code: string?, since: number?, now: number): boolean
	return since ~= nil and now - since >= StationIntro.GIVE_UP and code ~= "in_run"
end

-- The starter egg the walk leads to, its place in `p.eggs`; nil when none can be opened (all hatched, none in a
-- nest, or the barn is full).
function StationIntro.starterEgg(p: Profile): number?
	if #p.animals >= math.min(StationProgress.value(p, "barn"), StationProgress.MAX_ANIMALS) then
		return nil
	end
	for k, e in p.eggs do
		if e.quick and e.since then
			return k
		end
	end
	return nil
end

local function training(p: Profile): boolean
	for _, a in p.animals do
		if a.at then
			return true
		end
	end
	return false
end

-- Whether the save shows a doing step done. The other steps only show something: the client says "next".
local DONE: { [string]: (p: Profile) -> boolean } = {
	buy = function(p)
		return #held(p) >= StationIntro.EGGS
	end,
	hatch = function(p)
		return StationIntro.starterEgg(p) == nil
	end,
	train = training,
	collect = function(p)
		return not training(p)
	end,
	upgrade = function(p)
		return (p.upgrades.hatchery or 0) >= 1
	end,
}

-- On to the next step, with what entering it (or finishing) pays. Each step is entered once, so each gift is once.
local function enter(p: Profile)
	p.tour += 1
	if StationIntro.STEPS[p.tour] == nil then
		p.tour = 0
		p.coins += StationIntro.END_COINS
	elseif StationIntro.STEPS[p.tour] == "upgrade" then
		p.coins += StationIntro.UPGRADE_GIFT
	end
end

-- Moves `p` past every doing step it has done. Called after each accepted change.
function StationIntro.settle(p: Profile): Profile
	while p.intro do
		local done = DONE[StationIntro.STEPS[p.tour] or ""]
		if done == nil or not done(p) then
			break
		end
		enter(p)
	end
	return p
end

-- The client is past the step it shows. A doing step must be done, unless `pass` (PASS_AFTER at it).
function StationIntro.advance(p: Profile, pass: boolean?): (Profile, boolean, string?)
	local at = StationIntro.step(p)
	if at == nil or at == "battle" then
		return p, false, "tour"
	end
	local done = DONE[at]
	if done and not done(p) and not pass then
		return p, false, "not_yet"
	end
	enter(p)
	return StationIntro.settle(p), true, nil
end

-- The tutorial's egg: a Meadow Egg straight into a nest, hatching in seconds, holding `animal` (starterFor). The
-- Professor covers what a player cannot pay, so nobody is stuck short of coins.
function StationIntro.buy(
	p: Profile,
	eggId: string,
	animal: StationRules.Owned,
	now: number
): (Profile, boolean, string?)
	if StationIntro.step(p) ~= "buy" then
		return p, false, "tour"
	elseif eggId ~= StationIntro.EGG or #held(p) >= StationIntro.EGGS then
		return p, false, "tutorial"
	elseif StationProgress.hatching(p) >= StationProgress.value(p, "hatchery") then
		return p, false, "nests_full"
	end
	local egg = StationConfig.egg(eggId) :: StationConfig.Egg
	p.coins -= math.min(p.coins, egg.price)
	p.xp = math.min(p.xp + egg.xp, StationProgress.MAX_XP)
	p.eggs = table.clone(p.eggs)
	table.insert(p.eggs, { egg = eggId, since = now, animal = animal, quick = true })
	return p, true, nil
end

-- The animals in `p`'s nests and barn, for the next starter roll.
StationIntro.held = held

-- The tutorial's training: the level under way lands TRAIN_SECONDS from `now`. For animal `id`, just sent to train.
function StationIntro.hurry(p: Profile, id: number, now: number): Profile
	local i, a = StationProgress.find(p, id)
	if i == nil or a == nil or a.at == nil then
		return p
	end
	local stat = (StationConfig.station(a.at) :: StationConfig.Station).stat
	local lv = if a.trained then (a.trained :: any)[stat] :: number else 0
	local need = (math.floor(lv) + 1 - lv) * StationRules.levelSeconds(math.floor(lv) + 1)
	local copy = table.clone(a)
	copy.since = now - math.max(0, math.floor(need) - StationIntro.TRAIN_SECONDS)
	p.animals[i] = copy
	return p
end

return StationIntro
