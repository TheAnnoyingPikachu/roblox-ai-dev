--!strict
-- "Your animals are ready" (decision 0178). Off until the owner gives it a "readyMessageId" config (a notification
-- string's asset id) and a secret "NotifyApiKey" (an Open Cloud key), with HTTP requests allowed: until then nothing
-- here touches HttpService or MemoryStore. A player who leaves goes on a MemoryStore list under the time their
-- animals are ready (StationProgress.readyAt); every running server of the game looks at it once a minute and sends
-- what is due through Open Cloud. With no server running nothing is sent. Roblox delivers at most one a day, only to
-- players 13 and over who said yes.

local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationProgress = require(Shared:WaitForChild("StationProgress"))
local Saves = require(ReplicatedStorage:WaitForChild("KitRoblox"):WaitForChild("Saves"))
local LiveConfig = require(script.Parent:WaitForChild("LiveConfig"))

local Notify = {}

local SECRET = "NotifyApiKey"
local EVERY = 60
local MOST = 50 -- sends a server makes in one look

local function list(): MemoryStoreSortedMap
	return MemoryStoreService:GetSortedMap(
		StationConfig.store("StationsReady") .. Saves.suffix(StationConfig.PRODUCTION_UNIVERSE)
	)
end

-- The message and the key when alerts are set up, else nothing.
local function setup(): (string?, Secret?)
	local id = LiveConfig.latest("readyMessageId")
	if type(id) ~= "string" or id == "" then
		return nil, nil
	end
	local ok, key = pcall(HttpService.GetSecret, HttpService, SECRET)
	if not ok then
		return nil, nil
	end
	return id, key
end

local function send(userId: string, messageId: string, key: Secret)
	local ok, response = pcall(function()
		return HttpService:RequestAsync({
			Url = `https://apis.roblox.com/cloud/v2/users/{userId}/notifications`,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json", ["x-api-key"] = key :: any },
			Body = HttpService:JSONEncode({
				source = { universe = `universes/{game.GameId}` },
				payload = { type = "MOMENT", message_id = messageId, analytics_data = { category = "ready" } },
			}),
		})
	end)
	if not ok then
		warn(`[Notify] not sent: {response}`)
	elseif not response.Success then
		warn(`[Notify] not sent: {response.StatusCode} {response.Body}`)
	end
end

-- shortcut: two servers looking at once may both send; Roblox's one a day drops the second. A send that fails is
-- not tried again: it is a reminder.
local function look()
	local messageId, key = setup()
	ReplicatedStorage:SetAttribute("ReadyAlerts", messageId ~= nil or nil) -- the HUD asks players only then
	if messageId == nil or key == nil then
		return
	end
	local map = list()
	for _, item in map:GetRangeAsync(Enum.SortDirection.Ascending, MOST, nil, { sortKey = os.time() }) do
		map:RemoveAsync(item.key)
		local userId = tonumber(item.key)
		if userId and Players:GetPlayerByUserId(userId) == nil then
			send(item.key, messageId, key)
		end
	end
end

function Notify.start()
	task.spawn(function()
		task.wait(10) -- the configs answer a moment after a server starts
		while true do
			local ok, err = pcall(look)
			if not ok then
				warn(`[Notify] {err}`)
			end
			task.wait(EVERY + math.random(0, 10)) -- servers spread out
		end
	end)
end

-- Player `player` leaves with this save: put them down for when something is ready.
function Notify.left(player: Player, profile: any)
	if setup() == nil or profile == nil then
		return
	end
	local now = os.time()
	local at = StationProgress.readyAt(profile, now)
	task.spawn(function()
		local ok, err = pcall(function()
			if at then
				list():SetAsync(tostring(player.UserId), true, math.min(at - now + 86400, 45 * 86400), at)
			else
				list():RemoveAsync(tostring(player.UserId))
			end
		end)
		if not ok then
			warn(`[Notify] {err}`)
		end
	end)
end

-- They are back: nothing to remind them of.
function Notify.joined(player: Player)
	if setup() == nil then
		return
	end
	task.spawn(function()
		pcall(function()
			list():RemoveAsync(tostring(player.UserId))
		end)
	end)
end

return Notify
