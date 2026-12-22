--!strict
-- What the end of a Wheel Duel campaign fight pays and saves (decision 0199, P10b), as a change to the save and nothing
-- else: it is the card campaign's own `RumbleCampaign.bank` (a won level's replay share, once a day for each level)
-- and `settle` (the rest of the first-clear pay, the stars, the best battle and the chest, when the boss falls), fed
-- with what `WheelRun.finish` says the fight came to. The host (StationsServer) calls `step` inside `saves.apply`,
-- from the server's own judge (rule 4): no client number reaches it. Nothing is written to the save's kept run
-- (`Profile.run` is the card campaign's slot): the Wheel run is kept in server memory (P11b saved `reels` only; saving the run is a later, separately approved bump).
-- `settle` clears `Profile.run` as it does after a card region, so a region cleared here ends a kept card run. The boss's
-- chest is the one difference from the card campaign: it holds reel cards (`ReelCards.chest`, into `Profile.reels`) and the
-- card combat's `Profile.cards` are not touched (P11c). Pure.

local ReelCards = require("./ReelCards")
local Rng = require("./Rng")
local RumbleCampaign = require("./RumbleCampaign")
local StationProgress = require("./StationProgress")
local WheelRun = require("./WheelRun")

type Profile = StationProgress.Profile

-- What the HUD is told of the pay: the level's banked share (nil when the save could not bank it: a closed region), the
-- region's settling after the boss, and whether a friend bonus was on.
export type Note = { banked: RumbleCampaign.Pay?, settled: RumbleCampaign.Settled?, friend: boolean }

local WheelPay = {}

-- The boss's chest of the Wheel: reel cards into `Profile.reels` (decision 0199, P11c), not the card combat's cards.
local CHEST: RumbleCampaign.Chest = {
	roll = ReelCards.chest,
	add = function(p, cards)
		StationProgress.addReels(p, cards)
	end,
}

-- `out` (`WheelRun.finish`'s outcome of the fight at `level` of region `stage`) as it moves `p`, on UTC `day`, with the
-- chest drawn from the dice `state`: `(p, note, state)`. A lost fight and the boss's first loss pay nothing and leave `p`
-- as it was (the note is nil). A won level banks; the boss falling banks and then settles with the ten levels' stars.
-- It runs twice at write time (saves.apply), so the same `state` must go in both times.
function WheelPay.step(
	p: Profile,
	stage: number,
	level: number,
	out: WheelRun.Outcome,
	day: number,
	friend: boolean,
	state: Rng.State
): (Profile, Note?, Rng.State)
	if out.kind ~= "next" and out.kind ~= "cleared" then
		return p, nil, state
	end
	local q, _, _, banked = RumbleCampaign.bank(p, stage, level, day, friend)
	local note: Note = { banked = banked, friend = friend }
	if out.kind == "cleared" then
		local r, _, _, settled, after = RumbleCampaign.settle(q, stage, out.list, state, friend, CHEST)
		note.settled = settled
		return r, note, after
	end
	return q, note, state
end

return WheelPay
