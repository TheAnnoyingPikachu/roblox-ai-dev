--!strict
-- The lobby (decision 0151): a server holds 12 players, each with a ranch of their own, far from every other (the Dune
-- Oasis). Pure: who gets which ranch. A slot is a ranch, 1 to 12. StationsServer calls `place` when a player joins;
-- World.luau stands the ranches.

local LobbyRules = {}

LobbyRules.PLAYERS = 12 -- Max Players for the place: a ranch each
LobbyRules.SQUAD = 3 -- players in a squad wave; anyone in the lobby can join one

-- The slot for a player who joins: the lowest free one, or nil when the lobby is full. `taken[slot]` is true for a
-- ranch that has an owner.
function LobbyRules.place(taken: { [number]: boolean }): number?
	for slot = 1, LobbyRules.PLAYERS do
		if not taken[slot] then
			return slot
		end
	end
	return nil
end

return LobbyRules
