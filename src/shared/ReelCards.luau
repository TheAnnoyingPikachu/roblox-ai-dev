--!strict
-- Permanent reel cards (decision 0199, P11a and P11c): what a person keeps from the campaign's chests and puts on their
-- animals' effect reels. A reel card is one of the rules' own upgrade-pool cards (`WheelDuelRules.CARD_POOL`), so the cards,
-- their rules and their look already exist; what is here is owning them (a count of each, the save's `reels`), what a
-- boss's chest holds (P11c: `holds`, `chest`), how an old card converts, and how owned cards are fitted to a team. Pure
-- and a leaf (it needs only the rules and the dice). `WheelRun.level` wears them on a team's fighters (P11d), and `owned`
-- is what a person wears from: their reel cards and their old cards' worth (P15b); every number and table below is a DRAFT
-- for the owner to settle (see the P11a and P11c sections of the decision), the conversion table now approved by him.

local Rng = require("./Rng")
local W = require("./WheelDuelRules")

local ReelCards = {}

-- How many of one card a person has: a count per card id, as `Profile.cards` counts the old cards.
export type Owned = { [string]: number }

ReelCards.MAX = 99 -- the most of one card kept (the old cards' MAX_CARDS)
-- The slots a team's animal gets for owned cards above its base effect reel (nine slots; `K.reel.EFFECT_MAX` is 11, which
-- leaves a stage pick room). Draft.
ReelCards.BUDGET = 1
-- Best first: the order `fit` hands cards out in. Draft; every card of the pool once (the spec checks).
ReelCards.ORDER = {
	"amp3",
	"dbl",
	"half",
	"clutch",
	"under",
	"opener",
	"ppay",
	"hunter",
	"vulture",
	"steady",
	"slow",
	"net",
	"cheer",
	"pass",
}
-- A boss's chest (P11c): each card has a tier, and a chest of region `r` holds the tiers whose FROM is at most `r`,
-- each card by its tier's WEIGHT. The numbers start from the card combat's chest (its ★, ★★ and ★★★ open at region 1, 2 and 5
-- by 6, 3 and 1), but the shares differ: its chest has three cards a tier and moves from region 3, this one has five, five
-- and four cards. Tier 3 is the four cards the fit hands out first, so a team of four is full only after many clears of the
-- later regions. How many cards a chest holds (3 the first time, 1 on a replay) is `RumbleCampaign.CHEST`'s.
-- Draft, like every number here.
ReelCards.TIER = {
	amp3 = 3,
	dbl = 3,
	half = 3,
	clutch = 3,
	under = 2,
	opener = 2,
	ppay = 2,
	hunter = 2,
	vulture = 2,
	steady = 1,
	slow = 1,
	net = 1,
	cheer = 1,
	pass = 1,
} :: { [string]: number }
ReelCards.FROM = { 1, 2, 5 } :: { number }
ReelCards.WEIGHT = { 6, 3, 1 } :: { number }

-- How likely a chest of region `stage` is to hold each card: its tier's weight, 0 for a card it does not hold.
function ReelCards.holds(stage: number): { [string]: number }
	local at = if type(stage) == "number" then stage else 0 -- (a stranger's stage holds nothing)
	local out: { [string]: number } = {}
	for _, id in ReelCards.ORDER do
		local tier = ReelCards.TIER[id]
		out[id] = if at >= ReelCards.FROM[tier] then ReelCards.WEIGHT[tier] else 0
	end
	return out
end

-- The `n` cards in a chest of region `stage`, rolled with `rng` (the server's: the same state gives the same cards, so
-- a change that runs twice pays the same). A region with no card to hold (under 1, or not a number) gives none.
function ReelCards.chest(stage: number, n: number, rng: Rng.State): ({ string }, Rng.State)
	local weights, total = ReelCards.holds(stage), 0
	for _, id in ReelCards.ORDER do
		total += weights[id]
	end
	local out: { string } = {}
	if total < 1 then
		return out, rng
	end
	for _ = 1, n do
		local r
		r, rng = Rng.int(rng, 1, total)
		for _, id in ReelCards.ORDER do
			r -= weights[id]
			if r <= 0 then
				table.insert(out, id)
				break
			end
		end
	end
	return out, rng
end

-- A card's name as the cards show it ("3x", "Steady Hand"); the id itself for one the rules do not know. (The rules' names
-- are capitals: the cards write each word with its first letter up and leave "3x" as it is.)
function ReelCards.name(id: string): string
	local card = W.CARDS[id]
	if card == nil then
		return id
	end
	return (
		string.gsub(card.name, "%f[%w]%a%w*", function(word: string): string
			return string.upper(string.sub(word, 1, 1)) .. string.lower(string.sub(word, 2))
		end)
	)
end

-- What each old card of the card combat becomes (the 12 kinds of `RumbleData.CARD_KINDS`). Draft, by what a card was
-- for: attack cards (a1-a3) to bonuses that grow with its stars, defence cards (d1-d3) to the QTE aids, utility cards
-- (u1-u3) to team and pay cards, the three move cards to the amplifier or bonus nearest them. The owner approved this
-- table (23 December). It is only ever a view (`owned`): the old cards stay in the save, as the card combat reads them
-- until it is deleted (P16).
ReelCards.CONVERT = {
	a1 = "hunter",
	a2 = "opener",
	a3 = "amp3",
	d1 = "steady",
	d2 = "slow",
	d3 = "net",
	u1 = "cheer",
	u2 = "pass",
	u3 = "ppay",
	sweep = "half",
	double = "dbl",
	drain = "vulture",
} :: { [string]: string }

-- a count as a whole number: a NaN, a negative, a string and an infinity are none (a person's cards stay under MAX where they are kept)
local function count(n: any): number
	if type(n) == "number" and n >= 1 and n < math.huge then
		return math.floor(n)
	end
	return 0
end

-- The reel cards a person's old cards (`Profile.cards`) are worth: every id of the pool present, summed and kept at MAX.
function ReelCards.fromCards(cards: { [string]: any }): Owned
	local out: Owned = {}
	for _, id in ReelCards.ORDER do
		out[id] = 0
	end
	for kind, id in ReelCards.CONVERT do
		out[id] = math.min(ReelCards.MAX, out[id] + count(cards[kind]))
	end
	return out
end

-- What a person wears from (P15b): the reel cards they hold (`Profile.reels`) and what their old cards (`Profile.cards`) are
-- worth through `CONVERT`, added per card and kept at MAX. A view over the save, never written back: the Wheel's host asks
-- for it each time it makes a level, so a card won or paid since is worn at once and nothing in the save changes.
function ReelCards.owned(reels: { [string]: any }, cards: { [string]: any }): Owned
	local out = ReelCards.fromCards(cards)
	for _, id in ReelCards.ORDER do
		out[id] = math.min(ReelCards.MAX, out[id] + count(reels[id]))
	end
	return out
end

-- `team` as the fighters the rules take, with the owned cards fitted: in team order each animal takes the best card
-- (by ORDER) still in stock, BUDGET times, onto the end of its kit's effect reel, and each card taken leaves the stock
-- (a card is on one animal). An animal that takes none, or has its own `bot` already, is passed on as it came, so a person
-- with no cards plays the sheet the campaign has always had. The team given is not changed.
function ReelCards.fit(team: { W.Fighter }, owned: Owned): { W.Fighter }
	local stock: { [string]: number } = {} -- (a copy: `owned` is the person's own and is never changed here)
	for _, id in ReelCards.ORDER do
		stock[id] = count(owned[id])
	end
	local out: { W.Fighter } = {}
	for _, f in team do
		local base = W.REELS[f.kit or W.KIT_OF[f.class]]
		local taken: { string } = {}
		if base ~= nil and f.bot == nil then
			for _ = 1, ReelCards.BUDGET do
				for _, id in ReelCards.ORDER do
					if stock[id] >= 1 then
						stock[id] -= 1
						table.insert(taken, id)
						break
					end
				end
			end
		end
		if base ~= nil and #taken > 0 then
			local c = table.clone(f)
			local bot = table.clone(base.bot)
			table.move(taken, 1, #taken, #bot + 1, bot)
			c.bot = bot
			table.insert(out, c)
		else
			table.insert(out, f)
		end
	end
	return out
end

return ReelCards
