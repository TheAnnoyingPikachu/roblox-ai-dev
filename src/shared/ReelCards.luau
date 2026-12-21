--!strict
-- Permanent reel cards (decision 0199, P11a): what a person keeps from the campaign's chests and puts on their animals'
-- effect reels. A reel card is one of the rules' own upgrade-pool cards (`WheelDuelRules.CARD_POOL`), so the cards,
-- their rules and their look already exist; what is new is owning them, how an old card converts, and how owned cards
-- are fitted to a team. Pure and a leaf (it needs only the rules): nothing here is saved, paid or sent yet. The save
-- field, the chest and the version bump are P11b and P11c, which need the owner's approval; every number and table
-- below is a DRAFT for him to settle (see the P11a section of the decision).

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
-- What each old card of the card combat becomes (the 12 kinds of `RumbleData.CARD_KINDS`). Draft, by what a card was
-- for: attack cards (a1-a3) to bonuses that grow with its stars, defence cards (d1-d3) to the QTE aids, utility cards
-- (u1-u3) to team and pay cards, the three move cards to the amplifier or bonus nearest them. Nothing converts yet: the
-- card combat is live and reads the old cards, so the move is the flip's (P15), once he approves this table.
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
