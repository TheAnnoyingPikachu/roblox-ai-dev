--!strict
-- Rumble Turns' campaign in the save (decision 0167): pure, a profile in and a profile out like StationProgress.
-- Who may start a region, what the best battle has opened, the deck from the cards owned, a won level's pay, the
-- settlement when a region's boss falls, the boss's chest, and the run kept for a player who left without backing
-- out. The battle itself is RumbleRules'; the server decides that a level was won and calls these. No Roblox APIs;
-- the server owns the Rng and the clock. Every number is a draft.

local Rng = require("./Rng")
local RumbleRules = require("./RumbleRules")
local RumbleData = require("./RumbleData")
local StationProgress = require("./StationProgress")

local RumbleCampaign = {}

type Profile = StationProgress.Profile

-- What opens when (decision 0167 E), by the best battle won: Sell, combos and items once region 1's boss has fallen.
RumbleCampaign.OPEN_AT = RumbleData.LEVELS
-- A boss's chest (decisions 0167 E and F): 3 cards the first time its region is cleared, 1 on a replay. It holds ★
-- cards from region 1, ★★ from region 2, ★★★ from region 5 and move cards from region 3; a kind it holds is drawn
-- by its weight.
RumbleCampaign.CHEST = { first = 3, replay = 1 }
RumbleCampaign.STARS_FROM, RumbleCampaign.MOVES_FROM = { 1, 2, 5 }, 3
RumbleCampaign.STARS_WEIGHT, RumbleCampaign.MOVE_WEIGHT = { 6, 3, 1 }, 2

