--!strict
-- The Ranch window (the RanchGifts board): every building on one page, each with its picture.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationProgress = require(Shared:WaitForChild("StationProgress"))
local RumbleRules = require(Shared:WaitForChild("RumbleRules"))
local FishingRules = require(Shared:WaitForChild("FishingRules"))
local Format = require(ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Format"))
local Style = require(script.Parent:WaitForChild("Style"))
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local C = App.C
local Hud = App.Hud
local send = App.send
local redraw = App.redraw
local ranch = App.ranch

-- Ranch: upgrades in four groups, each with a picture of its building (decision 0091; the War Camp has none yet)

local GROUPS = {
	{ id = "animals", name = "Animals", upgrades = { "house", "barn", "grounds" } },
	{ id = "eggs", name = "Eggs", upgrades = { "hatchery", "cellar", "brooder" } },
	{ id = "earnings", name = "Earnings", upgrades = { "windmill", "lodge", "den", "fishing" } },
	{ id = "war", name = "War Camp", upgrades = { "armory", "banners", "drums" } },
}

-- Pictures of the buildings (decisions 0091, 0144): each building's looks, and the Training Grounds (the Speed Track)
-- at each level. Renders of the game's models (tools/blender/stations), uploaded as images.
local PICTURES: { [string]: { string } } = {
	house = { "131209206105184", "98908229548394", "96352229555440", "101224396802916", "128585285710282" },
	barn = {
		"80755333696916",
		"120442867114061",
		"72497960300375",
		"140421822943124",
		"133773628172132",
		"90271674140891",
	},
	hatchery = {
		"93348053929415",
		"112306310576186",
		"88750630247738",
		"136054546356299",
		"129450067544923",
		"80131764462898",
	},
	cellar = {
		"137897895043680",
		"136220757187655",
		"127085243463287",
		"106736567696121",
		"119616952470255",
		"121147305853413",
	},
	brooder = {
		"111726312829057",
		"71446631837905",
		"77138326522583",
		"87595711019104",
		"92703456012110",
		"127135395678867",
	},
	windmill = {
		"116522901867282",
		"133662973752789",
		"94135659248906",
		"128713674885090",
		"109742989547680",
		"97826433241199",
	},
	lodge = {
		"92933058644762",
		"86400276262414",
		"112017338026309",
		"93453224921818",
		"87635189864672",
		"133483068020422",
	},
	den = {
		"85979032993135",
		"129142621636191",
		"90270863780221",
		"88851868637057",
		"110526367089217",
		"70449021428676",
	},
	armory = {
		"127117970339308",
		"88367269292838",
		"96852436297647",
		"135070535482972",
		"80178647156558",
		"137269395042620",
	},
	banners = {
		"88503541379957",
		"95195741220495",
		"90774940525353",
		"127451478370601",
		"105468914413573",
		"122216834846620",
	},
	drums = {
		"80535691770948",
		"129222210078180",
		"105166693306758",
		"91183190127097",
		"84125969330435",
		"95475820992680",
	},
	grounds = {
		"103615363181535",
		"80993687056205",
		"75033550940496",
		"137777376770771",
		"109176449215357",
		"124512715884787",
	},
	fishing = {
		"125042488121599",
		"100353608687001",
		"117332216746023",
		"78983901467905",
		"113846754727786",
		"131955519673850",
	},
}
-- Which picture shows upgrade `u` at `level`: the look Ranch.luau builds (a look for every level, from a ruin at 0), or
-- the Training Grounds' level itself (0 to 5).
function Hud.pictureOf(u: StationConfig.Upgrade, level: number): number
	return math.clamp(level + 1, 1, #(PICTURES[u.id] or {}))
end

local function picture(parent: Instance, id: string, size: UDim2): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Size = size
	img.BackgroundColor3 = Color3.fromRGB(191, 230, 247)
	img.BorderSizePixel = 0
	img.Image = `rbxassetid://{id}`
	img.ScaleType = Enum.ScaleType.Crop
	Style.round(img, 11)
	img.Parent = parent
	return img
end

local function canBuy(u: StationConfig.Upgrade): boolean
	local cost = u.levels[(S.profile.upgrades[u.id] or 0) + 1]
	return cost ~= nil and S.profile.coins >= cost.coins and S.profile.samples >= cost.samples
end

-- A building's card (the RanchGifts board): its picture, its level as squares, what it gives now and next
-- in one line, the cost and one button, yellow only when it can be paid for.
function Hud.upgradeCard(u: StationConfig.Upgrade, order: number)
	local level = S.profile.upgrades[u.id] or 0
	local cost = u.levels[level + 1]
	local can = canBuy(u)
	-- (a phone: two to a row; at 418 it was one, with half the window bare)
	local card =
		Style.card(ranch.body, UDim2.fromOffset(if Style.compact(App.root.Size.Y.Offset) then 384 else 418, 132))
	card.LayoutOrder = order
	local pics = PICTURES[u.id]
	-- the Trophy Lodge and Titan's Den give nothing until they are repaired: level 0 is their ruin (decision 0144)
	local built = level > 0 or (u.id ~= "lodge" and u.id ~= "den")
	if pics then
		local view = picture(card, pics[Hud.pictureOf(u, level)], UDim2.fromOffset(112, 112))
		view.Position = UDim2.fromOffset(10, 10)
		Style.stroke(view, C.ink, 2)
	end
	local title = Style.text(card, u.name, 19, C.text, UDim2.new(1, -230, 0, 24))
	title.Position, title.TextTruncate = UDim2.fromOffset(134, 10), Enum.TextTruncate.AtEnd
	local pips = Instance.new("Frame")
	pips.BackgroundTransparency = 1
	pips.AnchorPoint, pips.Position, pips.Size = Vector2.new(1, 0), UDim2.new(1, -12, 0, 16), UDim2.fromOffset(0, 14)
	pips.AutomaticSize = Enum.AutomaticSize.X
	Style.list(pips, 3, true)
	pips.Parent = card
	for i = 1, #u.levels do
		local pip = Style.frame(pips, UDim2.fromOffset(12, 12), if i <= level then C.good else Color3.new(1, 1, 1))
		Style.round(pip, 3)
		Style.stroke(pip, C.ink, 2)
		pip.LayoutOrder = i
	end
	local now = StationProgress.value(S.profile, u.id)
	-- "2 animals training at once. Next: 3." or, for a share, "Training speed 100%. Next: 115%."
	local share = string.sub(u.gives, 1, 2) == "% "
	local what = if share then string.upper(string.sub(u.gives, 3, 3)) .. string.sub(u.gives, 4) else u.gives
	local function said(v: number): string
		if u.id == "drums" then -- what the War Drums are worth in a battle (QA sweep, ECO-11)
			v = RumbleRules.headStart(v)
		end
		return if share then `{v}%` else tostring(v)
	end
	local words = if share then `{what} {said(now)}.` else `{now} {what}.`
	if u.id == "windmill" and u.share and level > 0 then -- decision 0124: or its share of the next wave
		local rate = Format.commas(StationProgress.millRate(S.profile))
		local fight = if Hud.rumbles() then "battle" else "wave"
		words = `{rate} coins an hour now: {u.share[level]}% of your next {fight}'s pay, or {now} if more.`
		if cost then
			words ..= ` Next: {u.share[level + 1]}%.`
		end
	end
	if u.id == "fishing" then -- "fishing power" says nothing a player can use: say what the level buys
		local bait = FishingRules.bucket(now)
		words = if cost
			then `Holds {bait} bait. Next: {FishingRules.bucket(cost.value)}, a stronger line and rarer catches.`
			else `Holds {bait} bait, with the strongest line and the best odds.`
	end
	if not built then
		local first = if cost then cost.value else now
		words = if share then `A ruin. Repaired: {what} {said(first)}.` else `A ruin. Repaired: {first} {what}.`
	elseif cost and u.id ~= "fishing" then
		words ..= ` Next: {said(cost.value)}.`
	end
	local gives = Style.small(card, words, 14, C.muted, UDim2.new(1, -146, 0, 38))
	gives.Position, gives.TextWrapped = UDim2.fromOffset(134, 38), true
	if cost == nil then
		local done = Style.chip(card, "TOP LEVEL", C.good, Color3.new(1, 1, 1))
		done.Position = UDim2.fromOffset(134, 90)
		return
	end
	local price = Instance.new("Frame")
	price.BackgroundTransparency = 1
	price.Position, price.Size = UDim2.fromOffset(134, 92), UDim2.fromOffset(150, 26)
	Style.list(price, 10, true)
	price.Parent = card
	Style.amount(price, "coins", Format.short(cost.coins))
	if cost.samples > 0 then
		Style.amount(price, "samples", tostring(cost.samples))
	end
	-- "Not yet" read as "not in the game yet" (QA sweep, PLAY-29)
	local short = if S.profile.coins < cost.coins then `Need {Format.short(cost.coins)}` else "Need samples"
	local b = Style.button(card, if can then "Upgrade" else short, function()
		send("upgrade", u.id)
	end, if can then "primary" else "off", UDim2.fromOffset(112, 40))
	b.AnchorPoint, b.Position, b.TextSize = Vector2.new(1, 1), UDim2.new(1, -12, 1, -10), 16
	b:SetAttribute("Guide", `Upgrade:{u.id}`) -- (the tutorial rings the Hatchery's: HudTour)
end

redraw.ranch = function()
	Style.clear(ranch.body)
	Style.clear(ranch.chips)
	Style.clear(ranch.count)
	local afford, order = 0, 0
	for _, g in GROUPS do
		for _, id in g.upgrades do
			local u = StationConfig.upgrade(id) :: StationConfig.Upgrade
			order += 1
			Hud.upgradeCard(u, order)
			afford += if canBuy(u) then 1 else 0
		end
	end
	Style.amount(ranch.chips, "coins", Format.commas(S.profile.coins))
	Style.amount(ranch.chips, "samples", Format.commas(S.profile.samples))
	if afford > 0 then
		Style.chip(ranch.count, `{afford} you can afford`, C.good, Color3.new(1, 1, 1))
	end
	-- what the ranch animals earned while away (decision 0124)
	local herd = StationProgress.herdHeld(S.profile, Workspace:GetServerTimeNow())
	local label = if herd > 0
		then `Collect {Format.plural(herd, "coin")}`
		else `Animals earn {Format.commas(StationProgress.herdRate(S.profile))}/h`
	local collect = Style.button(ranch.count, label, function()
		send("collect_herd")
	end, if herd > 0 then "primary" else "ghost", UDim2.fromOffset(230, 36))
	collect.TextSize = 14
	if RunService:IsStudio() then -- a way to try the upgrades without fighting for them
		Style.button(ranch.count, "Test funds", function()
			send("funds")
		end, "ghost", UDim2.fromOffset(120, 36)).TextSize =
			14
	end
end

return nil
