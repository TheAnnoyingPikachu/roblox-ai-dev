--!strict
-- The lobby (decision 0138): a server holds 12 players in four groups of three ranches. Pure: who gets which ranch.
-- A slot is a ranch, 1 to 12; slots 1 to 3 are group 1, 4 to 6 group 2, and so on. Not wired yet: the world still
-- has three ranches (World.RANCHES), and the server will call `place` when it has twelve.

local LobbyRules = {}

LobbyRules.GROUPS = 4
LobbyRules.PER_GROUP = 3
LobbyRules.PLAYERS = LobbyRules.GROUPS * LobbyRules.PER_GROUP -- Max Players for the place
LobbyRules.SQUAD = 3 -- players in a squad wave; anyone in the lobby can join one

-- The group (1 to GROUPS) a slot is in.
function LobbyRules.group(slot: number): number
	return (slot - 1) // LobbyRules.PER_GROUP + 1
end

-- The slots of a group, in order.
function LobbyRules.slots(group: number): { number }
	local out = {}
	for k = 1, LobbyRules.PER_GROUP do
		out[k] = (group - 1) * LobbyRules.PER_GROUP + k
	end
	return out
end

-- The slot for a player who joins, or nil when the lobby is full. `taken[slot]` is true for a ranch that has an
-- owner; `friends` lists the slots of the joiner's friends who are here.
-- * With friends here: the group with room that holds the most of them (the lowest such group on a tie).
-- * With none, or when every friend's group is full: the emptiest group (the lowest on a tie), so a friend who
--   joins a moment later still finds room beside them.
-- Within the group, its lowest free slot.
function LobbyRules.place(taken: { [number]: boolean }, friends: { number }?): number?
	local count, near = {}, {}
	for g = 1, LobbyRules.GROUPS do
		count[g], near[g] = 0, 0
		for _, slot in LobbyRules.slots(g) do
			if taken[slot] then
				count[g] += 1
			end
		end
	end
	for _, slot in friends or {} do
		if slot >= 1 and slot <= LobbyRules.PLAYERS and slot % 1 == 0 and taken[slot] then
			near[LobbyRules.group(slot)] += 1
		end
	end
	local best: number? = nil
	for g = 1, LobbyRules.GROUPS do
		if count[g] < LobbyRules.PER_GROUP then
			local b = best
			if b == nil or near[g] > near[b] or (near[g] == near[b] and count[g] < count[b]) then
				best = g
			end
		end
	end
	if best == nil then
		return nil
	end
	for _, slot in LobbyRules.slots(best) do
		if not taken[slot] then
			return slot
		end
	end
	return nil
end

return LobbyRules
