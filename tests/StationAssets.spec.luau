--!strict
-- src/shared/StationAssets.luau is generated from tools/blender/stations/manifest.json; this keeps
-- the two in step (run tools/blender/write-assets-module.mjs stations after a build or an upload).
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local T = require("./framework")
local StationAssets = require("../src/shared/StationAssets")
local StationConfig = require("../src/shared/StationConfig")
local StationRules = require("../src/shared/StationRules")

local describe, it, expect = T.describe, T.it, T.expect

local manifest = serde.decode("json", fs.readFile("tools/blender/stations/manifest.json"))

local function count(t: { [any]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

describe("StationAssets", function()
	it("has exactly the manifest's assets, sizes, mesh parts and glow colours", function()
		for name, entry in manifest do
			local asset = StationAssets[name]
			expect(asset == nil).toBe(false)
			for i = 1, 3 do
				expect(asset.size[i]).toBe(entry.size_studs[i])
			end
			for _, part in asset.parts do
				expect(entry.parts[part] == nil).toBe(false)
			end
			expect(#asset.parts).toBe(count(entry.parts))
			expect(count(asset.glow)).toBe(count(entry.glow))
			for part in asset.glow do
				expect(entry.parts[part] == nil).toBe(false)
			end
		end
		expect(count(StationAssets)).toBe(count(manifest))
	end)

	it("has a centre for every mesh and a joint for every moving piece, as in the manifest", function()
		for name, entry in manifest do
			local asset = StationAssets[name]
			expect(count(asset.centres)).toBe(#asset.parts)
			for part, c in asset.centres do
				for i = 1, 3 do
					expect(c[i]).toBe(entry.centres[part][i])
				end
			end
			expect(count(asset.joints)).toBe(count(entry.joints))
			expect(asset.lift or 0).toBe(entry.lift or 0)
			for part, j in asset.joints do
				-- a skinned model's joints are bones in its one mesh (decision 0102), not meshes of their own
				expect(asset.centres[part] == nil).toBe(asset.skinned == true)
				for i = 1, 3 do
					expect(j[i]).toBe(entry.joints[part][i])
				end
			end
		end
	end)

	it("has a still model for every egg: one painted piece, no joints", function()
		local eggs = table.clone(StationConfig.EGGS)
		for _, egg in StationConfig.SECRET_EGGS do
			table.insert(eggs, egg)
		end
		for _, egg in eggs do
			local name = `egg_{egg.id}`
			local asset = StationAssets[name]
			expect(asset == nil).toBe(false)
			expect(asset.model == nil).toBe(false) -- uploaded
			expect(table.find(asset.parts, `{name}_body`) == nil).toBe(false)
			expect(asset.glow[`{name}_body`]).toBeNil()
			expect(count(asset.joints)).toBe(0)
			-- Ranch.luau sizes the eggs by their shell (World's EGG_BUILT); a crown or a horn on top may stand up to 4.5
			-- (decision 0110: the Crown Egg's crown). An egg with nothing on top is its shell alone, 2.86 to 2.92 (STATION-149:
			-- the eggs lost their bases)
			expect(asset.size[2] >= 2.85 and asset.size[2] <= 4.5).toBeTruthy()
		end
	end)

	it("has a still model for every piece of the hub's centre that World.luau stands there", function()
		local pieces = 0
		for name in string.gmatch(fs.readFile("src/stations/World.luau"), '"(hub_[%w_]+)"') do
			pieces += 1 -- World.luau names each model once, in PIECES
			local asset = StationAssets[name]
			expect(asset == nil).toBe(false)
			expect(asset.model == nil).toBe(false) -- uploaded
			expect(table.find(asset.parts, `{name}_body`) == nil).toBe(false)
			expect(count(asset.joints)).toBe(0)
			for _, tris in manifest[name].parts do
				expect(tris <= 20000).toBeTruthy()
			end
		end
		expect(pieces).toBe(34)
		for name in manifest do -- and nothing is built for the hub that is not used
			if string.sub(name, 1, 4) == "hub_" then
				pieces -= 1
			end
		end
		expect(pieces).toBe(0)
	end)

	it("has models for every station's training area at every Training Grounds level", function()
		local levels = #(StationConfig.upgrade("grounds") :: StationConfig.Upgrade).levels
		local known = 0
		for _, st in StationConfig.STATIONS do
			local shown = table.create(levels + 1, 0)
			for name, asset in StationAssets do
				local station, first, last = string.match(name, "^area_(%a+)_(%d)_(%d)$")
				if station == st.id then
					known += 1
					expect(asset.model == nil).toBe(false) -- uploaded
					expect(table.find(asset.parts, `{name}_body`) == nil).toBe(false)
					expect(count(asset.joints)).toBe(0)
					expect((tonumber(last) :: number) <= levels).toBeTruthy()
					for level = tonumber(first) :: number, tonumber(last) :: number do
						shown[level + 1] += 1
					end
					for _, tris in manifest[name].parts do
						expect(tris <= 20000).toBeTruthy()
					end
				end
			end
			for level = 0, levels do
				expect(shown[level + 1] > 0).toBeTruthy()
			end
		end
		for name in manifest do -- and every area's model belongs to a station
			if string.sub(name, 1, 5) == "area_" then
				known -= 1
			end
		end
		expect(known).toBe(0)
	end)

	it("has a model for every piece of moving kit that Areas.luau stands", function()
		local used: { [string]: boolean } = {}
		for name in string.gmatch(fs.readFile("src/stations/Areas.luau"), '"(kit_[%w_]+)"') do
			used[name] = true
			local asset = StationAssets[name]
			expect(asset == nil).toBe(false)
			expect(asset.model == nil).toBe(false) -- uploaded
			expect(table.find(asset.parts, `{name}_body`) == nil).toBe(false)
			expect(count(asset.joints)).toBe(0)
		end
		expect(count(used)).toBe(3)
		for name in manifest do -- and no kit is built that is not stood
			if string.sub(name, 1, 4) == "kit_" then
				expect(used[name]).toBe(true)
			end
		end
	end)

	it("has a model for every piece of the Fossil Dig's site that Valley.luau stands", function()
		local list = string.match(fs.readFile("src/stations/Valley.luau"), "DIG_MODELS = {(.-)}") :: string
		local used = 0
		for name in string.gmatch(list, '"(dig_[%w_]+)"') do
			used += 1
			local asset = StationAssets[name]
			expect(asset == nil).toBe(false)
			expect(asset.model == nil).toBe(false) -- uploaded
			expect(table.find(asset.parts, `{name}_body`) == nil).toBe(false)
		end
		for name in manifest do -- and none is built that is not stood
			if string.sub(name, 1, 4) == "dig_" then
				used -= 1
			end
		end
		expect(used).toBe(0)
	end)

	it("has a model for every look of every ranch upgrade's building, and no other homestead model", function()
		local looks: { [string]: boolean } = {}
		for _, u in StationConfig.UPGRADES do
			if u.id ~= "grounds" then -- the Training Grounds are the six areas
				local n = #u.levels + 1 -- a look for every level, from a ruin at 0 (decision 0144)
				for look = 1, n do
					local name = `home_{u.id}_{look}`
					looks[name] = true
					local asset = StationAssets[name]
					expect(asset == nil).toBe(false)
					expect(asset.model == nil).toBe(false) -- uploaded
					expect(table.find(asset.parts, `{name}_body`) == nil).toBe(false)
					expect(count(asset.joints)).toBe(0)
					for _, tris in manifest[name].parts do
						expect(tris <= 20000).toBeTruthy()
					end
				end
			end
		end
		expect(count(looks)).toBe(71)
		for name in manifest do
			if string.sub(name, 1, 5) == "home_" then
				expect(looks[name]).toBe(true)
			end
		end
	end)

	-- decision 0181; a coat without its texture id would have every server load the Decal to find it
	it("has every coat, its texture resolved, for every animal and variant, and for nothing else", function()
		local animals: { [string]: boolean } = {}
		for _, sp in StationConfig.SPECIES do
			animals[StationRules.assetOf(sp.id, nil)] = true
			for _, va in sp.variants do
				animals[StationRules.assetOf(sp.id, va.id)] = true
			end
		end
		for name, asset in StationAssets do
			for _, coat in StationConfig.COATS do
				expect((asset :: any)[`{coat.id}Texture`] ~= nil).toBe(animals[name] == true)
			end
		end
	end)

	-- QA sweep, REL-6: every server loaded 26 jointed models the ForgeGUI ones had replaced, and every phone
	-- downloaded them as pictures
	it("holds no animal model that no species or variant uses", function()
		local used: { [string]: boolean } = {}
		for _, sp in StationConfig.SPECIES do
			used[StationRules.assetOf(sp.id, nil)] = true
			for _, va in sp.variants do
				used[StationRules.assetOf(sp.id, va.id)] = true
			end
		end
		local unused = {}
		for name in StationAssets do
			if string.sub(name, 1, 9) == "creature_" and not used[name] then
				table.insert(unused, name)
			end
		end
		table.sort(unused)
		expect(table.concat(unused, ", ")).toBe("")
	end)

	it("keeps every creature a jointed body under 20,000 triangles a mesh", function()
		for name, entry in manifest do
			local kind = string.sub(name, 1, 4)
			if
				kind == "egg_"
				or kind == "hub_"
				or kind == "area"
				or kind == "kit_"
				or kind == "home"
				or kind == "scen"
				or kind == "dig_" -- the Fossil Dig's site (STATION-335)
				or kind == "stal" -- stall_: a ranch's vendor stall, a still prop (STATION-130)
			then
				continue -- scenery_: still props (decision 0085)
			end
			for _, piece in { "body", "head", "leg_fl", "leg_fr", "leg_bl", "leg_br", "tail" } do
				-- a skinned model is one mesh: its pieces are bones, named by its joints (decision 0102)
				local here = if entry.skinned
					then piece == "body" or entry.joints[`{name}_{piece}`] ~= nil
					else entry.parts[`{name}_{piece}`] ~= nil
				expect(here).toBe(true)
			end
			for _, tris in entry.parts do
				expect(tris <= 20000).toBeTruthy()
			end
			-- every piece but the body turns on a joint; a dragon's two wings are two more. A held weapon's
			-- "tip" and "neck" bones (for its trail) ride on its arm and do not count, nor do an arm's elbow bones,
			-- nor the more a chain has (the Dark Drake's neck base, jaw, wing hands and its tail's middle and end)
			local turning = 0
			for part in entry.joints do
				if
					string.find(part, "_tip$") == nil
					and string.find(part, "_neck$") == nil
					and string.find(part, "_elbow_[lr]$") == nil
					and string.find(part, "_arrow$") == nil -- (nor a stowed arrow's)
					and string.find(part, "_neck_base$") == nil
					and string.find(part, "_jaw$") == nil
					and string.find(part, "_hand_[lr]$") == nil
					and string.find(part, "_tail_mid$") == nil
					and string.find(part, "_tail_end$") == nil
					and string.find(part, "_weapon$") == nil -- (nor a weapon turning in its fist)
					-- nor what a pipeline rig has more (decision 0133): its root, spine, chest and neck, a shin and
					-- a foot to each leg, and the rest of its tail
					and string.find(part, "_root$") == nil
					and string.find(part, "_spine$") == nil
					and string.find(part, "_chest$") == nil
					and string.find(part, "_neck%d$") == nil
					and string.find(part, "_[lr]neck%d$") == nil -- (nor the Hydra's two side necks)
					and string.find(part, "_lower_[fb][lr]$") == nil
					and string.find(part, "_foot_[fb][lr]$") == nil
					and string.find(part, "_tail%d$") == nil
					and string.find(part, "_trunk%d$") == nil -- (nor an elephant's trunk and ears)
					and string.find(part, "_ear_[lr]$") == nil
				then
					turning += 1
				end
			end
			-- a dragon's two wings, the Hydra's two side heads
			expect(turning).toBe(if string.find(name, "^foe_dragon") or string.find(name, "^boss_hydra") then 8 else 6)
		end
	end)

	it("has a model for every Hexbound foe, of its kind, with a sane size and tint", function()
		for _, f in StationConfig.FOES do
			-- SHANNON's ForgeGUI model of its kind (decision 0104)
			expect(string.find(f.model, `^foe_{f.kind}`) ~= nil and string.find(f.model, "_forge$") ~= nil).toBe(true)
			expect(StationAssets[f.model] == nil).toBe(false)
			expect(StationAssets[f.model].model == nil).toBe(false) -- uploaded
			expect(f.size == nil or f.size >= 0.5).toBeTruthy()
			-- as big as it likes, but its wings pass the arena gate's 42-stud opening (Arena.luau)
			expect(StationAssets[f.model].size[1] * (f.size or 1) <= 42).toBe(true)
			if f.tint then
				expect(#f.tint).toBe(3)
				for _, c in f.tint do
					expect(c >= 0 and c <= 255).toBeTruthy()
				end
			end
		end
		for _, kind in StationConfig.FOE_KINDS do -- every kind has an enemy
			local any = false
			for _, f in StationConfig.FOES do
				any = any or f.kind == kind
			end
			expect(any).toBe(true)
		end
	end)

	it("names the model of every animal and variant, and it is in the asset table", function()
		for _, sp in StationConfig.SPECIES do
			expect(StationAssets[StationRules.assetOf(sp.id, nil)] == nil).toBe(false)
			for _, va in sp.variants do
				expect(StationAssets[StationRules.assetOf(sp.id, va.id)] == nil).toBe(false)
			end
		end
	end)
end)
