--!strict
-- What stands on a ranch's homestead (decisions 0034 and 0072): an open round green, not a fenced plot.
-- The lawn, the gate and the teleport pad are World's; this builds everything on the lawn from the
-- owner's upgrade levels and builds it again when one changes:
--   the herd's meadow in the middle, inside a ring path;
--   the buildings of the ranch's upgrades, each a Blender model: a look for every level (decision 0144), from a
--   run down one at level 0. The Ranch House, Barn, Hatchery, Egg Cellar and Brooder stand round the path; the
--   Windmill, Trophy Lodge, Titan's Den and the War Camp stand out on the ranch's map, each on its landmark
--   (decision 0157: ValleyMap.LANDMARKS);
--   the two vendors' stalls by the way in, the paths, and the six training areas (Areas.luau);
--   the sum of all levels brings the rest: paving, benches, lamps, an orchard, flowers, a field, a
--   well, a shelter, a garden, a fire, hives, flags, and more trees, bushes and rocks.
-- Upgrades are bought in the ranch menu, opened at the house door (a prompt tagged "RanchMenu").
-- Bought eggs wait on the egg rack at the Egg Cellar (a prompt tagged "EggStorage" lets the owner
-- choose one to hatch) and hatch in the Hatchery's nests, as many as its level gives, where a
-- finished egg is opened by its own prompt (Ranch.eggs shows them all). The stalls carry prompts
-- tagged "Vendor" (attribute Kind = "eggs" or "gear"), and the Windmill's till one tagged "Mill": the
-- owner collects its coins there. Also tagged: TrainPad (Ranch, Station), RanchNest (Ranch). Display
-- only: no game rules live here.
--
-- Places are polar: studs from the homestead's middle, and degrees where 0 is to the right and 90 is
-- away from the hub (ValleyMap's plan); a third number is the height of the land a building out on the map stands on. A building's own numbers (what is solid, where its door, nests,
-- trays or sails are) are those of tools/blender/stations/scenes/ranch_tiers.py, x to its right and y to
-- its back, its front to the middle: change the two together (`LOOKS`).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationAssets = require(Shared:WaitForChild("StationAssets"))
local ValleyMap = require(Shared:WaitForChild("ValleyMap"):WaitForChild("SelectMap"))
local Props = require(script.Parent:WaitForChild("Props"))
local World = require(script.Parent:WaitForChild("World"))
local Areas = require(script.Parent:WaitForChild("Areas"))
local Creatures = require(script.Parent:WaitForChild("Creatures"))

local part, pillar = Props.part, Props.pillar
local kit = World.kit
local disc, ball, glow = kit.disc, kit.ball, kit.glow
local pine, bush, rock = kit.pine, kit.bush, kit.rock

local Ranch = {}

local LAWN = World.LAWN -- the lawn's top, above the homestead's ground: everything here stands on it
local HOME = ValleyMap.HOME
local MEADOW, RING0, RING1 = 34, 37, ValleyMap.RING -- the meadow's radius, the ring path's two edges

local M = Enum.Material
local V = Vector3.new
local rad = math.rad
local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(45, 40, 55)
local STONE = Color3.fromRGB(150, 146, 140)
local PATH = Color3.fromRGB(214, 198, 168)
local DIRT = Color3.fromRGB(206, 180, 136) -- sandy (decision 0085)
local WOOD = Color3.fromRGB(170, 118, 72)
local WOOD_DARK = Color3.fromRGB(112, 76, 48)
local BARK = Color3.fromRGB(96, 66, 44)
local ROOF = Color3.fromRGB(96, 70, 62)
local HAY = Color3.fromRGB(232, 196, 110)
local RAIL = Color3.fromRGB(236, 226, 204) -- the team pen's rails
local WARM = Color3.fromRGB(255, 214, 140)
local WATER = Color3.fromRGB(80, 170, 235)
local GOLD = Color3.fromRGB(255, 200, 70)
local HEDGE = Color3.fromRGB(70, 140, 72)
local BANNER = Color3.fromRGB(226, 78, 64)
local BLOOM = { Color3.fromRGB(255, 140, 185), Color3.fromRGB(255, 225, 100), Color3.fromRGB(185, 150, 255) }

-- Where each upgrade's building stands: how far out, at what angle (and how high, out on the map). The vendors' stalls
-- too.
local WINDMILL, LODGE, WAR = ValleyMap.landmark("windmill"), ValleyMap.landmark("lodge"), ValleyMap.landmark("war")
-- a spot on the War Camp's mesa, `out` studs beyond its middle (away from the homestead) and `across` to the side
local function camp(out: number, across: number): { number }
	local x, z = (WAR.r + out), across
	return { math.sqrt(x * x + z * z), WAR.deg + math.deg(math.atan2(z, x)), WAR.h }
end
local PLACE: { [string]: { number } } = {
	house = { 84, 86 },
	barn = { 84, 238 },
	-- every look clear of every way at every level (measured in Studio, STATION-230): the Hatchery on the lawn
	-- between the egg stall and the windmill, the Brooder and the Egg Storage either side of the orchard
	hatchery = { 65, 325.5 },
	cellar = { 98, 42 },
	brooder = { 98, 14 },
	-- out on the map (decision 0157): the Windmill on Windy Bluff, the Lodge on Champion's Crag
	windmill = { WINDMILL.r, WINDMILL.deg, WINDMILL.h },
	lodge = { LODGE.r, LODGE.deg, LODGE.h },
	-- the War Camp (decision 0145) on Drum Mesa round its parade ground: the Armory at its back, the Drums and the
	-- Banners either side
	armory = camp(30, 0),
	drums = camp(-8, 30),
	banners = camp(-8, -30),
	den = { ValleyMap.DEN.face, ValleyMap.DEN.deg }, -- its front on the face of its knoll (decisions 0075, 0157)
	-- on the pond's bank, its jetty out over the water (decision 0159)
	fishing = { ValleyMap.FISH.r, ValleyMap.FISH.deg },
}
local MARKET = { 62, 298 }
local STALL = 0.65 -- the egg vendor's stall model, this times its built size
-- Each building's looks (decision 0144), in its own numbers (scenes/ranch_tiers.py): `solid`, unseen blocks
-- { x, y, foot, width, depth, height }; `door`, the Ranch House's { x, y, sill }; `nests`, the Hatchery's
-- { x, y, z } and `floor` the block that carries them; `rack`, the Egg Storage's trays { x, front row's y, cols,
-- rows }; `sails` { in front, high, span, arms, look } and `till` { x, y, its own stand? }; `glass`, panes the
-- model leaves out: { "dome", x, y, z, radius, squash } (a half ball), { "cyl", x, y, z, radius, height },
-- { "box", x, y, z, width, depth, height, tilt }; `smoke`, chimneys { x, y, z }; `fish`, how far out along the
-- Fishing Hole's jetty the player stands to fish (scenes/fishing_hole.py: TIP).
type Look = {
	solid: { { number } }?,
	door: { number }?,
	nests: { { number } }?,
	floor: { number }?,
	rack: { number }?,
	sails: { number }?,
	till: { number }?,
	glass: { { any } }?,
	smoke: { { number } }?,
	fish: number?,
}
local function ring(n: number, r: number, z: number, turn: number?): { { number } }
	local out = {}
	for k = 0, n - 1 do
		local a = rad((turn or 90) + k * 360 / n)
		table.insert(out, { math.cos(a) * r, math.sin(a) * r, z })
	end
	return out
