--!strict
-- Live tuning on the server (decision 0131): reads LiveTuning's keys from ConfigService (the Creator Hub's Configs
-- page), applies them inside their approved ranges, and hands them to every client as ReplicatedStorage attributes
-- ("Live_<key>"), which the HUD applies too. A key that is missing, or a ConfigService that cannot be reached, means
-- the key's default. The tuning is read once, when the server starts, and held until it closes: a change on the
-- Configs page reaches new servers only (QA sweep, SRV-17: a save's change runs again at write time with the shared
-- tables as they then are, so a price raised in between took back an egg just bought).

local ConfigService = game:GetService("ConfigService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LiveTuning = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("LiveTuning"))

local LiveConfig = {}

local held: ConfigSnapshot? = nil

local function publish(snapshot: ConfigSnapshot?)
	local raw = {}
	for key in LiveTuning.KEYS do
		if snapshot then
			local ok, value = pcall(snapshot.GetValue, snapshot, key)
			raw[key] = if ok then value else nil
		end
	end
	local used = LiveTuning.apply(raw)
	for key, value in used do
		ReplicatedStorage:SetAttribute(`Live_{key}`, value)
	end
end

-- The defaults at once, then the live values when ConfigService answers (it can wait a long time, or for ever in
-- an unpublished place), so nothing at start waits on it.
function LiveConfig.start()
	publish(nil)
	task.spawn(function()
		local ok, snapshot = pcall(function()
			return ConfigService:GetConfigAsync()
		end)
		if not ok then
			warn(`[LiveConfig] configs unavailable, using defaults: {snapshot}`)
			return
		end
		held = snapshot
		publish(snapshot)
	end)
end

-- The newest value of a key that is not tuning (the reward codes, the alert's message id: decision 0178), so these
-- reach running servers. Nil when ConfigService has not answered or the key is not there.
function LiveConfig.latest(key: string): any
	local snapshot = held
	if snapshot == nil then
		return nil
	end
	local ok, value = pcall(function()
		snapshot:Refresh()
		return snapshot:GetValue(key)
	end)
	return if ok then value else nil
end

return LiveConfig
