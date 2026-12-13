--!strict
-- The arenas (decisions 0147, 0168): a battlefield for each of a server's players, so nobody waits for one. Pure:
-- which arena a party gets, and when an idle battle gives its own back. Times are the server's clock (os.clock());
-- StationsServer works out when each arena is free.

local LobbyRules = require("./LobbyRules")

local ArenaRules = {}

-- SHANNON, 2026-12-09: nine arenas, one for each player (it was four: the fifth player's region and a new player's
-- intro were refused "busy"). A player holds one at most (their battle, or their party's fight), so a server that
-- is full still has one free for whoever holds none.
ArenaRules.COUNT = LobbyRules.PLAYERS
ArenaRules.IDLE = 300 -- seconds: a Rumble Turns battle with no accepted turn, dodge or pick for this long ends

-- Whether a battle whose last accepted move was at `last` is idle at `now`: it ends and gives its arena back.
function ArenaRules.idle(last: number, now: number): boolean
	return now - last >= ArenaRules.IDLE
end

-- The arena for a party, or nil and when the first one frees. `untils[a]` is when arena `a` is free: at or before
-- `now` it is free, and the smaller, the longer it has stood free (0: nothing on it), so a party goes where no
-- finished fight's result is still showing. A run keeps its arena (`keep`, every wave after its first): that one or
-- none, so a run is never moved mid-way.
function ArenaRules.pick(untils: { number }, now: number, keep: number?): (number?, number)
	if keep then
		return if untils[keep] <= now then keep else nil, untils[keep]
	end
	local best, soonest = nil, math.huge
	for a, t in untils do
		if t < soonest then
			best, soonest = a, t
		end
	end
	return if soonest <= now then best else nil, soonest
end

-- Whole seconds to wait from `now` until `at`, at least one (for the refusal the HUD shows).
function ArenaRules.wait(at: number, now: number): number
	return math.max(1, math.ceil(at - now))
end

return ArenaRules