end
local function both(...: { { number } }): { { number } }
	local out = {}
	for _, list in { ... } do
		table.move(list, 1, #list, #out + 1, out)
	end
	return out
end
local LOOKS: { [string]: { Look } } = {
	house = {
		{ solid = { { 0, 0, 0, 11, 10, 8 } }, door = { -1.4, -5.2, 0.2 } },
		{ solid = { { 0, 0, 0, 12.5, 11.5, 9.5 } }, door = { -0.4, -5.95, 0.05 } },
		{
			solid = { { 0, -1, 0, 19.6, 18.2, 1.6 }, { 0, 1.4, 1.6, 17, 13, 15 } },
			door = { 2.8, -6, 1.7 },
			smoke = { { 5.2, 4, 19.6 } },
		},
		{
			solid = { { 0, 2, 0, 24, 16, 24 }, { 15.4, 3.6, 0, 9, 12, 15 }, { 0, -9.6, 0, 28, 8, 1.6 } },
			door = { 0, -6.1, 1.8 },
			smoke = { { -7.6, 3, 28.8 } },
		},
		{
			solid = {
				{ -13.5, 1.5, 0, 14, 18, 20 },
				{ 13.5, 1.5, 0, 14, 18, 20 },
				{ 0, 2, 0, 15, 15, 20 },
				{ 0, 1, 19, 9.4, 9.4, 23 },
				{ 0, -8.6, 0, 9.4, 6, 2.4 },
			},
			door = { 0, -6.3, 2.6 },
		},
	},
	barn = {
		{ solid = {} },
		{ solid = { { 0, 5, 0, 18, 1, 10 } } },
		{ solid = { { 0, 0.5, 0, 16, 15, 16 } } },
		{ solid = { { 0, 0.5, 0, 22, 21, 22 } } },
		{ solid = { { 2, 1.5, 0, 22, 21, 23 }, { -13.6, 1.4, 0, 8.6, 20, 7 }, { 17.4, 6.4, 0, 7.2, 7.2, 24 } } },
		{
			solid = {
				{ 0, 1, 0, 20, 24, 24 },
				{ -15, 1.5, 0, 10, 21, 10 },
				{ 15, 1.5, 0, 10, 21, 10 },
				{ -17.4, 16.6, 0, 7, 7, 25 },
				{ 17.4, 16.6, 0, 7, 7, 25 },
				{ 0, 2, 22.6, 8, 8, 13 },
			},
		},
	},
	hatchery = { -- the nests: as many as the level holds (3, 4, 5, 6, 8, 10)
		{ nests = { { -4.6, 0, 0.2 }, { 0, 0, 0.2 }, { 4.6, 0, 0.2 } }, floor = { 0, 0, 0, 16, 8, 0.3 } },
		{
			nests = { { -2.3, -2.2, 0.4 }, { 2.3, -2.2, 0.4 }, { -2.3, 2.2, 0.4 }, { 2.3, 2.2, 0.4 } },
			floor = { 0, 0, 0, 12, 10, 0.4 },
		},
		{
			nests = {
				{ -9.6, -0.6, 1.4 },
				{ -4.8, -0.6, 1.4 },
				{ 0, -0.6, 1.4 },
				{ 4.8, -0.6, 1.4 },
				{ 9.6, -0.6, 1.4 },
			},
			floor = { 0, 0, 0, 25, 11.4, 1.4 },
			solid = { { 0, 5.2, 1.4, 24, 0.4, 9 } },
		},
		{ nests = ring(6, 5.4, 4), floor = { 0, 0, 0, 20, 20, 4 } },
		{
			nests = ring(8, 7, 4.2),
			floor = { 0, 0, 0, 24, 24, 4.2 },
			glass = { { "dome", 0, 0, 5.6, 11.9, 0.87 } },
		},
		{
			nests = both(ring(7, 7.4, 0.75), ring(3, 3, 0.75, 30)),
			floor = { 0, 0, 0, 22, 22, 0.75 },
			glass = {
				{ "cyl", 0, 0, 0.75, 11, 8.6 },
				{ "dome", 0, 0, 9.4, 11, 0.78 },
				{ "cyl", -13, 1.6, 0.75, 4, 6.4 },
				{ "dome", -13, 1.6, 7.2, 4, 0.85 },
				{ "cyl", 13, 1.6, 0.75, 4, 6.4 },
				{ "dome", 13, 1.6, 7.2, 4, 0.85 },
			},
		},
	},
	cellar = { -- the trays hold what the level stores (8, 12, 18, 24, 36, 48); ranch_tiers.py `RACKS`
		{ rack = { -9, -5.2, 4, 2 }, solid = { { 2, 4, 0, 13, 11, 5 } } },
		{ rack = { -10, -5, 4, 3 }, solid = { { 2, 4, 0, 14, 11, 6 } } },
		{
			rack = { -13.2, -4, 6, 3 },
			solid = { { 3, 4.4, 0, 14, 12, 7 } },
			glass = { { "box", -13.2, -1.2, 4.6, 12.6, 6.4, 0.2, -22 } },
		},
		{
			rack = { -14.4, -5, 6, 4 },
			solid = { { 4, 4.6, 0, 14, 12, 8 } },
			glass = { { "box", -14.4, -1.8, 0.9, 13.6, 9, 5.9 } },
		},
		{
			rack = { -16.6, -5, 9, 4 },
			solid = { { 5, 4.8, 0, 14, 13, 9.5 } },
			glass = { { "box", -16.6, -1.8, 0.9, 19.5, 9, 6.9 } },
			smoke = { { 9.6, 4.4, 14.4 } },
		},
		{
			rack = { -16.4, -5.6, 8, 6 },
			solid = { { 5, -0.2, 0, 11, 9.6, 8 }, { 6, 6.4, 0, 17, 17, 10.4 } },
			glass = {
				{ "cyl", -16.4, -1.35, 0.9, 9.8, 7.5 },
				{ "dome", -16.4, -1.35, 8.4, 9.8, 0.62 },
				{ "cyl", 6, 6.4, 10.6, 4.4, 6.2 },
				{ "dome", 6, 6.4, 17, 4.5, 1 },
			},
		},
	},
	brooder = {
		{ smoke = { { -3.2, -0.8, 1.2 } } },
		{ solid = { { 0, 0, 0, 8, 8, 8 } } },
		{
			solid = { { -2.6, 0.2, 0, 8, 6.4, 5 }, { 5, 0.2, 0, 6, 4.6, 3.7 } },
			smoke = { { -2.6, 0.2, 16 } },
		},
		{
			solid = { { 0, 0.4, 0, 12.8, 10.8, 9 }, { -8, -0.6, 0, 4, 4.4, 5.6 } },
			smoke = { { -6.4, 0, 18 } },
		},
		{
			solid = { { 3, 0, 0, 14.4, 12.4, 13 }, { -8.2, -0.6, 0, 8, 8, 11 } },
			smoke = { { 0, 2.4, 25 }, { -2.6, -1, 23 } },
		},
		{
			solid = { { 0, 0.6, 0, 30, 15, 13 } },
			glass = { { "cyl", -4.6, 0.6, 4.4, 6.9, 8 }, { "cyl", 4.6, 0.6, 4.4, 7.3, 8 } },
		},
	},
	windmill = { -- a run down mill earns nothing: no sails turn and there is no till
		{ solid = { { 0, 0, 0, 7.4, 7.4, 12 } } },
		{ solid = { { 0, 0, 6.2, 8, 8, 8 } }, sails = { 4.2, 11.2, 15, 4, 1 }, till = { -6.4, -5.2, 1 } },
		{ solid = { { 0, 0, 0, 9.4, 9.4, 18 } }, sails = { 4.7, 14, 19, 4, 2 }, till = { 6.8, -3.4, 0 } },
		{ solid = { { 0, 0, 0, 12, 12, 21 } }, sails = { 6.1, 20.3, 22, 4, 3 }, till = { -7.6, -8, 1 } },
		{ solid = { { 0, 0, 0, 12.4, 12.4, 25 } }, sails = { 6.3, 24, 24, 6, 4 }, till = { 6.4, -9.6, 0 } },
		{ solid = { { 0, 0, 0, 14, 14, 29 } }, sails = { 7.6, 27.2, 28, 8, 5 }, till = { -4.2, -12.2, 0 } },
	},
	lodge = {
		{ solid = { { 0, -0.2, 0, 11, 2.4, 3.2 } } },
		{ solid = { { 0, 0, 0, 10, 4.4, 10 } } },
		{ solid = { { 0, 0.6, 0, 15, 12.4, 0.8 }, { 0, 1, 0.8, 13.6, 9.6, 7 } } },
		{ solid = { { 0, 3, 0, 22, 12, 18 }, { 0, -0.6, 0, 26, 20, 1.6 } }, smoke = { { 6.4, 5, 20.6 } } },
		{
			solid = {
				{ 0, 0, 0, 28, 21, 1.2 },
				{ 0, 2.4, 1.2, 24, 14, 11 },
				{ -5.4, -9.6, 1.2, 1.8, 1.8, 9.6 },
				{ 5.4, -9.6, 1.2, 1.8, 1.8, 9.6 },
				{ -5.4, -5.4, 1.2, 1.8, 1.8, 9.6 },
				{ 5.4, -5.4, 1.2, 1.8, 1.8, 9.6 },
			},
		},
		{ solid = { { 0, 0, 0, 36, 24, 1.5 }, { 0, 2, 0, 24, 12, 20 }, { 0, 0, 12.9, 33, 21, 7 } } },
	},
	den = { -- the hall is the hill's rock (Valley.den): only the gate is solid
		{ solid = { { 0, 0, 0, 34, 8, 20 } } }, -- the fallen rocks close the mouth
		{ solid = {} },
		{ solid = { { -14.5, -1.6, 0, 2.4, 2.4, 18 }, { 14.5, -1.6, 0, 2.4, 2.4, 18 } } },
		{ solid = { { -17.1, -0.6, 0, 6, 5, 21 }, { 17.1, -0.6, 0, 6, 5, 21 }, { 0, -0.8, 19.6, 44, 6, 5 } } },
		{ solid = { { -17.7, -1, 0, 7, 6, 22 }, { 17.7, -1, 0, 7, 6, 22 }, { 0, -1, 20.5, 46, 7, 5 } } },
		{
			solid = {
				{ -23.4, -5, 0, 6.4, 6.4, 18 },
				{ 23.4, -5, 0, 6.4, 6.4, 18 },
				{ -14.5, 0, 0, 6, 5, 17 },
				{ 14.5, 0, 0, 6, 5, 17 },
				{ 0, 0, 17, 30, 6, 22 },
			},
		},
	},
	-- the War Camp (decision 0145, scenes/war_camp.py)
	armory = {
		{ solid = { { 0, 0, 0, 9, 2, 4 } } },
		{ solid = { { 0, 0, 0, 11, 5, 6 } } },
		{ solid = { { 0, 0, 0, 14, 10, 0.4 }, { -2, 2, 0.4, 5, 4, 4.6 } } },
		{ solid = { { 0, 1, 0, 15, 12, 0.6 }, { 0, 2, 0.6, 12, 9, 10 } } },
		{ solid = { { 0, 1, 0, 22, 14, 0.8 }, { -2, 2, 0.8, 14, 10, 9 } } },
		{ solid = { { 0, 0, 0, 24, 18, 1 }, { 0, 2, 1, 14, 10, 13 } } },
	},
	banners = {
		{ solid = { { 0, 0, 0, 1, 1, 6 } } },
		{ solid = { { 0, 0, 0, 1, 1, 6 } } },
		{ solid = { { -4.4, 0, 0, 1.8, 1.8, 8 }, { 0, 0, 0, 1.8, 1.8, 8 }, { 4.4, 0, 0, 1.8, 1.8, 8 } } },
		{ solid = { { 0, 0, 0, 6, 6, 13 } } },
		{ solid = { { -6.4, 0, 0, 5.6, 5.6, 13 }, { 6.4, 0, 0, 5.6, 5.6, 13 } } },
		{ solid = { { 0, 0, 0, 20, 15, 2.4 }, { 0, 1, 2.4, 7, 2, 16 } } },
	},
	-- the Fishing Hole (decision 0159, scenes/fishing_hole.py): its decks' tops are 0.6 over the bank
	fishing = {
		{ fish = 13, solid = { { 0, 8.75, -1.4, 3.4, 11.5, 2 } } },
		{ fish = 19, solid = { { 0, 11.25, -1.4, 3.8, 18.5, 2 } } },
		{
			fish = 23,
			solid = { { 0, 13.25, -1.4, 4.4, 22.5, 2 }, { 8.5, 1.4, 0, 6.6, 0.6, 4.6 }, { 8.5, -3.2, 0, 6, 1.2, 1.4 } },
		},
		{
			fish = 27,
			solid = { { 0, 13.5, -1.4, 4.6, 23, 2 }, { 0, 26.5, -1.4, 10, 5, 2 }, { 10, -1, 0, 6.4, 5.6, 6 } },
		},
		{
			fish = 30,
			solid = { { 0, 13.75, -1.4, 5.4, 25.5, 2 }, { 0, 29.5, -1.4, 12, 8, 2 }, { -11, -1, 0, 8, 7.6, 7 } },
		},
		{
			fish = 32,
			solid = {
				{ 0, 0.4, -0.3, 9, 6, 0.9 },
				{ 0, 15.75, -1.4, 6, 25.5, 2 },
				{ 0, 31.5, -1.4, 13, 8, 2 },
				{ -12, -1.4, 0, 9, 8.4, 7.5 },
				{ 9, -2.4, 0, 3.4, 3.4, 2.3 },
			},
		},
	},
	drums = {
		{ solid = { { 0, 0, 0, 6, 3, 3 } } },
		{ solid = { { 0, 0, 0, 3, 3, 4.5 } } },
		{ solid = { { -1.2, 0.6, 0, 3.2, 3.2, 4.2 }, { 2, 1, 0, 2.4, 2.4, 3.2 } } },
		{ solid = { { 0, 0, 0, 12, 12, 1 } } },
		{ solid = { { 0, 0, 0, 7, 7, 15 } } },
		{ solid = { { 0, 0, 0, 20, 20, 2 }, { 0, 0, 2, 12, 8, 14 } } },
	},
}
-- How near a scattered tree, bush or rock may come to each building's middle.
local ROOM: { [string]: number } = {
	house = 30,
	barn = 34,
	hatchery = 24,
	cellar = 34,
	brooder = 18,
	windmill = 24,
	lodge = 23,
	den = 12,
	armory = 18,
	drums = 15,
	banners = 15,
	fishing = 30,
}

-- How far each building reaches from its middle at its biggest look (half its widest diagonal).
local REACH: { [string]: number } = {}
for id in PLACE do
	REACH[id] = 0
	for look = 1, 6 do
		local a = StationAssets[`home_{id}_{look}`]
		if a then
			REACH[id] = math.max(REACH[id], math.sqrt(a.size[1] ^ 2 + a.size[3] ^ 2) / 2)
		end
	end
end

-- When the extras arrive: the sum of all upgrade levels (0 to 59 with the War Camp).
local PAVED, BENCHES, LANTERNS, ORCHARD, FLOWERS, FIELD, WELL, SHELTER, GARDEN, FIRE, HIVES, FLAGS =
	2, 4, 6, 8, 10, 12, 14, 16, 20, 22, 26, 30
-- Decor that stands at a fixed place (how far out, angle, how much room it takes): the scattered things keep off.
local FIXED = {
	{ 58, 100, 7 }, -- the well
	{ 66.5, 28.5, 14 }, -- the orchard
	{ 91, 299, 17 }, -- the field
	{ 82, 287.5, 9 }, -- the garden
	{ 92, 313.5, 11 }, -- the fire
	{ 97, 165.5, 8 }, -- the hives
	{ 98.5, 280, 9 }, -- World's teleport pad
}
local HUB_WAY = 270

-- Which look a building has at `level`: its own for every level, from a ruin at 0 (decision 0144).
local function lookOf(level: number): number
	return level + 1
end

-- The point `r` studs out at `deg` degrees, in a ranch frame's own numbers.
local function polar(r: number, deg: number): Vector3
	return V(math.cos(rad(deg)) * r, 0, math.sin(rad(deg)) * r)
end

-- How far apart two angles are, in degrees (0 to 180).
local function apart(a: number, b: number): number
	return math.abs((a - b + 180) % 360 - 180)
end

local function emitter(p: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = p
	return e
end

local function fade(from: number, to: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(1, to) })
end

-- A gabled roof over a w x d box; `top` is the middle of the box's top. The ridge runs along x.
local function roof(f: Instance, top: CFrame, w: number, d: number, rise: number)
	for _, side in { -1, 1 } do
		local half = Instance.new("WedgePart")
		half.Anchored, half.Size = true, V(w + 2, rise, d / 2 + 1)
		half.CFrame = top
			* CFrame.new(0, rise / 2, side * (d / 4 + 0.5))
			* CFrame.Angles(0, if side == 1 then math.pi else 0, 0)
		half.Color, half.Material = ROOF, M.Slate
		half.Parent = f
	end
end

-- Small things ---------------------------------------------------------------------------------------

-- A lamp post with a hanging lantern: the same one the buildings' models carry (stage.py `lantern`, its
-- default height), so every lamp round the middle of the ranch matches: a dark metal post on a round
-- foot, an arm, and a round glowing lantern with a cap and a base.
-- `toward`: where its arm reaches (a point; level with the foot), or +x.
local LAMP_METAL = Color3.fromRGB(40, 36, 48) -- stage.py's INK
local function lantern(f: Instance, base: Vector3, toward: Vector3?)
	local dir = if toward then ((toward - base) * V(1, 0, 1)).Unit else V(1, 0, 0)
	local h, top = 6, 0.5 + 6 -- the post's height above its foot, and the post's top
	pillar(f, base, 0.5, 0.5, LAMP_METAL, M.Metal)
	pillar(f, base + V(0, 0.5, 0), h, 0.18, LAMP_METAL, M.Metal)
	part(
		f,
		V(1.5, 0.16, 0.16),
		CFrame.lookAt(base + dir * 0.6 + V(0, top + 0.3, 0), base + dir * 2 + V(0, top + 0.3, 0))
			* CFrame.Angles(0, math.pi / 2, 0),
		LAMP_METAL,
		M.Metal
	)
	local at = base + dir * 1.2
	local light = pillar(f, at + V(0, top - 0.8, 0), 0.9, 0.42, WARM, M.Neon)
	pillar(f, at + V(0, top + 0.1, 0), 0.3, 0.56, LAMP_METAL, M.Metal)
	pillar(f, at + V(0, top - 0.9, 0), 0.12, 0.5, LAMP_METAL, M.Metal)
	glow(light, WARM, 16, 1.1)
