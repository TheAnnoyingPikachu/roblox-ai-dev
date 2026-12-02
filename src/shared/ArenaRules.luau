--!strict
-- The arenas (decision 0147): four battlefields, so several parties fight their waves at once. Pure: which arena
-- a party gets. Times are the server's clock (os.clock()); StationsServer works out when each arena is free.

local ArenaRules = {}

ArenaRules.COUNT = 4 -- SHANNON, 2026-12-02: four arenas; a fifth party waits for the first free one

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