-- (`already`: the level's share was banked earlier today, so this win banked nothing: decision 0168)
export type Pay = { coins: number, xp: number, samples: number, already: boolean?, train: number? }
export type Settled = { first: boolean, coins: number, xp: number, samples: number, cards: { string } }
-- Where a region's chest cards come from and go, when they are not the card combat's own: `roll` draws `n` cards for
-- region `stage` from the dice, `add` puts what was drawn in the save (the Wheel's reel cards: WheelPay).
export type Chest = {
	roll: (stage: number, n: number, rng: Rng.State) -> ({ string }, Rng.State),
	add: (p: Profile, cards: { string }) -> (),
}

-- Whether `p` may start stage `stage` (a region, 1 to 10): the region before it is cleared and a team stands.
-- The code says why not: "stage", "closed" or "no_team". (Who may play the campaign at all is the server's:
-- StationConfig.RUMBLE_OPEN.)
function RumbleCampaign.canStart(p: Profile, stage: number): (boolean, string?)
	if type(stage) ~= "number" or stage ~= math.floor(stage) or stage < 1 or stage > #RumbleData.STAGES then
		return false, "stage"
	elseif p.best < RumbleData.number(stage, 1) - 1 then
		return false, "closed"
	elseif #StationProgress.fighters(p) == 0 then
		return false, "no_team"
	end
	return true, nil
end

-- What a best battle of `best` has opened. Cards are open from the first battle.
function RumbleCampaign.unlocks(best: number): { sell: boolean, combos: boolean, items: boolean }
	local open = best >= RumbleCampaign.OPEN_AT
	return { sell = open, combos = open, items = open }
end

-- The deck `p` fields, as kinds: its best DECK_SUIT power cards of each suit, most stars first, and of each move
-- card at most an equal share of DECK_SUIT. Not every card owned: each replay's chest adds a card, and a deck that
-- only grows deals its strong cards less and less often (QA sweep, ECO-10). Until a collection screen lets the
-- player choose.
RumbleCampaign.DECK_SUIT = 12
function RumbleCampaign.deck(p: Profile): { string }
	local take: { [string]: number } = {}
	for _, suit in RumbleData.SUITS do
		local room = RumbleCampaign.DECK_SUIT
		for stars = #RumbleData.CHAIN, 1, -1 do
			local kind = string.sub(suit, 1, 1) .. stars
			take[kind] = math.min(room, p.cards[kind] or 0)
			room -= take[kind]
		end
	end
	for _, move in RumbleData.MOVE_DECK do
		take[move] = math.min(RumbleCampaign.DECK_SUIT // #RumbleData.MOVE_DECK, p.cards[move] or 0)
	end
	local out = {}
	for _, kind in RumbleData.CARD_KINDS do
		for _ = 1, take[kind] or 0 do
			table.insert(out, kind)
		end
	end
	return out
end

-- A campaign player's words (QA sweep, PLAY-22, PLAY-24, HUD-26). `best` moves only when a region's boss falls, so
-- what opens at best `wave` opens with the boss of region `gate(wave)`. `here` is the region the next battle is in and
-- the level it starts from: a kept run's, else 1.
function RumbleCampaign.gate(wave: number): number
	return math.ceil(wave / RumbleData.LEVELS)
end

-- The highest region `p` may start.
local function highest(p: Profile): number
	return math.min(p.best // RumbleData.LEVELS + 1, #RumbleData.STAGES)
end

function RumbleCampaign.here(p: Profile, size: number, now: number): (number, number)
	local stage = highest(p)
	local run = RumbleCampaign.kept(p, stage, size, now)
	return stage, if run then run.level else 1
end

-- The run `p` left at `stage` with a team of `size` (the Titan counted), if it is still kept at `now`; else nil.
function RumbleCampaign.kept(p: Profile, stage: number, size: number, now: number): RumbleData.Snapshot?
	local run = p.run
	if run and run.stage == stage and #run.hp == size and now - run.at <= StationProgress.RUN_SECONDS then
		return run
	end
	return nil
end

-- The weekly tower's battle (decision 0179): every region in one run, from the one under the highest `p` may start (so
-- nobody replays the easy floors), their own deck, no kept run. Open once region 1's boss has fallen.
function RumbleCampaign.towerOpen(p: Profile): boolean
	return p.best >= RumbleCampaign.OPEN_AT
end

function RumbleCampaign.tower(p: Profile): RumbleRules.Options
	return {
		stage = math.max(1, highest(p) - 1),
		campaign = true,
		deck = RumbleCampaign.deck(p),
		tower = true,
	}
end

-- The next reward ahead of `p` with a team of `size` (decision 0175): the boss's chest of the region they are in.
-- The wins still to go, from the level their next battle starts at, and the cards the chest will hold.
function RumbleCampaign.ahead(p: Profile, size: number, now: number): (number, number)
	local stage, level = RumbleCampaign.here(p, size, now)
	return RumbleData.LEVELS - level + 1, RumbleCampaign.boss(p, stage)
end

-- How many cards the chest of `stage`'s boss holds for `p`.
function RumbleCampaign.boss(p: Profile, stage: number): number
	local first = p.best < RumbleData.number(stage, RumbleData.LEVELS)
	return if first then RumbleCampaign.CHEST.first else RumbleCampaign.CHEST.replay
end

-- What RumbleRules.new takes for `p` at `stage` with a team of `size` at `now`: foes by the battle's number, the
-- player's deck, what is still locked, and the kept run to resume when there is one.
function RumbleCampaign.options(p: Profile, stage: number, size: number, now: number): RumbleRules.Options
	return {
		stage = stage,
		campaign = true,
		deck = RumbleCampaign.deck(p),
		locked = not RumbleCampaign.unlocks(p.best).sell,
		resume = RumbleCampaign.kept(p, stage, size, now),
	}
end

-- The daily bounty (decision 0174): each UTC day, one level (4 to 8, never the boss's) of the highest region `p` may
-- start, under one of the three twists, the player's own deck, no kept run. What RumbleRules.new takes for day `day`.
RumbleCampaign.TWISTS = { "iron", "fury", "drought" }
function RumbleCampaign.bounty(p: Profile, day: number): RumbleRules.Options
	return {
		stage = highest(p),
		campaign = true,
		deck = RumbleCampaign.deck(p),
		locked = not RumbleCampaign.unlocks(p.best).sell,
		bounty = { day = day, level = 4 + day % 5, twist = RumbleCampaign.TWISTS[day % #RumbleCampaign.TWISTS + 1] },
	}
end

-- Whether day `day`'s bounty is claimed. (`>=`: a server a moment behind at midnight cannot pay a day twice.)
function RumbleCampaign.claimed(p: Profile, day: number): boolean
	return p.bounty >= day
end

-- Keep the run for an hour from `now`: `snap` is RumbleRules.snapshot's, the level being played as it began.
function RumbleCampaign.keep(p: Profile, snap: RumbleData.Snapshot, now: number): Profile
	local run = table.clone(snap) :: any
	run.at = now
	p.run = run
	return p
end

-- The run is over (backed out of, or its boss fell): nothing to resume.
function RumbleCampaign.drop(p: Profile): Profile
	p.run = nil
	return p
end

-- The run is lost on the level that began as `snap` (RumbleRules.snapshot's). Lost to the boss for the first time,
-- it is kept as the boss's level began but with the team rested (full health: a badly pressing player reaches the
-- boss hurt, and the same hurt team lost again 48 times in 49), marked `retry`, for an hour from `now`: one more go
-- at the boss, not all ten levels again (QA sweep, PLAY-32, ECO-9). Any other loss drops it. Whether it was kept.
function RumbleCampaign.lost(p: Profile, snap: RumbleData.Snapshot, now: number): (Profile, boolean)
	if snap.level < RumbleData.LEVELS or snap.retry then
		return RumbleCampaign.drop(p), false
	end
	local run = table.clone(snap)
	run.hp, run.retry = table.create(#snap.hp, 1), true
	return RumbleCampaign.keep(p, run, now), true
end

-- What to keep of battle `b` now: the level being played as it began, or nil when no run is left (lost, or its boss
-- fell). A card pick still open is made first (the first card offered), so a player who leaves the game on the pick
-- comes back to the next level: the level just banked is never played and banked again.
function RumbleCampaign.left(b: RumbleRules.Battle): RumbleData.Snapshot?
	if b.phase == "pick" then
		RumbleRules.pick(b, if b.offer[1] then { b.offer[1].id } else {})
	end
	return if b.phase == "plan" or b.phase == "dodge" then RumbleRules.snapshot(b) else nil
end

-- Today's pay of wave `n` for `p` (StationProgress.payout: the Trophy Lodge and the Gilded coat count), its first
-- clear's or a replay's.
local function pay(p: Profile, n: number, first: boolean, friend: boolean?): (number, number, number)
	local as = table.clone(p)
	as.best = if first then n - 1 else n
	return StationProgress.payout(as, n, friend)
end

local function give(p: Profile, coins: number, xp: number, samples: number)
	p.coins = math.min(p.coins + coins, StationProgress.MAX_COINS)
	p.xp = math.min(p.xp + xp, StationProgress.MAX_XP)
	p.samples = math.min(p.samples + samples, StationProgress.MAX_SAMPLES)
end

-- What battle `n` pays `p` in Rumble Turns (decision 0167 G), for the War Map to show: its replay share when the
-- level is won (`bank`'s), and what is added for it when the region's boss falls for the first time (`settle`'s:
-- nothing for a battle cleared before).
function RumbleCampaign.pays(p: Profile, n: number, friend: boolean?): (Pay, Pay)
	local coins, xp, samples = pay(p, n, false, friend)
	local rest = { coins = 0, xp = 0, samples = 0 }
	if n > p.best then
		local c, x, s = pay(p, n, true, friend)
		rest = { coins = c - coins, xp = x - xp, samples = s - samples }
	end
	return { coins = coins, xp = xp, samples = samples }, rest
end

-- Whether battle `n`'s replay share was already banked on UTC day `day` (days since 1970, StationRewards.day).
function RumbleCampaign.banked(p: Profile, n: number, day: number): boolean
	return p.banked.day == day and table.find(p.banked.list, n) ~= nil
end

-- Level `level` of `stage` is won (decision 0167 G): the replay share of its battle's pay, banked at once. It is
-- what a player who backs out keeps. Every level won banks it, the tenth too, but each level only once on UTC day
-- `day`, the server's (decision 0168: backing out after level 1 and starting again was the best income in the
-- game); a second win that day banks nothing and says so (`already`). The battle is fought already, so the team the
-- save holds now does not matter (QA sweep, ECO-15). Every win, banked or not, adds one to the save's `won`.
-- A banked win also moves every training animal TRAIN_CUT seconds further on (`train` says it did).
RumbleCampaign.TRAIN_CUT = 180
local function hurry(p: Profile): number?
	local train: number? = nil
	for i, a in p.animals do
		if a.at and a.since then
			local copy = table.clone(a)
			copy.since = math.max(0, a.since - RumbleCampaign.TRAIN_CUT)
			p.animals[i], train = copy, RumbleCampaign.TRAIN_CUT
		end
	end
	return train
end

function RumbleCampaign.bank(
	p: Profile,
	stage: number,
	level: number,
	day: number,
	friend: boolean?
): (Profile, boolean, string?, Pay?)
	local ok, why = RumbleCampaign.canStart(p, stage)
	if not ok and why ~= "no_team" then
		return p, false, why, nil
	elseif type(level) ~= "number" or level ~= math.floor(level) or level < 1 or level > RumbleData.LEVELS then
		return p, false, "level", nil
	end
	local n = RumbleData.number(stage, level)
	p.won = math.min(p.won + 1, 1e9) -- (a win counts for the goals whether or not it banks: StationGoals' "wave3")
	if RumbleCampaign.banked(p, n, day) then
		return p, true, nil, { coins = 0, xp = 0, samples = 0, already = true }
	end
	p.banked = { day = day, list = if p.banked.day == day then table.clone(p.banked.list) else {} }
	table.insert(p.banked.list, n)
	local coins, xp, samples = pay(p, n, false, friend)
	give(p, coins, xp, samples)
	return p, true, nil, { coins = coins, xp = xp, samples = samples, train = hurry(p) }
end

-- How likely a chest of `stage`'s boss is to hold each kind of card: its weight, 0 for a kind it does not hold.
function RumbleCampaign.holds(stage: number): { [string]: number }
	local out = {}
	for _, kind in RumbleData.CARD_KINDS do
		local stars = tonumber(string.match(kind, "%d$")) -- a move card has none
		local from = if stars then RumbleCampaign.STARS_FROM[stars] else RumbleCampaign.MOVES_FROM
		local weight = if stars then RumbleCampaign.STARS_WEIGHT[stars] else RumbleCampaign.MOVE_WEIGHT
		out[kind] = if stage >= from then weight else 0
	end
	return out
end

-- The `n` cards in a chest of `stage`'s boss, rolled with `rng` (the server's). `power`: no move card among them.
function RumbleCampaign.chest(stage: number, n: number, rng: Rng.State, power: boolean?): ({ string }, Rng.State)
	local weights, total = RumbleCampaign.holds(stage), 0
	for _, move in if power then RumbleData.MOVE_DECK else {} do
		weights[move] = 0
	end
	for _, kind in RumbleData.CARD_KINDS do
		total += weights[kind]
	end
	local out = {}
	for _ = 1, n do
		local r
		r, rng = Rng.int(rng, 1, total)
		for _, kind in RumbleData.CARD_KINDS do
			r -= weights[kind]
			if r <= 0 then
				table.insert(out, kind)
				break
			end
		end
	end
	return out, rng
end

-- What the bounty on battle `n` pays `p` beside its card: BOUNTY_COINS times the level's first-clear coins, and its
-- first-clear XP.
RumbleCampaign.BOUNTY_COINS = 3
function RumbleCampaign.prize(p: Profile, n: number, friend: boolean?): (number, number)
	local coins, xp = pay(p, n, true)
	return StationProgress.friendly(coins * RumbleCampaign.BOUNTY_COINS, friend), StationProgress.friendly(xp, friend)
end

-- The tower's week, Monday to Sunday in UTC (`day` is StationRewards.day's: day 0 was a Thursday).
function RumbleCampaign.week(day: number): number
	return (day + 3) // 7
end

-- Floor `floor` of the tower (a battle's number) is cleared in week `week` (decision 0179): the week's best, and for
-- each new reward floor (every TOWER_STEP) TOWER_COINS times that battle's first-clear coins, so once a week each.
-- Returns the coins paid.
RumbleCampaign.TOWER_STEP, RumbleCampaign.TOWER_COINS = 5, 2
function RumbleCampaign.climbed(p: Profile, floor: number, week: number, friend: boolean?): number
	local t = p.tower
	local best = if t and t.week == week then t.best else 0
	local step, coins = RumbleCampaign.TOWER_STEP, 0
	for n = (best // step + 1) * step, floor, step do
		local at = pay(p, n, true, friend)
		coins += at * RumbleCampaign.TOWER_COINS
	end
	p.tower = { week = week, best = math.max(best, floor) }
	give(p, coins, 0, 0)
	return coins
end

export type Prize = { coins: number, xp: number, samples: number, train: number?, card: string }

-- The bounty's level of region `stage` is won: its prize, once a day, the card a power card from the region's chest
-- table rolled with `rng` (the server's, as in `settle`). Campaign progress, stars, the kept run, the daily banks and
-- the count of levels won are left alone.
function RumbleCampaign.claim(
	p: Profile,
	stage: number,
	bounty: RumbleData.Bounty,
	rng: Rng.State,
	friend: boolean?
): (Profile, boolean, string?, Prize?, Rng.State)
	local ok, why = RumbleCampaign.canStart(p, stage)
	if not ok and why ~= "no_team" then
		return p, false, why, nil, rng
	elseif RumbleCampaign.claimed(p, bounty.day) then
		return p, false, "claimed", nil, rng
	end
	p.bounty = bounty.day
	local coins, xp = RumbleCampaign.prize(p, RumbleData.number(stage, bounty.level), friend)
	give(p, coins, xp, 0)
	local cards
	cards, rng = RumbleCampaign.chest(stage, 1, rng, true)
	StationProgress.addCards(p, { [cards[1]] = 1 })
	return p, true, nil, { coins = coins, xp = xp, samples = 0, train = hurry(p), card = cards[1] }, rng
end

-- The boss of `stage` has fallen (decision 0167 G: nothing counts until now). `stars` are the run's, one for each of
-- the ten levels (RumbleRules' `b.stars`): they go into the save's stars at each battle's number, never lowered.
-- The first time (the best battle was under the region's last): the rest of the first-clear pay of every level not
-- cleared before (its replay share was banked as it was won), the best battle moves to the region's last, and the
-- chest holds CHEST.first cards. A replay: CHEST.replay card. The chest is rolled with `rng` (the server's; the same
-- state gives the same cards, so the change may run twice). The kept run is dropped. As in `bank`, the team the
-- save holds now does not matter. `chest`, when given, rolls and keeps the cards instead (the card combat's own cards
-- are not touched); the count of cards is the same.
function RumbleCampaign.settle(
	p: Profile,
	stage: number,
	stars: { number },
	rng: Rng.State,
	friend: boolean?,
	chest: Chest?
): (Profile, boolean, string?, Settled?, Rng.State)
	local ok, why = RumbleCampaign.canStart(p, stage)
	if not ok and why ~= "no_team" then
		return p, false, why, nil, rng
	elseif type(stars) ~= "table" or #stars ~= RumbleData.LEVELS then
		return p, false, "stars", nil, rng
	end
	local last = RumbleData.number(stage, RumbleData.LEVELS)
	local out: Settled = { first = p.best < last, coins = 0, xp = 0, samples = 0, cards = {} }
	for level = 1, RumbleData.LEVELS do
		local n = RumbleData.number(stage, level)
		local _, rest = RumbleCampaign.pays(p, n, friend)
		out.coins += rest.coins
		out.xp += rest.xp
		out.samples += rest.samples
		StationProgress.setStars(p, n, if type(stars[level]) == "number" then stars[level] else 0)
	end
	give(p, out.coins, out.xp, out.samples)
	p.best = math.max(p.best, last)
	local n = if out.first then RumbleCampaign.CHEST.first else RumbleCampaign.CHEST.replay
	if chest then
		out.cards, rng = chest.roll(stage, n, rng)
		chest.add(p, out.cards)
	else
		out.cards, rng = RumbleCampaign.chest(stage, n, rng)
		local won = {}
		for _, kind in out.cards do
			won[kind] = (won[kind] or 0) + 1
		end
		StationProgress.addCards(p, won)
	end
	p.run = nil
	return p, true, nil, out, rng
end

return RumbleCampaign