end

local function hay(f: Instance, where: CFrame)
	part(f, V(4.2, 3, 3), where, HAY, M.Fabric)
	for _, x in { -1.2, 1.2 } do
		part(f, V(0.25, 3.1, 3.1), where * CFrame.new(x, 0, 0), WOOD_DARK, M.Fabric)
	end
end

local function bench(f: Instance, where: CFrame)
	part(f, V(6, 0.4, 1.8), where * CFrame.new(0, 1.6, 0), WOOD, M.Wood)
	part(f, V(6, 1.4, 0.3), where * CFrame.new(0, 2.6, 0.85), WOOD, M.Wood)
	for _, x in { -2.5, 2.5 } do
		part(f, V(0.4, 1.6, 1.6), where * CFrame.new(x, 0.8, 0), INK, M.Metal)
	end
end

local function pond(f: Instance, centre: Vector3, d: number, rng: Random)
	disc(f, centre + V(0, 0.3, 0), d + 2.6, 0.3, STONE, M.Slate)
	disc(f, centre + V(0, 0.45, 0), d, 0.25, WATER, M.Glass)
	for k = 1, 7 do
		local a = k / 7 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		rock(f, centre + V(math.cos(a), 0, math.sin(a)) * (d / 2 + 1.2), rng:NextNumber(1.6, 3), rng)
	end
	for _ = 1, 4 do
		local p = centre + V(rng:NextNumber(-d / 3, d / 3), 0.55, rng:NextNumber(-d / 3, d / 3))
		disc(f, p + V(0, 0.07, 0), 1.6, 0.1, Color3.fromRGB(70, 160, 80), M.SmoothPlastic) -- clear of the water's top
		ball(f, p + V(0.3, 0.22, 0), 0.5, BLOOM[1], M.SmoothPlastic)
	end
	for k = 1, 3 do -- reeds
		local a = k * 2.1
		local foot = centre + V(math.cos(a), 0, math.sin(a)) * (d / 2 - 0.6)
		pillar(f, foot + V(0, 0.3, 0), 3, 0.1, HEDGE, M.SmoothPlastic)
		pillar(f, foot + V(0, 2.9, 0), 0.9, 0.2, BARK, M.SmoothPlastic)
	end
