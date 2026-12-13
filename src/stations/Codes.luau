--!strict
-- Reward codes (decision 0178). Server only: this list never reaches a client. A code is written here in capitals;
-- what it gives is a StationRewards spec (`pays` are coins, counted in the player's own wave pays). The owner can add
-- more without a release: a "codes" config on the Creator Hub, {"SUMMER": {"pays": 5, "samples": 5}}. No Roblox APIs.

local Codes = {}

export type Gift = { pays: number?, samples: number?, egg: string?, eggs: number? }

Codes.LIST = {
	WELCOME = { pays = 5, samples = 5 },
	STATIONS = { egg = "below" },
} :: { [string]: Gift }

-- A config code gives at most this much, so a slip on the Configs page cannot hand out a fortune.
Codes.MAX_PAYS, Codes.MAX_SAMPLES, Codes.MAX_EGGS = 50, 50, 3

local function count(x: any, most: number): number
	return if type(x) == "number" and x == x then math.clamp(math.floor(x), 0, most) else 0
end

-- What code `key` (StationRewards.codeKey) gives, or nil. `live` is the "codes" config, if any.
function Codes.find(key: string, live: any): Gift?
	if Codes.LIST[key] then
		return Codes.LIST[key]
	end
	if type(live) ~= "table" then
		return nil
	end
	for name, raw in live do
		if type(name) == "string" and string.upper(name) == key and type(raw) == "table" then
			local egg = if raw.egg == "best" or raw.egg == "below" then raw.egg else nil
			local gift: Gift = {
				pays = count(raw.pays, Codes.MAX_PAYS),
				samples = count(raw.samples, Codes.MAX_SAMPLES),
				egg = egg,
				eggs = if egg then math.max(1, count(raw.eggs, Codes.MAX_EGGS)) else nil,
			}
			return if egg or gift.pays ~= 0 or gift.samples ~= 0 then gift else nil
		end
	end
	return nil
end

return Codes
