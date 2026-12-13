--!strict
-- The weekly tower's leaderboard (decision 0179): each player's best floor of the week, in an ordered data store of
-- that week alone. Every READ_EVERY seconds the server reads this week's top TOP into ReplicatedStorage's attribute
-- "TowerTop" (a "rank. name  floor N" line each), which the War Map shows. Display only: a failed read or write is
-- logged; the save's own best is what counts for rewards.

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Saves = require(ReplicatedStorage:WaitForChild("KitRoblox"):WaitForChild("Saves"))
local RumbleCampaign = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RumbleCampaign"))
local StationConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StationConfig"))
local StationRewards = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StationRewards"))
local BestBoard = require(script.Parent:WaitForChild("BestBoard"))

local TowerBoard = {}

TowerBoard.TOP, TowerBoard.READ_EVERY = 10, 120

local function week(): number
	return RumbleCampaign.week(StationRewards.day(os.time()))
end

local function store(n: number): OrderedDataStore?
	local ok, got = pcall(function()
		return DataStoreService:GetOrderedDataStore(
			`{StationConfig.store("StationsTower")}_{n}{Saves.suffix(StationConfig.PRODUCTION_UNIVERSE)}`
		)
	end)
	return if ok then got else nil
end

-- `userId` has reached `floor` this week: written when it is higher than what the board holds.
function TowerBoard.report(userId: number, floor: number)
	local s = store(week())
	if s == nil or floor <= 0 then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			s:UpdateAsync(tostring(userId), function(old)
				return math.max(old or 0, floor)
			end)
		end)
		if not ok then
			warn(`[TowerBoard] could not write {userId}: {err}`)
		end
	end)
end

function TowerBoard.refresh()
	local s = store(week())
	if s == nil then
		return
	end
	local ok, page = pcall(function()
		return s:GetSortedAsync(false, TowerBoard.TOP):GetCurrentPage()
	end)
	if not ok then
		warn(`[TowerBoard] could not read: {page}`)
		return
	end
	local rows = {}
	for i, entry in page :: any do
		local id = tonumber(entry.key)
		table.insert(rows, `{i}. {if id then BestBoard.nameOf(id) else "?"}  floor {entry.value}`)
	end
	ReplicatedStorage:SetAttribute("TowerTop", table.concat(rows, "\n"))
end

function TowerBoard.start()
	task.spawn(function()
		while true do
			TowerBoard.refresh()
			task.wait(TowerBoard.READ_EVERY)
		end
	end)
end

return TowerBoard