end

-- A strip of path `w` wide and `l` long round `where` (its middle on the lawn, its length along z):
-- dirt on a new ranch, then grout with stone slabs on it, each a little different.
local function way(f: Instance, where: CFrame, w: number, l: number, paved: boolean, rng: Random)
	if not paved then
		part(f, V(w, 0.3, l), where * CFrame.new(0, 0.05, 0), DIRT, M.Sand)
		-- its edges (decision 0085): tufts of grass and a stone now and then, from their own seed so the
		-- ranch's scattered things fall where they did
		local edge = Random.new(math.floor(where.Position.X * 7 + where.Position.Z * 13))
		for z = -l / 2 + 2, l / 2 - 2, 5 do
			for _, side in { -1, 1 } do
				if edge:NextNumber() < 0.14 then -- a few: more read as a hedge down both sides (SHANNON)
					local at = where * CFrame.new(side * (w / 2 + 0.3), 0.5, z + edge:NextNumber(-1.5, 1.5))
					local tuft = HEDGE:Lerp(Color3.fromRGB(150, 196, 90), edge:NextNumber(0, 0.6))
					part(
						f,
						V(1.4, 0.9, 1.1) * edge:NextNumber(0.7, 1.2),
						at * CFrame.Angles(0, edge:NextNumber(0, 3), 0),
						tuft,
						M.Grass
					)
				elseif edge:NextNumber() < 0.25 then
					local at = where * CFrame.new(side * (w / 2 + 0.2), 0.3, z)
					part(f, V(0.9, 0.5, 0.7), at * CFrame.Angles(0.2, edge:NextNumber(0, 3), 0.1), STONE, M.Slate)
				end
			end
		end
		return
	end
	part(f, V(w, 0.3, l), where * CFrame.new(0, 0, 0), STONE, M.Slate)
	local nx, nz = math.max(1, math.round(w / 4.4)), math.max(1, math.round(l / 4.4))
	local sx, sz = w / nx, l / nz
	for ix = 1, nx do
		for iz = 1, nz do
			local slab = where * CFrame.new(-w / 2 + (ix - 0.5) * sx, 0.12, -l / 2 + (iz - 0.5) * sz)
			part(f, V(sx - 0.3, 0.2, sz - 0.3), slab, PATH:Lerp(STONE, rng:NextNumber(0, 0.4)), M.Slate)
		end
	end
end

local function well(f: Instance, where: CFrame)
	disc(f, where.Position + V(0, 2.2, 0), 5, 2.2, STONE, M.Cobblestone)
	disc(f, where.Position + V(0, 2.3, 0), 3.8, 0.3, INK, M.SmoothPlastic)
	for _, sx in { -1, 1 } do
		part(f, V(0.5, 5, 0.5), where * CFrame.new(sx * 2.2, 4.4, 0), WOOD_DARK, M.Wood)
	end
	roof(f, where * CFrame.new(0, 6.9, 0), 4.6, 3.4, 1.8)
	part(f, V(4.6, 0.3, 0.3), where * CFrame.new(0, 5.6, 0), WOOD_DARK, M.Wood)
	pillar(f, (where * CFrame.new(0, 3.6, 0)).Position, 1.2, 0.5, WOOD, M.WoodPlanks)
end

-- A prompt on `p` for the client to act on: the tag says what it opens.
local function prompt(p: BasePart, tag: string, action: string, object: string, i: number): ProximityPrompt
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText, pr.ObjectText = action, object
	pr.HoldDuration = 0.2
	pr.MaxActivationDistance = 12
	pr.RequiresLineOfSight = false
	pr.Style = Enum.ProximityPromptStyle.Custom -- the client draws a paper pill (STATION-162)
	pr:SetAttribute("Ranch", i)
	pr.Parent = p
	CollectionService:AddTag(pr, tag)
	return pr
end

-- The buildings ----------------------------------------------------------------------------------------

-- What the game keeps of each ranch's homestead for the eggs and the Titan: where the Hatchery's nests
-- are, the egg rack and how many it shows, where the Titan stands in its den.
type Home = {
	nests: { CFrame },
	rack: CFrame?,
	rackX: number,
	rackY: number,
	cols: number,
	rows: number,
	den: CFrame?,
	fish: CFrame?,
}
local homes: { [number]: Home } = {}

-- An unseen block where a building's model is solid (the models take no collisions): its middle (x, y)
-- and foot z, then its size, in the building's own numbers.
local function block(f: Instance, b: CFrame, x: number, y: number, z: number, sx: number, sy: number, sz: number): Part
	local p = part(f, V(sx, sz, sy), b * CFrame.new(x, z + sz / 2, -y), WHITE)
	p.Transparency, p.CastShadow, p.Name = 1, false, "Solid"
	return p
end

