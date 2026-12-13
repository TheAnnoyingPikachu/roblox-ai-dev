--!strict
-- Badges (decision 0178): what a save has earned (StationRewards.badges) is awarded after its changes, so at join
-- too. An id of 0 in StationConfig.BADGES is a badge not created yet: skipped.

local BadgeService = game:GetService("BadgeService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationRewards = require(Shared:WaitForChild("StationRewards"))

local Badges = {}

local tried: { [Player]: { [number]: boolean } } = {}

-- shortcut: an award that fails is tried again only when the player next joins
function Badges.update(player: Player, profile: any)
	for _, name in StationRewards.badges(profile) do
		local id = StationConfig.BADGES[name]
		local mine = tried[player] or {}
		tried[player] = mine
		if id and id > 0 and not mine[id] then
			mine[id] = true
			task.spawn(function()
				local ok, err = pcall(function()
					if not BadgeService:UserHasBadgeAsync(player.UserId, id) then
						BadgeService:AwardBadgeAsync(player.UserId, id)
					end
				end)
				if not ok then
					warn(`[Badges] {name} ({id}) for {player.UserId}: {err}`)
				end
			end)
		end
	end
end

function Badges.forget(player: Player)
	tried[player] = nil
end

return Badges