-- The Hatchery's nests: straw rings at the look's spots, the first `n` of them. Bought eggs wait in them until they
-- open.
local function nests(f: Instance, b: CFrame, spots: { { number } }, n: number, home: Home)
	for k = 1, math.min(n, #spots) do
		local s = spots[k]
		local c = b * CFrame.new(s[1], s[3] + 0.25, -s[2])
		disc(f, c.Position, 3.6, 0.5, HAY, M.Fabric)
		for j = 0, 7 do
			local a = j / 8 * math.pi * 2
			ball(f, c.Position + V(math.cos(a) * 1.7, 0, math.sin(a) * 1.7), 1, HAY:Lerp(WOOD, 0.25), M.Fabric)
		end
		table.insert(home.nests, c * CFrame.Angles(0, math.pi, 0)) -- an egg in it faces the middle
	end
end

-- The egg storage (decision 0091) is part of the Egg Storage's model (scenes/ranch_tiers.py `trays`): stepped straw
-- trays, `cols` eggs a row RACK_COL apart, row j RACK_ROW deeper and RACK_RISE higher, its top RACK_TOP + j * RACK_RISE
-- up. Change these with ranch_tiers.py's.
local RACK_COL, RACK_ROW, RACK_RISE, RACK_TOP = 1.9, 1.7, 0.9, 1.2

-- Where stored egg `k` stands, from the building's frame: on its tray, turned to the middle.
local function rackSpot(home: Home, k: number): CFrame
	local i, j = (k - 1) % home.cols, (k - 1) // home.cols
	local x = home.rackX - (home.cols - 1) * RACK_COL / 2 + i * RACK_COL
	return CFrame.new(x, RACK_TOP + j * RACK_RISE + 0.05, -(home.rackY + j * RACK_ROW)) * CFrame.Angles(0, math.pi, 0)
end

-- The egg storage's trays: where their eggs go (home.rack), the prompt to choose one to hatch, a block over them.
local function eggRack(f: Instance, b: CFrame, home: Home, i: number)
	local w, d = home.cols * RACK_COL + 1, home.rows * RACK_ROW
	local tall = RACK_TOP + (home.rows - 1) * RACK_RISE
	local y = home.rackY + d / 2 - RACK_ROW / 2
	local trays = part(f, V(w, tall, d), b * CFrame.new(home.rackX, tall / 2, -y), WHITE)
	trays.Transparency, trays.CastShadow, trays.Name = 1, false, "Solid"
	local front = part(f, V(w, 4, 1), b * CFrame.new(home.rackX, 2, -(home.rackY - 1.6)), WHITE) -- carries the prompt
	front.Transparency, front.CanCollide, front.CastShadow, front.Name = 1, false, false, "EggStorage"
	prompt(front, "EggStorage", "Choose an egg to hatch", "Egg Storage", i)
	home.rack = b
end

-- The Windmill's sails, which its model leaves out: they turn on a motor. `spec` is the look's { in front, high,
-- span, arms, look }: patched cloth, plain cloth, big cloth, striped cloth with brass tips, gold.
local SAIL_LOOKS = {
	{ Color3.fromRGB(226, 208, 170), WOOD_DARK },
	{ Color3.fromRGB(244, 236, 218), WOOD_DARK },
	{ Color3.fromRGB(246, 240, 224), WOOD_DARK },
	{ Color3.fromRGB(244, 230, 206), Color3.fromRGB(206, 158, 66) },
	{ Color3.fromRGB(252, 236, 190), GOLD },
}
local function sails(f: Instance, b: CFrame, spec: { number })
	local ahead, high, span, arms = spec[1], spec[2], spec[3], spec[4]
	local cloth, frame = SAIL_LOOKS[spec[5]][1], SAIL_LOOKS[spec[5]][2]
	local front = b * CFrame.Angles(0, math.pi, 0) -- its -z is towards the middle, like the model's front
	local axle = part(f, V(1.2, 1.2, 1.6), front * CFrame.new(0, high, -ahead + 0.8), INK, M.Metal)
	local hub = part(f, V(1.9, 1.9, 0.8), front * CFrame.new(0, high, -ahead - 0.6), frame, M.Wood)
	hub.Anchored, hub.CanCollide, hub.Name = false, false, "Sails"
	local len = span / 2
	local wide = if arms <= 4 then 2.6 else 2.0
	for k = 0, arms - 1 do
		local arm = hub.CFrame * CFrame.Angles(0, 0, k * math.pi * 2 / arms + 0.35)
		local pieces = {
			part(f, V(0.4, len, 0.45), arm * CFrame.new(0, len / 2, 0), frame, M.Wood),
			part(f, V(wide, len * 0.74, 0.2), arm * CFrame.new(wide / 2 + 0.25, len * 0.6, 0), cloth, M.Fabric),
			part(f, V(0.22, len * 0.74, 0.3), arm * CFrame.new(wide + 0.3, len * 0.6, 0), frame, M.Wood),
		}
		if spec[5] == 4 then -- a stripe down the middle of each sail
			table.insert(
				pieces,
				part(
					f,
					V(wide * 0.3, len * 0.74, 0.24),
					arm * CFrame.new(wide / 2 + 0.25, len * 0.6, 0),
					Color3.fromRGB(214, 140, 80),
					M.Fabric
				)
			)
		end
		if spec[5] >= 4 then -- a brass or gold tip
			table.insert(pieces, part(f, V(1, 1, 1), arm * CFrame.new(0, len + 0.3, 0), frame, M.Metal))
		end
		if spec[5] == 1 then -- a patch
			table.insert(
				pieces,
				part(
					f,
					V(1, 1.2, 0.24),
					arm * CFrame.new(wide * 0.6, len * 0.5, 0),
					Color3.fromRGB(196, 170, 120),
					M.Fabric
				)
			)
		end
		for _, piece in pieces do
			piece.Anchored, piece.CanCollide, piece.Massless = false, false, true
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = hub, piece
			weld.Parent = piece
		end
	end
	if spec[5] == 5 then -- a sun at the hub
		local sun = part(f, V(2.6, 2.6, 0.6), hub.CFrame * CFrame.new(0, 0, -0.5), GOLD, M.Metal)
		sun.Shape, sun.Anchored, sun.CanCollide, sun.Massless = Enum.PartType.Cylinder, false, false, true
		sun.CFrame = hub.CFrame * CFrame.new(0, 0, -0.5) * CFrame.Angles(0, math.pi / 2, 0)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = hub, sun
		weld.Parent = sun
	end
	-- a hinge turns about its attachments' x axis: point that along the axle
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.CFrame = CFrame.new(0, 0, -1.4) * CFrame.Angles(0, rad(-90), 0)
	a1.CFrame = CFrame.Angles(0, rad(-90), 0)
	a0.Parent, a1.Parent = axle, hub
	local hinge = Instance.new("HingeConstraint")
	hinge.Attachment0, hinge.Attachment1 = a0, a1
	hinge.ActuatorType = Enum.ActuatorType.Motor
	hinge.AngularVelocity, hinge.MotorMaxTorque = 0.5 + 0.12 * spec[5], math.huge
	hinge.Parent = axle
end

-- Glass a model leaves out (decision 0144): see-through panes over the nests and trays.
local GLASS = Color3.fromRGB(214, 238, 255)
local function glassOf(f: Instance, b: CFrame, g: { any })
	local p: Part
	if g[1] == "dome" then -- the top half of a ball: a ball sunk into its own foot ring
		p = part(f, V(g[5] * 2, g[5] * 2 * g[6], g[5] * 2), b * CFrame.new(g[2], g[4], -g[3]), GLASS, M.Glass)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	elseif g[1] == "cyl" then
		p = part(
			f,
			V(g[6], g[5] * 2, g[5] * 2),
			b * CFrame.new(g[2], g[4] + g[6] / 2, -g[3]) * CFrame.Angles(0, 0, math.pi / 2),
			GLASS,
			M.Glass
		)
		p.Shape = Enum.PartType.Cylinder
	else
		p = part(
			f,
			V(g[5], g[7], g[6]),
			b * CFrame.new(g[2], g[4] + g[7] / 2, -g[3]) * CFrame.Angles(rad(g[8] or 0), 0, 0),
			GLASS,
			M.Glass
		)
	end
	p.Transparency, p.CanCollide, p.CanQuery, p.CastShadow, p.Name = 0.72, false, false, false, "Glass"
end

-- Smoke from a chimney (decision 0144).
local function smokeOf(f: Instance, at: CFrame)
	local p = part(f, V(1, 0.4, 1), at, WHITE)
	p.Transparency, p.CanCollide, p.CanQuery, p.CastShadow, p.Name = 1, false, false, false, "Smoke"
	emitter(p, {
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(236, 232, 228)),
		Transparency = fade(0.35, 1),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 4.5) }),
		Lifetime = NumberRange.new(3, 4.5),
		Rate = 3,
		Speed = NumberRange.new(1.5, 2.5),
		SpreadAngle = Vector2.new(12, 12),
		Acceleration = V(0.6, 0.4, 0),
		RotSpeed = NumberRange.new(-20, 20),
	})
end

-- Stands building `id` in its look for `level` at its place: its model, the unseen blocks where it is
-- solid, and what the game adds to it (the door's prompt, nests, the egg rack, sails).
local function building(f: Instance, cf: CFrame, id: string, level: number, home: Home, i: number)
	local at = polar(PLACE[id][1], PLACE[id][2])
	local middle = cf * (at + V(0, LAWN + (PLACE[id][3] or 0) - 0.1, 0))
	local b = CFrame.lookAt(middle, middle + cf:VectorToWorldSpace(at)) -- its back to the outside
	local look = lookOf(level)
	-- its model has to load: it must not hold the rebuild up, or a second rebuild would start beside this one
	task.spawn(Creatures.still, `home_{id}_{look}`, b * CFrame.Angles(0, math.pi, 0), 1, f)
	local spec = LOOKS[id][look]
	for _, s in spec.solid or {} do
		block(f, b, s[1], s[2], s[3], s[4], s[5], s[6])
	end
	for _, g in spec.glass or {} do
		glassOf(f, b, g)
	end
	for _, s in spec.smoke or {} do
		smokeOf(f, b * CFrame.new(s[1], s[3], -s[2]))
	end
	if spec.door then -- the Ranch House's door opens the ranch menu
		local x, y, sill = spec.door[1], spec.door[2], spec.door[3]
		local door = part(f, V(4.4, 7, 0.6), b * CFrame.new(x, sill + 3.5, -y + 0.3), WHITE)
		door.Transparency, door.CanCollide, door.CastShadow, door.Name = 1, false, false, "Door"
		prompt(door, "RanchMenu", "Open", "Ranch menu", i)
	end
	if spec.nests and spec.floor then
		local s = spec.floor
		local floor = block(f, b, s[1], s[2], s[3], s[4], s[5], s[6])
		floor.Name = "Nest"
		floor:SetAttribute("Ranch", i)
		CollectionService:AddTag(floor, "RanchNest")
		local u = StationConfig.upgrade(id) :: StationConfig.Upgrade
		nests(f, b, spec.nests, if level > 0 then u.levels[level].value else u.base, home)
	end
	if spec.rack then
		home.rackX, home.rackY, home.cols, home.rows = spec.rack[1], spec.rack[2], spec.rack[3], spec.rack[4]
		eggRack(f, b, home, i)
	end
	if spec.sails then
		sails(f, b, spec.sails)
	end
	if spec.till then
		-- the till: what the mill holds is collected here. The owner's client writes the sum on its board (a prompt
		-- tagged "Mill"). From the fourth look it is the mill's own chest of coins, so only its board stands.
		local till = b * CFrame.new(spec.till[1], 0.1, -spec.till[2])
		if spec.till[3] == 1 then
			part(f, V(3.4, 2.4, 2.4), till * CFrame.new(0, 1.2, 0), WOOD_DARK, M.WoodPlanks)
			part(f, V(3.7, 0.4, 2.7), till * CFrame.new(0, 2.6, 0), WOOD, M.Wood)
			for k, o in { V(-0.8, 3.1, 0.2), V(0.5, 3.1, -0.3), V(0, 3.6, 0.1) } do
				ball(f, (till * CFrame.new(o)).Position, 1.1 - k * 0.1, GOLD, M.Metal)
			end
		end
		for _, sx in { -1, 1 } do
			part(f, V(0.4, 6.4, 0.4), till * CFrame.new(sx * 2.9, 3.2, -1.6), WOOD_DARK, M.Wood)
		end
		local board = part(f, V(7, 1.8, 0.4), till * CFrame.new(0, 5.6, -1.6), INK, M.SmoothPlastic)
		board.Name = "Till"
		Props.label(board, "Windmill", GOLD, 0.3)
		prompt(board, "Mill", "Collect", "Windmill", i)
	end
	if spec.fish then -- the end of the Fishing Hole's jetty: its prompt, looking out over the pond (decision 0159)
		local spot = part(f, V(4, 5, 4), b * CFrame.new(0, 0.6 + 2.5, -spec.fish), WHITE)
		spot.Transparency, spot.CanCollide, spot.CanQuery, spot.CastShadow, spot.Name =
			1, false, false, false, "FishSpot"
		spot:SetAttribute("Water", (cf * V(0, ValleyMap.POND.water, 0)).Y) -- where the bobber floats
		prompt(spot, "Fishing", "Fish", "Fishing Hole", i)
		home.fish = spot.CFrame
	end
	if id == "den" and level > 0 then -- where the Titan sleeps, looking out of its hall (the ruin is shut)
		local stand = cf:ToObjectSpace(b * CFrame.new(0, 0, -(ValleyMap.DEN.back - ValleyMap.DEN.face) * 0.55)).Position
			* V(1, 0, 1)
		home.den = CFrame.lookAt(cf * (stand + V(0, LAWN + 0.45, 0)), cf * V(0, LAWN + 0.45, 0))
	end
end

-- The end of ranch `i`'s Fishing Hole jetty, looking out over the pond: where its owner fishes from.
function Ranch.fishSpot(i: number): CFrame?
	return homes[i] and homes[i].fish
end

-- Where ranch `i`'s Titan stands in its den, looking out of it; nil while the den is not built.
function Ranch.den(i: number): CFrame?
	return homes[i] and homes[i].den
end

-- A spot in ranch `i`'s meadow for one of the herd to walk to: clear of the pond and the tree.
function Ranch.somewhere(i: number, rng: Random): Vector3
	for _ = 1, 20 do
		local p = polar(MEADOW * math.sqrt(rng:NextNumber(0.02, 0.8)), rng:NextNumber(0, 360))
		if (p - V(-10, 0, 6)).Magnitude > 11.5 and (p - V(12, 0, -7)).Magnitude > 5 then
			return World.ranchFrame(i) * (p + V(0, LAWN + 0.05, 0))
		end
	end
	return World.ranchFrame(i) * V(0, LAWN + 0.05, -18)
end

-- Show ranch `i`'s eggs: `eggs` is the profile's list, oldest first, each with `due`: when it can be
-- opened. Hatching eggs sit in the hatchery's nests, each with a prompt tagged "Egg" (attributes Ranch,
-- Index = its place in the list, Due); the client changes the prompt's words and turns the sparkles on
-- when the egg is ready (the prompt itself stays on: the server would refuse one it thinks is off).
-- Stored eggs sit on the rack.
-- `places`: the nest of each hatching egg, in their order (StationsServer keeps an egg in its nest until it opens).
function Ranch.eggs(i: number, eggs: { { egg: string, since: number?, due: number? } }, places: { number }?)
	local plot = World.root():FindFirstChild(`Ranch{i}`, true)
	local home = homes[i]
	if plot == nil or home == nil then
		return
	end
	local old = plot:FindFirstChild("Eggs")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Eggs"
	local rng = Random.new(7)
	local nest, shelf = 0, 0
	for k, e in eggs do
		-- every kind stands (QA sweep, WLD-3): eggModel has a model for each (StationAssets.spec) and a plain shell
		-- without one, so no kind is left without its prompt
		local egg = StationConfig.egg(e.egg)
		if egg and e.since then
			nest += 1
			local spot = home.nests[if places and places[nest] then places[nest] else nest]
			if spot then
				local shell = kit.eggModel(f, spot, 3, e.egg, rng)
				glow(shell, WARM, 8, 0.5)
				local open = prompt(shell, "Egg", "Hatching", egg.name, i)
				open:SetAttribute("Index", k)
				open:SetAttribute("Due", e.due or e.since + egg.hatch)
				emitter(shell, {
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Color = ColorSequence.new(GOLD),
					LightEmission = 0.8,
					Transparency = fade(0, 1),
					Size = fade(0.5, 0),
					Lifetime = NumberRange.new(0.8, 1.4),
					Rate = 10,
					Speed = NumberRange.new(2, 4),
					SpreadAngle = Vector2.new(60, 60),
					Enabled = false,
				})
			end
		elseif egg and home.rack then
			shelf += 1
			if shelf <= home.cols * home.rows then
				kit.eggModel(f, home.rack * rackSpot(home, shelf), 1.5, e.egg, rng) -- with its crown it still fits a shelf
			end
		end
	end
	f.Parent = plot
end

-- Up to `n` free spots on the lawn outside the ring path: always the same ones in the same order for a
-- seed, so a higher level only adds to what was there. They keep `margin` clear of every way, building,
-- plot and piece of fixed decor.
local function scatter(seed: number, n: number, margin: number): { Vector3 }
	local rng, out = Random.new(seed), {}
	local ways = { HUB_WAY, MARKET[2] } -- and the way to the stall
	for _, deg in ValleyMap.EXITS do
		table.insert(ways, deg)
	end
	for _, where in PLACE do -- and the path to the door of every building on the homestead
		if where[1] < HOME then
			table.insert(ways, where[2])
		end
	end
	for _ = 1, 900 do
		if #out >= n then
			break
		end
		local r, a = rng:NextNumber(RING1 + 6, HOME - 8), rng:NextNumber(0, 360)
		local p = polar(r, a)
		local free = true
		for _, w in ways do
			free = free and math.sin(rad(math.min(apart(a, w), 90))) * r > 8 + margin
		end
		for id, where in PLACE do
			free = free and (p - polar(where[1], where[2])).Magnitude > math.max(ROOM[id], REACH[id]) + margin
		end
		free = free and (p - polar(MARKET[1], MARKET[2])).Magnitude > 16 + margin
		for _, d in FIXED do
			free = free and (p - polar(d[1], d[2])).Magnitude > d[3] + margin
		end
		if free then
			table.insert(out, p)
		end
	end
	return out
end

-- Build ranch `i` for these upgrade levels (missing = 0), replacing what stood there.
function Ranch.render(i: number, levels: { [string]: number })
	local plot = World.root():FindFirstChild(`Ranch{i}`, true)
	if plot == nil then
		return
	end
	for _, old in plot:GetChildren() do -- nothing below may wait: the old ranch goes and the new one stands at once
		if old.Name == "Built" then
			old:Destroy()
		end
	end
	local f = Instance.new("Folder")
	f.Name = "Built"
	local cf = World.ranchFrame(i)
	local rng = Random.new(40 + i)
	local total = 0
	for _, u in StationConfig.UPGRADES do
		total += levels[u.id] or 0
	end
	local home: Home = { nests = {}, rackX = 0, rackY = 0, cols = 4, rows = 3 }
	homes[i] = home
	-- a place on the lawn: a point, and a frame there looking out from the middle (or turned from that)
	local function spot(r: number, deg: number): Vector3
		return cf * (polar(r, deg) + V(0, LAWN, 0))
	end
	local function out(r: number, deg: number, turn: number?): CFrame
		local p = polar(r, deg) + V(0, LAWN, 0)
		return CFrame.lookAt(cf * p, cf * (p + polar(1, deg))) * CFrame.Angles(0, rad(turn or 0), 0)
	end
	plot:SetAttribute("HabitatTier", math.clamp(math.floor(total / 12), 0, 3))
	local paved = total >= PAVED

	-- the herd's meadow: leafy grass inside a low kerb with a gap at every way, a pond, a shade tree, a
	-- trough and hay. The ring path lies round it.
	for k = 0, 29 do -- the ring path, in thirty pieces; the meadow inside it is the valley's own grass
		-- neighbours overlap at their ends: every other piece a hair higher, so the overlaps do not flicker
		local piece = out((RING0 + RING1) / 2, k * 12) * CFrame.new(0, 0.08 + (k % 2) * 0.03, 0)
		local colour = if paved then PATH:Lerp(STONE, rng:NextNumber(0, 0.35)) else DIRT
		part(f, V(RING1 * rad(12) + 0.3, 0.24, RING1 - RING0), piece, colour, if paved then M.Cobblestone else M.Sand)
	end
	-- the team's pen (decision 0080): a rail fence round the meadow, its one gate towards the road in,
	-- under a "Your Team" board; only the team walks in it (StationsServer's herd)
	local ways = { HUB_WAY } -- where each path leaves (the rim's bushes keep off them)
	for _, deg in ValleyMap.EXITS do
		table.insert(ways, deg)
	end
	local FENCE, GATE_GAP, STEP = MEADOW + 1, 9, 8
	local function shut(deg: number): boolean
		return math.abs((deg - HUB_WAY + 180) % 360 - 180) >= GATE_GAP
	end
	for deg = 0, 359, STEP do
		if shut(deg) then
			part(f, V(0.6, 4.6, 0.6), out(FENCE, deg) * CFrame.new(0, 2.3, 0), WOOD_DARK, M.Wood)
			if shut(deg + STEP) then
				local len = rad(STEP) * FENCE + 0.3
				for _, y in { 1.7, 3.5 } do
					part(f, V(len, 0.45, 0.3), out(FENCE, deg + STEP / 2) * CFrame.new(0, y, 0), RAIL, M.WoodPlanks)
				end
			end
		end
	end
	local gate = out(FENCE, HUB_WAY)
	for _, x in { -6.4, 6.4 } do
		part(f, V(1.1, 9.4, 1.1), gate * CFrame.new(x, 4.7, 0), WOOD_DARK, M.Wood)
		lantern(f, (gate * CFrame.new(x * 1.35, 0, -1.4)).Position)
	end
	part(f, V(14.4, 0.9, 0.9), gate * CFrame.new(0, 9.2, 0), WOOD_DARK, M.Wood)
	Props.label(
		part(f, V(11.4, 2.6, 0.5), gate * CFrame.new(0, 7.3, -0.5), WOOD, M.WoodPlanks),
		"Your Team",
		WHITE,
		0.4
	)
	for _, at in { spot(17, 205), spot(22, 300), spot(20, 240) } do -- a bed of straw for each of the three
		disc(f, at + V(0, 0.12, 0), 3.2, 0.3, HAY, M.Fabric) -- its top clear of the grass, which would flicker through it
	end
	pond(f, spot(11.7, 149), 16, rng)
	kit.tree(f, spot(13.9, -30), rng, 2.1)
	local trough = out(19, 71.6, 104)
	part(f, V(8, 2, 3), trough * CFrame.new(0, 1.1, 0), WOOD, M.Wood)
	part(f, V(7.2, 0.3, 2.2), trough * CFrame.new(0, 2.05, 0), WATER, M.Glass)
	-- a stack of three bales: two side by side, a little apart, and one lying on them (not in them)
	for k, o in { V(-2.3, 1.5, 0.2), V(2.3, 1.5, -0.3), V(0, 4.55, 0) } do
		hay(f, out(28, 178, 20) * CFrame.new(o) * CFrame.Angles(0, rad((k - 2) * 4), 0))
	end
	rock(f, spot(24, 20), 2.6, rng)
	rock(f, spot(26, 250), 2.2, rng)
	if total >= SHELTER then -- an open shelter in the meadow
		local shelter = out(25.8, 215.5, 35)
		for _, x in { -5, 5 } do
			for _, z in { -3.6, 3.6 } do
				part(f, V(0.7, 6.6, 0.7), shelter * CFrame.new(x, 3.3, z), WOOD_DARK, M.Wood)
			end
		end
		roof(f, shelter * CFrame.new(0, 6.6, 0), 11, 8, 2.6)
		part(f, V(8, 0.3, 5.4), shelter * CFrame.new(0, 0.25, 0), HAY, M.Fabric)
	end

	-- the paths: the road in from the hub, a way out to each training ground, a short one to every
	-- building's door. Dirt at first, then paved.
	local function strip(deg: number, r0: number, r1: number, w: number)
		way(f, out((r0 + r1) / 2, deg) * CFrame.new(0, 0.1, 0), w, r1 - r0, paved, rng)
	end
	strip(HUB_WAY, RING1 - 0.5, World.RANCH_GATE + 22, 10)
	for _, deg in ValleyMap.EXITS do
		strip(deg, RING1 - 0.5, HOME - 2, 9)
	end
	for id, where in PLACE do
		if where[1] < HOME then -- (a path out on the map is the land's own: ValleyMap.LINKS)
			strip(where[2], RING1 - 0.5, where[1] - ROOM[id] * 0.36, 6)
		end
	end
	strip(MARKET[2], RING1 - 0.5, MARKET[1] - 5, 6)

	-- the eleven buildings, each in its look for its level
	for id in PLACE do
		building(f, cf, id, levels[id] or 0, home, i)
	end

	-- the egg vendor, by the way in (STATION-130): the stall's model (stall_eggs, its eggs on the counter), and
	-- an unseen counter that is solid and carries the vendor's prompt. The gear vendor waits until there is gear.
	local market = out(MARKET[1], MARKET[2], 180) -- the counter to the middle
	local stand = market * CFrame.new(0, -LAWN, 0)
	task.spawn(Creatures.still, "stall_eggs", stand, STALL, f) -- its front (Blender -Y) to the middle
	local counter = part(f, V(20 * STALL / 0.65, 5, 4), stand * CFrame.new(0, 2.5, -2.2), WHITE)
	counter.Transparency, counter.CastShadow, counter.Name = 1, false, "Solid"
	prompt(counter, "Vendor", "Talk", "Egg Vendor", i):SetAttribute("Kind", "eggs")

	-- the training areas, each on its ground in the valley, as far on as the Training Grounds
	Areas.build(f, i, levels.grounds or 0)

	-- the rim of the lawn, the same at every level: bushes and rocks, none across a way, and two trees
	-- where each way leaves
	local wild = Random.new(900 + i)
	for a = 0, 352, 8 do
		local clear = true
		for _, w in ways do
			clear = clear and apart(a, w) > 9
		end
		for id, where in PLACE do -- nor in a building, at its biggest look (a bush lands up to 4 studs off)
			clear = clear and (polar(HOME - 3, a) - polar(where[1], where[2])).Magnitude > REACH[id] + 6
		end
		if clear then
			local where = spot(HOME - 3 + wild:NextNumber(-3, 1), a + wild:NextNumber(-2, 2))
			if wild:NextNumber() < 0.7 then
				bush(f, where, wild:NextNumber(1.2, 1.9), wild)
			else
				rock(f, where, wild:NextNumber(2, 3.6), wild)
			end
		end
	end
	for _, w in ways do
		if w ~= HUB_WAY then
			for _, side in { -1, 1 } do
				local where = cf * (polar(HOME - 5, w) + polar(13 * side, w + 90) + V(0, LAWN, 0))
				if w > 100 and w < 220 then
					pine(f, where, 1.5, wild)
				else
					kit.tree(f, where, wild, 1.2)
				end
			end
		end
	end
	for k = 0, 2 do -- an avenue up the road from the hub
		for _, side in { -1, 1 } do
			kit.tree(f, cf * (polar(58 + k * 13, HUB_WAY) + polar(13 * side, HUB_WAY + 90) + V(0, LAWN, 0)), wild, 1.1)
		end
	end

	-- growing things between the buildings: more with every level, and what is there stays where it is
	for k, p in scatter(100 + i, 3 + total // 3, 5) do
		if k % 2 == 0 then
			pine(f, cf * (p + V(0, LAWN, 0)), rng:NextNumber(0.9, 1.25), rng)
		else
			kit.tree(f, cf * (p + V(0, LAWN, 0)), rng, rng:NextNumber(0.75, 1))
		end
	end
	for _, p in scatter(200 + i, 5 + total // 2, 2) do
		bush(f, cf * (p + V(0, LAWN, 0)), rng:NextNumber(0.8, 1.2), rng)
	end
	for _, p in scatter(300 + i, 3 + total // 4, 2) do
		rock(f, cf * (p + V(0, LAWN, 0)), rng:NextNumber(1.6, 3), rng)
	end

	-- the extras that come with the ranch's total level
	local benches = if total >= BENCHES
		then (if total >= LANTERNS then { 0, 74, 131, 170, 222, 310 } else { 74, 310 })
		else {}
	for _, a in benches do
		bench(f, out(RING1 + 3, a, 180))
	end
	if total >= LANTERNS then
		-- twelve lamps evenly round the ring path's outer edge, their arms over the path; one that would
		-- stand on a path or a bench steps along the ring to the nearest clear spot (decision 0091)
		local LAMP_R = RING1 + 1.4
		local busy: { { number } } = { { HUB_WAY, 10 } } -- (angle, width) of everything at the ring's edge
		for _, deg in ValleyMap.EXITS do
			table.insert(busy, { deg, 9 })
		end
		for _, where in PLACE do
			table.insert(busy, { where[2], 6 })
		end
		table.insert(busy, { MARKET[2], 6 })
		for _, a in benches do
			table.insert(busy, { a, 6.5 })
		end
		local function clear(deg: number): boolean
			for _, b in busy do
				local gap = math.abs((deg - b[1] + 180) % 360 - 180) * math.pi / 180 * LAMP_R -- studs along the ring
				if gap < b[2] / 2 + 2.5 then
					return false
				end
			end
			return true
		end
		for k = 0, 11 do
			local want = k * 30 + 15
			for step = 0, 14 do -- 0, +1, -1, +2, -2... degrees
				local deg = want + (if step % 2 == 0 then step // 2 else -(step + 1) // 2)
				if clear(deg) then
					lantern(f, spot(LAMP_R, deg), spot(RING0, deg))
					break
				end
			end
		end
	end
	if total >= ORCHARD then -- on the lawn between the Brooder's and the Egg Storage's paths
		for k = 0, 7 do
			local where = spot(56 + (k // 2) * 7, 24 + (k % 2) * 9)
			kit.tree(f, where, rng, 0.8)
			ball(f, where + V(1.6, 6.4, -1), 0.9, Color3.fromRGB(226, 60, 50), M.SmoothPlastic)
		end
	end
	if total >= FLOWERS then
		for _, p in scatter(400 + i, 3 + total // 3, 1) do
			kit.flowers(f, cf * (p + V(0, LAWN, 0)), rng, 8, 2.2)
		end
		for _ = 1, 6 do
			kit.flowers(f, spot(rng:NextNumber(8, 30), rng:NextNumber(0, 360)), rng, 7, 2)
		end
	end
	if total >= FIELD then -- behind the market
		for row = 0, 3 do
			local a = 295.5 + row * 2.4
			part(f, V(2, 0.3, 28), out(90, a) * CFrame.new(0, 0.1, 0), DIRT, M.Ground)
			for k = 0, 5 do
				local green = if row % 2 == 0 then Color3.fromRGB(232, 140, 50) else Color3.fromRGB(110, 180, 80)
				ball(f, spot(78 + k * 4.8, a) + V(0, 0.7, 0), 1.7, green, M.SmoothPlastic)
			end
		end
		local scare = spot(106, 299)
		pillar(f, scare, 7, 0.25, WOOD_DARK, M.Wood)
		part(f, V(6, 0.4, 0.4), out(106, 299) * CFrame.new(0, 5, 0), WOOD_DARK, M.Wood)
		ball(f, scare + V(0, 7.6, 0), 1.8, HAY, M.Fabric)
	end
	if total >= WELL then
		well(f, out(58, 100) * CFrame.new(0, -LAWN, 0))
	end
	if total >= GARDEN then -- between the road and the field
		local bed = spot(82, 287.5)
		disc(f, bed + V(0, 0.5, 0), 13, 0.5, DIRT, M.Ground)
		for k = 0, 6 do
			local where = bed + polar(if k == 0 then 0 else 4, k * 60) + V(0, 0.5, 0)
			kit.flowers(f, where, rng, 9, 1.7)
		end
		pillar(f, bed + V(0, 0.5, 0), 3, 0.5, STONE, M.Marble)
		disc(f, bed + V(0, 3.9, 0), 2.6, 0.4, STONE, M.Marble)
	end
	if total >= FIRE then -- a fire to sit round, between the field and the pool's path
		local fire = spot(92, 313.5)
		disc(f, fire + V(0, 0.4, 0), 7.2, 0.4, STONE, M.Cobblestone)
		local flame = ball(f, fire + V(0, 1.6, 0), 2.6, Color3.fromRGB(255, 150, 60), M.Neon)
		glow(flame, Color3.fromRGB(255, 170, 80), 22, 1.4)
		emitter(flame, {
			Texture = "rbxasset://textures/particles/fire_main.dds",
			Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 90, 40)),
			LightEmission = 0.7,
			Transparency = fade(0.2, 1),
			Size = fade(2.4, 0.4),
			Lifetime = NumberRange.new(0.6, 1),
			Rate = 14,
			Speed = NumberRange.new(3, 5),
			SpreadAngle = Vector2.new(12, 12),
			EmissionDirection = Enum.NormalId.Top,
		})
		for k = 0, 4 do
			local log = CFrame.lookAt(fire + polar(7.4, k * 72 + 20), fire)
			part(f, V(4.6, 1.2, 1.3), log * CFrame.new(0, 0.6, 0), BARK, M.Wood)
		end
	end
	if total >= HIVES then
		for k = 0, 2 do
			local hive = out(92 + k * 5, 165.5)
			part(f, V(2.6, 0.5, 2.6), hive * CFrame.new(0, 0.25, 0), WOOD_DARK, M.Wood)
			part(f, V(2.2, 2.6, 2.2), hive * CFrame.new(0, 1.8, 0), Color3.fromRGB(240, 210, 110), M.WoodPlanks)
			part(f, V(3, 0.5, 3), hive * CFrame.new(0, 3.35, 0), WOOD, M.Wood)
		end
	end
	if total >= FLAGS then -- flags either side of the way in, and a gold emblem over it
		for _, sx in { -1, 1 } do
			local pole = cf * V(sx * 12, 0, -World.RANCH_GATE + 3)
			pillar(f, pole, 15, 0.22, WHITE, M.Metal)
			part(
				f,
				V(4.4, 2.6, 0.2),
				cf * CFrame.new(sx * 12 + 2.4, 13.4, -World.RANCH_GATE + 3),
				BANNER,
				M.SmoothPlastic
			)
		end
		local emblem = ball(f, cf * V(0, 15.4, -World.RANCH_GATE), 2.6, GOLD, M.Neon)
		glow(emblem, GOLD, 16, 1)
	end

	f.Parent = plot
	-- The sails are the ranch's one loose assembly, so Roblox would hand their physics to the nearest player: the
	-- server keeps it (QA sweep, WLD-6). Only a part in the Workspace can be told so.
	local hub = f:FindFirstChild("Sails")
	if hub then
		(hub :: BasePart):SetNetworkOwner(nil)
	end
end

return Ranch
