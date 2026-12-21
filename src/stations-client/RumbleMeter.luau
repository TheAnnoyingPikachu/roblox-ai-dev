--!strict
-- Rumble Turns' score gauge (decision 0165; SHANNON 2026-12-07: "a speedometer style point meter thats all firey and
-- overcharges when you get scores above S", "just make it a gauge with a pin that tracks the score for each attack",
-- "The gauge should be dynamic when it breaks through to the S through ZZZ rating", "just make it the best score meter
-- you can"). A ForgeGUI-painted dial at the right of the screen: the pin tracks the set's points (a turn's attacks,
-- from nothing each turn) across the blocks D C B A S, a fan of fire filling the glass behind it and the rank's letter
-- in the badge on its hub. Reaching S ignites it (purple fire, a callout). Past S it overcharges: the pin pushes into
-- the red zone, the gauge strains and cracks, then bursts and shifts gear: the pin drops back and the whole dial is
-- the new rank's (its blocks lighting up behind the pin in its colour, its fire, flames standing behind the dial,
-- lightning from Z, the pin shaking harder each rank); every break is bigger than the last, and at ZZZ the pin stays
-- pegged in the red under a storm. A Miss dips the pin (berry); a lost rank dims the badge. While planning a ghost
-- pin shows the forecast with its rank. Under the dial: the set's points and the stage's, and RUMBLE!'s charge bar
-- (RumbleRules.CHARGE: ready at FULL, a step stronger each mark past it) over its button. Display only: every number
-- is the server's. One RenderStepped moves the pin toward the value set, crossing each rank on the way.
--
-- API: RumbleMeter.new(layer, onRumble) -> Meter (below); RumbleMeter.COLOUR[rank name] each rank's colour.

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local RumbleRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RumbleRules"))
local Style = require(script.Parent:WaitForChild("Style"))
local RumbleFx = require(script.Parent:WaitForChild("RumbleFx"))
local RumbleArt = require(script.Parent:WaitForChild("RumbleArt"))

local C, N = Style.C, Style.N
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()
local DIM = Color3.fromRGB(120, 120, 120) -- the badge after a lost rank
local PLUM = Color3.fromRGB(48, 30, 51) -- the charge bar's back, the glass's colour
local RANKS, S_TIER, CHARGE = RumbleRules.RANKS, RumbleRules.S_TIER, RumbleRules.CHARGE
local ART, TEX = RumbleArt.ART, RumbleFx.TEX
local hex = Color3.fromHex

local RumbleMeter = {}

-- Each rank's colour (RumbleQte's mash ring uses it too). S keeps the purple SHANNON liked.
local COLOUR: { [string]: Color3 } = {
	D = hex("8A8F9C"), -- steel
	C = hex("4FB3E8"), -- sky
	B = hex("5BC45A"), -- green
	A = hex("F2A93B"), -- amber
	S = hex("9B5CFF"), -- purple
	SS = hex("E04FD0"), -- magenta
	SSS = hex("FF3B5C"), -- crimson
	Z = hex("3CF0FF"), -- electric cyan
	ZZ = hex("B8F4FF"), -- white-blue plasma
	ZZZ = hex("FFD447"), -- gold
}
RumbleMeter.COLOUR = COLOUR

-- The dial art's geometry, in face widths (measured off the picture; the hub is where the pin turns): the band of
-- blocks between R_IN and R_OUT, the square canvases of the band's light, the fire and the pin all centred on the
-- hub, the badge's own centre, and where each block starts in degrees round the hub (180 the left end, 0 the right):
-- D C B A S, then the red zone from EDGES[6] to the stop.
local ASPECT = 698 / 1024 -- the face's height
local HUB = Vector2.new(0.4993, 0.523)
local R_IN, R_OUT = 0.3273, 0.4216
local BAND_HALF, FIRE_HALF = 0.4317, 0.3153
local BADGE, BADGE_HALF = Vector2.new(0.4971, 0.5741), 0.1079
local PIN_LEN, PIN_ASPECT = 0.95 * R_OUT, 0.1191
local EDGES = { 178, 133.3, 106.2, 74.9, 48.8, 24.6 }
local STOP = 3
assert(#EDGES == S_TIER + 1, "RumbleMeter: the dial has a block for each rank up to S")

-- Where the pin stands at `v` points: the gear (0 the dial as painted, D to S; one more for each rank past S) and
-- its angle. Past S a gear's whole sweep is the way to the next rank; the top rank stays on the stop.
local function dial(v: number): (number, number)
	local _, t, p = RumbleRules.rank(v)
	if t <= S_TIER then
		return 0, EDGES[t] + (EDGES[t + 1] - EDGES[t]) * p
	elseif t == #RANKS then
		return t - S_TIER, STOP
	end
	return t - S_TIER, EDGES[1] + (EDGES[#EDGES] - EDGES[1]) * p
end

-- Each rank's look, every part growing from D to ZZZ: how see-through the fire is (painted orange under S, the
-- rank's colour from it), the flames standing behind the dial, embers, lightning, the glow and the pin's shake.
type Look = {
	colour: Color3,
	clear: number,
	tinted: boolean,
	hot: boolean,
	aura: RumbleFx.Flame?,
	embers: number,
	bolts: number,
	glow: number,
	jitter: number, -- degrees
}
local EMBERS = { 0, 2, 3, 5, 8, 10, 12, 13, 15, 18 }
local LOOKS: { Look } = {}
for t, r in RANKS do
	local k = math.max(0, t - S_TIER + 1) -- 0 under S, 1 at S .. 6 at the top
	local c = COLOUR[r.name]
	assert(c and EMBERS[t], `RumbleMeter: no look for rank {r.name}`)
	LOOKS[t] = {
		colour = c,
		clear = if k > 0 then 0 else 0.45 - 0.15 * (t - 1),
		tinted = k > 0 and t < #RANKS, -- (the top rank's gold is the painted fire's own, under the white-hot cores)
		hot = k > 0,
		aura = if t >= S_TIER - 1
			then {
				count = 5 + k,
				low = 56 + 9 * k,
				high = 84 + 14 * k,
				speed = 3.5 + 0.5 * k,
				clear = math.max(0.2, 0.4 - 0.05 * k), -- (solid licks side by side read as a wall behind the dial)
				core = c:Lerp(WHITE, 0.7),
				tip = c,
				width = 0.8,
			}
			else nil,
		embers = EMBERS[t],
		bolts = math.max(0, k - 3),
		glow = if k > 0 then 0.3 + 0.1 * k elseif t == S_TIER - 1 then 0.2 else 0,
		jitter = if k > 1 then 0.35 * k else 0,
	}
end
-- each break's sound and its speed, rising from S to ZZZ
local SOUND = {
	{ id = "hatch_high", speed = 1 },
	{ id = "hatch_high", speed = 1.15 },
	{ id = "hatch_stat", speed = 1 },
	{ id = "hatch_epic", speed = 1 },
	{ id = "hatch_epic", speed = 1.12 },
	{ id = "hatch_jackpot", speed = 1 },
}
assert(#SOUND == #RANKS - S_TIER + 1, "RumbleMeter: a sound for every break")

-- The column at the right edge, in the HUD root's design units: the dial `w` wide, its bar and button under it.
local DESK = {
	right = 16,
	top = 110, -- under HudRumble's LEAVE, with room for the flames over the dial
	w = 240,
	bottom = 76, -- in the bottom right corner, over an admin's Admin button
	padded = 240, -- while the touch pad's PRESS is up
	gap = 6,
	bar = 20,
	button = Vector2.new(140, 46),
	buttonText = 18,
	letter = { 34, 25, 19 }, -- the badge letter's TextSize for 1, 2 and 3 letters
	text = 14, -- the blocks' letters and the numbers
	textNow = 18,
	float = 20,
	fx = 1, -- flames, bursts, rays and shakes scale by this
}
local PHONE = {
	right = 6,
	top = 64,
	w = 132,
	bottom = 8, -- in the bottom right corner
	padded = 124, -- clear of the touch pad's PRESS
	gap = 3,
	bar = 14,
	button = Vector2.new(110, 40),
	buttonText = 13,
	letter = { 19, 14, 12 },
	text = 12, -- Style.MIN_TEXT
	textNow = 12,
	float = 14,
	fx = 0.55,
}

-- A flame look scaled for a phone (`k` < 1): shorter and narrower licks.
local function sized(look: RumbleFx.Flame?, k: number): RumbleFx.Flame?
	if look == nil or k == 1 then
		return look
	end
	local s = table.clone(look)
	s.low, s.high, s.width = look.low * k, look.high * k, (look.width or 1) * k
	return s
end

-- A sharp step for a UIGradient: what lies before the middle shows. Turned about the hub it wipes a hub-centred
-- picture to the part the pin has passed.
local WIPE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.49, 0),
	NumberSequenceKeypoint.new(0.51, 1),
	NumberSequenceKeypoint.new(1, 1),
})

export type Meter = {
	root: Frame,
	button: TextButton,
	-- the set's points: a rise moves the pin up, crossing each rank on the way (S and every rank past it a break);
	-- a fall above 0 is a loss, 0 winds the pin back for a new set
	set: (value: number, animate: boolean) -> (),
	-- RUMBLE!'s charge and the stage's points, under the dial
	charge: (charge: number, points: number, animate: boolean) -> (),
	armed: (on: boolean, titan: boolean) -> (), -- titan: one stands to join a full-charge RUMBLE!
	-- height: the HUD root's design height, clear: how far above its bottom the column must end (the menu's band);
	-- the gauge places itself (root: its column, anchored at its top right)
	compact: (on: boolean, height: number) -> (),
	lift: (pad: boolean) -> (),
	-- (go, later) while shown; onGo/onLater run when they are pressed (kept until replaced)
	unleash: (show: boolean, onGo: (() -> ())?, onLater: (() -> ())?) -> (TextButton?, TextButton?),
	forecast: (points: number?) -> (), -- while planning: the ghost pin at the set's predicted points (nil clears)
	-- during the turn: "text +n" (a loss "text −n" in berry) floating off the pin's tip
	score: (text: string, n: number, colour: Color3) -> (),
	rated: () -> (), -- the set is over: its rank stamped over the dial
	stop: () -> (),
}

-- A clear frame centred on its Position (lay() places and sizes it).
local function frame(parent: Instance, name: string, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

local function image(parent: Instance, name: string, id: string, z: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.BackgroundTransparency = 1
	i.Image = id
	i.ZIndex = z
	i.Parent = parent
	return i
end

local function wipe(on: ImageLabel): UIGradient
	local g = Instance.new("UIGradient")
	g.Transparency = WIPE
	g.Parent = on
	return g
end

local function put(gui: GuiObject, x: number, y: number, w: number, h: number)
	gui.Position, gui.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
end

local function words(parent: Instance, name: string, z: number): (TextLabel, UIStroke)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = WHITE
	l.ZIndex = z
	l.Parent = parent
	local edge = Instance.new("UIStroke") -- (on a label a UIStroke strokes its text)
	edge.Color = C.ink
	edge.Thickness = 2
	edge.Parent = l
	return l, edge
end

function RumbleMeter.new(layer: Frame, onRumble: () -> ()): Meter
	local L = DESK -- the layout shown (compact swaps it)
	local hub = Vector2.zero -- the hub in the column, design units (lay() sets it)

	local root = Instance.new("Frame")
	root.Name = "Meter"
	root.AnchorPoint = Vector2.new(1, 0)
	root.BackgroundTransparency = 1
	root.ZIndex = 2
	root.Parent = layer

	-- callouts, the top rank's storm and the UNLEASH screen: over everything the battle shows
	local fx = Instance.new("Frame")
	fx.Name = "MeterFx"
	fx.Size = UDim2.fromScale(1, 1)
	fx.BackgroundTransparency = 1
	fx.ZIndex = 30
	fx.Parent = layer

	local body = Instance.new("Frame") -- what a break shakes (not root: compact moves root)
	body.Name = "Body"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundTransparency = 1
	body.ZIndex = 1
	body.Parent = root

	-- behind the dial: its glow and the flames standing behind it
	local glow = image(body, "Glow", TEX.glow, 1)
	glow.ImageTransparency = 1
	local auraBox = frame(body, "AuraBox", 1)
	auraBox.AnchorPoint = Vector2.new(0.5, 0)

	-- the dial: a plain plate shows until the art loads (a fresh upload can be blank for minutes)
	local plain = Style.frame(body, UDim2.new(), C.sand)
	plain.Name, plain.AnchorPoint, plain.ZIndex = "Plain", Vector2.new(0.5, 0), 2
	Style.round(plain, 24)
	Style.stroke(plain, C.ink, 2)
	local face = image(body, "Art", ART.gauge_face.id, 2) -- (HudRumble's S.rumbleOver knows it by its name)
	face.AnchorPoint = Vector2.new(0.5, 0)
	RumbleArt.loaded(face, function()
		plain.Visible = not face.IsLoaded
	end)

	-- the band's blocks as light, over the painted ones: under S a shade on the blocks the pin has not reached; in
	-- a gear past S every block dark in the rank's colour and lit behind the pin
	local bandBase = image(body, "BandBase", ART.gauge_band.id, 3)
	local bandFill = image(body, "BandFill", ART.gauge_band.id, 3)
	local bandDim = image(body, "BandDim", ART.gauge_band.id, 3)
	bandDim.ImageColor3, bandDim.ImageTransparency = BLACK, 0.5
	local fillWipe, dimWipe = wipe(bandFill), wipe(bandDim)

	-- the fire in the glass behind the pin: the painted fan under S; from S its white twin in the rank's colour
	-- under its white-hot cores; and a flash over the whole glass
	local fire = image(body, "Fire", ART.gauge_fire.id, 4)
	local fireW = image(body, "FireTint", ART.gauge_fire_w.id, 4)
	local fireHot = image(body, "FireHot", ART.gauge_fire_hot.id, 4)
	fireHot.ImageTransparency = 0.45
	local fireWipe, tintWipe, hotWipe = wipe(fire), wipe(fireW), wipe(fireHot)
	local glint = image(body, "Flash", ART.gauge_fire_w.id, 5)
	glint.ImageTransparency = 1

	-- the blocks' letters
	local letters: { TextLabel } = {}
	local edges: { UIStroke } = {}
	for i = 1, S_TIER do
		letters[i], edges[i] = words(body, `Label{i}`, 6)
		letters[i].Text = RANKS[i].name
	end

	-- over the glass: embers off the fire, lightning, a break's cracks
	local emberBox = frame(body, "EmberBox", 6)
	local boltBox = frame(body, "BoltBox", 7)
	local crackBox = frame(body, "CrackBox", 7)

	-- the forecast's ghost pin and its rank, then the pin
	local ghost = image(body, "Ghost", ART.gauge_pin.id, 7)
	ghost.ImageTransparency, ghost.Visible = 0.4, false
	local ghostTag = Style.chip(body, "", C.sand, C.ink)
	ghostTag.Name, ghostTag.AnchorPoint, ghostTag.ZIndex, ghostTag.Visible = "Ahead", Vector2.new(0.5, 0.5), 8, false
	local pin = image(body, "Pin", ART.gauge_pin.id, 9)

	-- the badge over the pin's root (the dial's own, cut out) with the rank's letter; a break's rays fan out from
	-- behind the dial
	local rayBox = frame(body, "RayBox", 1)
	local badgeBox = frame(body, "BadgeBox", 10) -- slams, shakes and dims as one
	local badgeArt = image(badgeBox, "BadgeArt", ART.gauge_badge.id, 1)
	badgeArt.Position, badgeArt.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	local tint = Style.frame(badgeBox, UDim2.fromScale(0.66, 0.66), WHITE)
	tint.Name, tint.AnchorPoint, tint.Position, tint.ZIndex =
		"Tint", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 2
	Style.round(tint, 999)
	local letter, letterEdge = words(badgeBox, "Letter", 3)
	letter.Position, letter.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	local letterShade = Instance.new("UIGradient")
	letterShade.Rotation = 90
	letterShade.Parent = letter

	-- the numbers beside the badge: the set's points on its left, the stage's on its right
	local setText = words(body, "Set", 6)
	local allText = words(body, "Points", 6)

	-- RUMBLE!'s charge: a bar under the dial, its button under that
	local bar = Style.frame(body, UDim2.new(), PLUM)
	bar.Name, bar.AnchorPoint, bar.ZIndex, bar.ClipsDescendants = "Charge", Vector2.new(0.5, 0.5), 3, true
	Style.round(bar, 999)
	local barEdge = Style.stroke(bar, C.ink, 2)
	local barFill = Style.frame(bar, UDim2.fromScale(0, 1), C.gold)
	barFill.Name, barFill.ZIndex = "Fill", 1
	Style.round(barFill, 999)
	local barShade = Instance.new("UIGradient")
	barShade.Rotation = 90
	barShade.Color = ColorSequence.new(WHITE, Color3.new(0.75, 0.75, 0.75))
	barShade.Parent = barFill
	local barText = words(bar, "Text", 2)
	barText.Position, barText.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)

	local button = Style.button(root, "RUMBLE!", onRumble, "gold")
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.ZIndex = 16

	-- the pools, made once at their largest: a rank change only shows or hides
	local top = LOOKS[#LOOKS]
	local aura = RumbleFx.flames(auraBox, top.aura :: RumbleFx.Flame)
	aura.set(nil)
	local embers = RumbleFx.embers(emberBox, top.embers, WHITE)
	embers.set(0, WHITE)
	local bolts = RumbleFx.bolts(boltBox, top.bolts, 0.09, WHITE)
	bolts.set(0, WHITE)

	-- state ------------------------------------------------------------------------------------------------
	local known = false
	local target, shown = 0, 0 -- the set's points: the value set, and where the pin has got to
	local tier, lap, look = 1, 0, LOOKS[1] -- the rank, gear and look shown
	local deg = EDGES[1] -- the pin's angle as drawn
	local hold = 0 -- no rank is crossed before this (a moment is playing)
	local pending: number? = nil -- the rank a strain is breaking into
	local strainAt, strainFor = 0, 0
	local dropAt = -1 -- when the pin began to fall back after a gear shift
	local pouring = false -- winding back to 0 for a new set: no loss shown
	local hurtAt = -1 -- a loss: the pin goes berry for a moment
	local flare: string?, flareAt = nil :: string?, 0
	local armedOn, titanOn, isCompact = false, false, false
	local chargeV, chargeStep = 0, 0
	-- the player's Reduce Motion (no shakes, storm or lightning), read once a set
	local quiet = false
	local callout: TextLabel? = nil
	local screen: Frame? = nil -- the UNLEASH screen while it is up
	local ahead: number? = nil -- the forecast shown
	local floats = 0 -- score's labels so far (each newer one drawn over the ones before)
	local clock, shownSet = 0, -1

	local function tip(at: number?): Vector2
		local r = math.rad(at or deg)
		return hub + Vector2.new(math.cos(r), -math.sin(r)) * (PIN_LEN * L.w)
	end

	-- The pin at `d` degrees, and everything that follows it: the fire and the lit blocks behind it.
	local function draw(d: number)
		deg = d
		local rot = 90 - d
		pin.Rotation = rot
		fireWipe.Rotation, tintWipe.Rotation, hotWipe.Rotation = rot, rot, rot
		fillWipe.Rotation, dimWipe.Rotation = rot, rot + 180
	end

	local function label()
		local c = CHARGE[chargeStep]
		button.Text = if armedOn
			then "RUMBLE! ON ✓"
			elseif c and c.titan and titanOn then "TITAN RUMBLE!"
			elseif c == nil or c.power == 1 then "RUMBLE!"
			else `RUMBLE! ×{c.power}`
		button.TextSize = if #button.Text <= 9 then L.buttonText else math.max(Style.MIN_TEXT, L.buttonText - 3)
		button.TextWrapped = isCompact -- a phone's button is too narrow for "TITAN RUMBLE!" on one line
	end

	-- Rank `t` as it stands: the badge, the fire, the band, the letters and the fire round the dial.
	local function skin(t: number)
		tier, look, lap = t, LOOKS[t], math.max(0, t - S_TIER)
		local name, c = RANKS[t].name, LOOKS[t].colour
		local thin = if isCompact then 0.6 else 1
		letter.Text = name
		letter.TextSize = L.letter[math.min(#name, 3)]
		tint.BackgroundColor3 = c
		if t < S_TIER then
			letter.TextColor3 = c
			letterEdge.Color, letterEdge.Thickness = C.ink, 2.5 * thin
			letterShade.Enabled = false
			tint.BackgroundTransparency = 0.85
		else
			letter.TextColor3 = WHITE
			letterShade.Color = ColorSequence.new(WHITE, c:Lerp(WHITE, 0.45))
			letterShade.Enabled = true
			-- darkened, so ZZ's near-white letter still has an edge
			letterEdge.Color, letterEdge.Thickness = c:Lerp(BLACK, 0.5), 3 * thin
			tint.BackgroundTransparency = 0.65
		end
		badgeArt.ImageColor3, letter.TextTransparency = WHITE, 0
		fire.Visible, fireW.Visible, fireHot.Visible = not look.tinted, look.tinted, look.hot
		fire.ImageTransparency = look.clear
		fireW.ImageColor3 = c
		bandBase.Visible, bandFill.Visible, bandDim.Visible = lap > 0, lap > 0, lap == 0
		bandBase.ImageColor3, bandFill.ImageColor3 = c:Lerp(BLACK, 0.72), c
		for i, l in letters do
			local faint = if i <= t then 0 else 0.4
			l.Visible = lap == 0
			l.TextSize = if i == t then L.textNow else L.text
			l.TextTransparency, edges[i].Transparency = faint, faint
		end
		aura.set(sized(look.aura, L.fx))
		embers.set(look.embers, c:Lerp(WHITE, 0.5))
		bolts.set(if quiet then 0 else look.bolts, c)
		glow.ImageColor3 = c:Lerp(WHITE, 0.25)
		setText.TextColor3 = if t < S_TIER then WHITE else c:Lerp(WHITE, 0.5)
	end

	-- The forecast's ghost pin: at the set's predicted points on the dial as painted, in the red zone when it would
	-- overcharge, its rank on a chip over the block it points at.
	local function paintAhead()
		local n = ahead
		ghost.Visible, ghostTag.Visible = n ~= nil, n ~= nil
		if n == nil then
			return
		end
		local name = RumbleRules.rank(n)
		local gear, d = dial(n)
		if gear > 0 then
			d = (EDGES[#EDGES] + STOP) / 2
		end
		ghost.Rotation = 90 - d
		local r = math.rad(d)
		local at = hub + Vector2.new(math.cos(r), -math.sin(r)) * ((R_IN + R_OUT) / 2 * L.w)
		ghostTag.Text, ghostTag.TextSize = name, L.text
		ghostTag.BackgroundColor3 = COLOUR[name]:Lerp(WHITE, 0.45)
		ghostTag.Position, ghostTag.Size = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(0, L.text + 6)
	end

	-- Show `v` as it stands, with no moment.
	local function snap(v: number)
		target, shown, hold, pending, dropAt, pouring, hurtAt, flare = v, v, 0, nil, -1, false, -1, nil
		local _, t = RumbleRules.rank(v)
		skin(t)
		aura.scale(1)
		pin.ImageColor3 = WHITE
		local _, d = dial(v)
		draw(d)
		label()
		paintAhead()
	end

	-- Words rising off `at` (the column's units) and fading: an attack's score, the set's rank.
	local function float(text: string, colour: Color3, at: Vector2, size: number, anchor: Vector2)
		floats += 1
		local t, edge = words(body, "Score", 20 + floats)
		t.AnchorPoint = anchor
		t.Position = UDim2.fromOffset(at.X, at.Y)
		t.AutomaticSize = Enum.AutomaticSize.X
		t.Size = UDim2.fromOffset(0, size + 4)
		t.TextSize, t.TextColor3, t.Text = size, colour, text
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		TweenService:Create(t, TweenInfo.new(1.5), { Position = t.Position - UDim2.fromOffset(0, 28) }):Play()
		-- read it first, then fade: a half-faded number over a solid outline reads as a brown smudge
		local fade = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.1)
		TweenService:Create(t, fade, { TextTransparency = 1 }):Play()
		TweenService:Create(edge, fade, { Transparency = 1 }):Play()
		task.delay(1.5, function()
			t:Destroy()
		end)
	end

	-- During a turn (meter.score): "Maul +6" in its colour or "Maul −3" in berry, beside the dial at the pin's
	-- height, toward the battle (the screen's edge is on the dial's right).
	local function score(text: string, n: number, colour: Color3)
		local r = math.floor(math.abs(n) + 0.5)
		if r < 1 then -- (a share of a few points can round to nothing: no "+0")
			return
		end
		local at = tip()
		float(
			if n < 0 then `{text} −{r}` else `{text} +{r}`,
			if n < 0 then C.bad else colour,
			Vector2.new(-6, at.Y),
			L.float,
			Vector2.new(1, 0.5)
		)
	end

	-- A flash over the glass, from `from` see-through to gone.
	local function flash(from: number, seconds: number, colour: Color3?)
		glint.ImageColor3, glint.ImageTransparency = colour or WHITE, from
		TweenService:Create(glint, TweenInfo.new(seconds), { ImageTransparency = 1 }):Play()
	end

	-- A break's callout: the rank slammed in over a ribbon, bigger each rank (`k` 1 at S).
	local function shout(name: string, k: number)
		if callout then
			callout:Destroy()
			callout = nil
		end
		if screen then -- the UNLEASH screen has its own words up
			return
		end
		local c = COLOUR[name]
		local o: RumbleFx.Words = {
			size = 96 + 12 * k,
			at = UDim2.fromScale(0.5, 0.26),
			top = if name == "S" then N.lilac else c:Lerp(WHITE, 0.55),
			bottom = if name == "S" then N.main else c,
			ribbon = if k == 1 then "S RANK!" else "OVERCHARGE!",
			rot = -4 - 1.5 * k,
		}
		if k == #SOUND then
			o.top, o.mid, o.bottom, o.hold = WHITE, c, C.accent, 1.2
		end
		if isCompact then -- smaller and lower on a phone, where the top bar and the stage pill take more of it
			o.size *= 0.7
			o.at = UDim2.fromScale(0.5, 0.36)
		end
		callout = RumbleFx.words(fx, `{name}!`, o)
	end

	-- The top rank's storm: the battle shakes under a sky of lightning.
	local function storm()
		RumbleFx.shake(layer, 10, 0.5)
		RumbleFx.flash(fx, WHITE, 0.6, 0.3)
		local sky = Instance.new("Frame")
		sky.Name = "Storm"
		sky.Size = UDim2.fromScale(1, 0.5)
		sky.BackgroundTransparency = 1
		sky.ZIndex = 25
		sky.Parent = fx
		RumbleFx.bolts(sky, 6, 0.1, C.hex)
		task.delay(0.6, function()
			sky:Destroy()
		end)
	end

	local function pop(at: Vector2, colour: Color3, n: number, size: number)
		RumbleFx.burst(body, UDim2.fromOffset(at.X, at.Y), colour, n, size * L.fx)
	end

	-- moments (each sets `hold`: the pin crosses no further rank until it is over) -------------------------
	-- C, B, A: the block's letter punches, sparks at the pin's tip, the badge lands the new letter.
	local function rankUp(t: number, now: number)
		skin(t)
		flare, flareAt = "grow", now
		RumbleFx.punch(letters[t], 1.6)
		pop(tip(), look.colour, 6, 28)
		if quiet then
			RumbleFx.punch(badgeBox, 1.15)
		else
			RumbleFx.slam(badgeBox, 1.5, 0.25)
		end
		Style.sound("tab")
		hold = now + 0.12
	end

	-- S: the gauge ignites. The fire turns the rank's purple and flames stand up behind the dial.
	local function ignite(now: number)
		skin(S_TIER)
		flare, flareAt = "burst", now
		flash(0.1, 0.4)
		Style.sound(SOUND[1].id, SOUND[1].speed)
		RumbleFx.punch(letters[S_TIER], 1.8)
		hold = now + 0.35
		if quiet then
			RumbleFx.punch(badgeBox, 1.15)
			return
		end
		pop(tip(), look.colour, 8, 56)
		RumbleFx.burst(rayBox, UDim2.fromScale(0.5, 0.5), look.colour, 10, 2 * BADGE_HALF * L.w)
		RumbleFx.rays(rayBox, 1.4 * L.w, 0.8, look.colour:Lerp(WHITE, 0.3))
		RumbleFx.slam(badgeBox, 1.9, 0.35, -8)
		RumbleFx.shake(body, 4 * L.fx, 0.35)
		shout("S", 1)
		hold = now + 0.7
	end

	-- Past S, into rank `t`: the pin pushes into the red zone and the gauge strains (a building shake, cracks of
	-- light across the glass, the flames swelling) until burst() lets go.
	local function strain(t: number, now: number)
		local k = t - S_TIER + 1 -- 2 at SS .. 6 at the top
		pending = t
		strainAt, strainFor = now, if quiet then 0 else 0.4 + 0.05 * k
		hold = now + strainFor
		if quiet then
			return
		end
		flare, flareAt = "strain", now
		Style.sound("hatch_riser", 1.6)
		RumbleFx.shake(body, (1.5 + 0.75 * k) * L.fx, strainFor, true)
		RumbleFx.cracks(crackBox, Vector2.new(1.8 * R_OUT * L.w, R_OUT * L.w), 1 + k, strainFor, COLOUR[RANKS[t].name])
	end

	-- The break: shards fly, a white flash, shockwaves off the stop and the badge, the new letter slammed in, the
	-- callout and its sound; the gauge shifts gear (the pin falls back, the dial is the new rank's). Each rank's is
	-- bigger than the one below; the top rank's ends in the storm. Reduce Motion: a flash and the letter.
	local function burst(now: number)
		local t = pending :: number
		local k = t - S_TIER + 1
		local name, c = RANKS[t].name, COLOUR[RANKS[t].name]
		local at = tip(STOP)
		pending = nil
		skin(t)
		dropAt = now
		flare, flareAt = "burst", now
		flash(0, 0.4)
		Style.sound(SOUND[k].id, SOUND[k].speed)
		hold = now + 0.35
		if quiet then
			RumbleFx.punch(badgeBox, 1.15)
			return
		end
		RumbleFx.shatter(crackBox, fx, { WHITE, c, c:Lerp(WHITE, 0.5), C.gold }, 6 + 4 * k)
		RumbleFx.flash(fx, WHITE, 0.9 - 0.08 * k, 0.3)
		pop(at, c, 6 + 2 * k, 40 + 16 * k)
		RumbleFx.burst(rayBox, UDim2.fromScale(0.5, 0.5), c, 8 + 2 * k, 2 * BADGE_HALF * L.w)
		RumbleFx.rays(rayBox, (1.3 + 0.15 * k) * L.w, 0.8, c:Lerp(WHITE, 0.3))
		RumbleFx.slam(badgeBox, 1.8 + 0.15 * k, 0.35, -6 - 2 * k)
		RumbleFx.shake(body, (3 + 1.5 * k) * L.fx, 0.35)
		shout(name, k)
		if t == #RANKS then
			for i = 1, 3 do
				pop(tip(180 - 45 * i), c, 6, 64)
			end
			storm()
		end
		hold = now + 0.5 + 0.08 * k
	end

	-- A rank lost to a Miss: the badge shakes and dims, and comes back.
	local function lost(t: number)
		skin(t)
		flare, flareAt = "grow", os.clock()
		badgeArt.ImageColor3, letter.TextTransparency = DIM, 0.45
		TweenService:Create(
			badgeArt,
			TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.4),
			{ ImageColor3 = WHITE }
		):Play()
		TweenService:Create(
			letter,
			TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.4),
			{ TextTransparency = 0 }
		):Play()
		if not quiet then
			RumbleFx.shake(badgeBox, 6 * L.fx, 0.35)
		end
		Style.sound("hatch_spin", 0.8)
	end

	local function set(v: number, animate: boolean)
		v = math.max(0, v)
		if known and v == target then
			return
		end
		quiet = GuiService.ReducedMotionEnabled
		if not known or not animate then
			known = true
			snap(v)
			return
		end
		if v < target then
			pouring = v == 0
			if not pouring then
				hurtAt = os.clock()
				flash(0.35, 0.4, C.bad)
			end
		else
			pouring = false
		end
		target = v
	end

	-- RUMBLE!'s charge: the bar fills to FULL, then from each mark to the next, the step's strength on it.
	local function charge(v: number, points: number, animate: boolean)
		local step = RumbleRules.charge(v)
		local c, nxt = CHARGE[step], CHARGE[step + 1]
		local from = if c then c.at else 0
		local f = if nxt then math.clamp((v - from) / (nxt.at - from), 0, 1) else 1
		local n = math.floor(v + 0.001)
		barText.Text = if c and nxt
			then `{if step == 1 then "READY" else `×{c.power}`}  {n}/{nxt.at}`
			elseif c then `MAX ×{c.power}`
			else `RUMBLE! {n}/{RumbleRules.FULL}`
		-- ready: the bar itself goes gold, and its fill is the way to the next step
		bar.BackgroundColor3 = if c then C.gold:Lerp(C.ink, 0.45) else PLUM
		barFill.BackgroundColor3 = if c == nil then C.gold:Lerp(C.ink, 0.35) elseif nxt then C.gold else C.accent
		barEdge.Color = if c then C.gold else C.ink
		allText.Text = `{math.floor(points + 0.5)} PTS`
		local goal = { Size = UDim2.fromScale(f, 1) }
		if animate and step == chargeStep then
			TweenService:Create(barFill, TweenInfo.new(0.3), goal):Play()
		else
			barFill.Size = goal.Size
		end
		if animate and step > chargeStep then -- ready, or a step stronger
			RumbleFx.punch(bar, 1.25)
			RumbleFx.flash(bar, WHITE, 0.2, 0.4)
			Style.sound("hatch_stat", 1.2)
			float(
				if c and step > 1 then `RUMBLE! ×{c.power}` else "RUMBLE! READY",
				C.gold,
				Vector2.new(L.w / 2, button.Position.Y.Offset),
				L.float,
				Vector2.new(0.5, 0.5)
			)
		elseif animate and v < chargeV - 0.5 and v > 0 then -- a hit let through took some
			RumbleFx.flash(bar, C.bad, 0.3, 0.4)
		end
		chargeV, chargeStep = v, step
		label()
	end

	-- the UNLEASH screen ---------------------------------------------------------------------------------
	local go: TextButton?, later: TextButton? = nil, nil
	local pulse: UIScale? = nil
	local onGo: (() -> ())?, onLater: (() -> ())? = nil, nil
	local function unleash(show: boolean, goFn: (() -> ())?, laterFn: (() -> ())?): (TextButton?, TextButton?)
		onGo = goFn or onGo
		onLater = laterFn or onLater
		if not show then
			if screen then
				screen:Destroy()
				screen, go, later, pulse = nil, nil, nil, nil
			end
			return nil, nil
		end
		if screen then
			return go, later
		end
		if callout then -- a break's own words would sit over the screen's
			callout:Destroy()
			callout = nil
		end
		local s = Instance.new("Frame")
		s.Name = "Unleash"
		s.Size = UDim2.fromScale(1, 1)
		s.BackgroundColor3 = C.ink
		s.BackgroundTransparency = 0.45
		s.ZIndex = 30
		s.Active = true
		s.Parent = fx
		local sky = Instance.new("Frame")
		sky.Name = "Storm"
		sky.Size = UDim2.fromScale(1, 0.62)
		sky.BackgroundTransparency = 1
		sky.ZIndex = 31
		sky.Parent = s
		RumbleFx.bolts(sky, 6, 0.1, C.hex)
		-- the words up top and the coin low: the camera has the Titan in the middle, between them
		RumbleFx.words(s, "MAX!", {
			size = if isCompact then 110 else 160,
			at = UDim2.fromScale(0.5, 0.17),
			top = WHITE,
			mid = N.gold,
			bottom = C.accent,
			ribbon = if titanOn then "TITAN RUMBLE READY" else "FULL CHARGE RUMBLE READY",
			hold = 1e5, -- for as long as the screen is up
			rot = -12,
		})
		local d = if isCompact then 120 else 170
		local holder = Instance.new("Frame")
		holder.Name = "Coin"
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.8)
		holder.Size = UDim2.fromOffset(d, d)
		holder.BackgroundTransparency = 1
		holder.ZIndex = 32
		holder.Parent = s
		local beat = Instance.new("UIScale")
		beat.Parent = holder
		local g = Style.button(holder, "UNLEASH", function()
			if onGo then
				onGo()
			end
		end, "gold", UDim2.fromScale(1, 1))
		Style.radius(g, d / 2)
		g.TextSize = if isCompact then 26 else 34
		local l = Style.button(s, "LATER", function()
			if onLater then
				onLater()
			end
		end, "ghost", UDim2.fromOffset(120, 48))
		l.AnchorPoint = Vector2.new(0, 0.5)
		l.Position = UDim2.new(0.5, d / 2 + 24, 0.8, 0)
		RumbleFx.flash(s, WHITE, 0.6, 0.3)
		Style.sound("hatch_riser")
		task.delay(1.2, function()
			if screen == s then
				Style.sound("hatch_epic")
			end
		end)
		screen, go, later, pulse = s, g, l, beat
		return g, l
	end

	-- the frame loop ---------------------------------------------------------------------------------------
	local conn = RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		if pulse then
			pulse.Scale = 1.03 + 0.03 * math.sin(now * 7.5)
		end
		if not (known and layer.Visible and root.Visible) then
			return
		end
		clock += dt
		-- the pin after the value set: up through each rank (its moment holds the next), down fast
		if now >= hold then
			if pending then
				burst(now)
			elseif shown < target then
				local up = RANKS[tier + 1]
				shown = math.min(target, shown + math.max(5, (target - shown) * 3.5) * dt)
				if up and shown >= up.at then
					shown = up.at
					if tier + 1 < S_TIER then
						rankUp(tier + 1, now)
					elseif tier + 1 == S_TIER then
						ignite(now)
					else
						strain(tier + 1, now)
					end
				end
			elseif shown > target then
				shown = math.max(target, shown - math.max(25, (shown - target) * (if pouring then 5 else 8)) * dt)
				local _, t = RumbleRules.rank(shown)
				if t < tier then
					if pouring then
						skin(t)
					else
						lost(t)
					end
				end
				pouring = pouring and shown > target
			end
		end
		-- its angle: the value's, pushed to the stop while it strains, falling back after a gear shift, shaking past S
		local _, want = dial(shown)
		local shake = if quiet then 0 else look.jitter * (math.noise(clock * 9, 0.5) + 0.4 * math.sin(clock * 47))
		if pending then
			local x = if strainFor > 0 then math.clamp((now - strainAt) / strainFor, 0, 1) else 1
			want = EDGES[#EDGES] + (STOP - EDGES[#EDGES]) * (1 - (1 - x) ^ 2)
			shake = if quiet then 0 else 2.5 * x * math.sin(clock * 60)
		elseif dropAt >= 0 then
			local x = (now - dropAt) / 0.28
			if x >= 1 then
				dropAt = -1
			else
				want = STOP + (want - STOP) * (1 - (1 - x) ^ 3)
			end
		end
		draw(math.clamp(want + shake, 0.5, 179.5))
		-- a loss: the pin goes berry and comes back
		if hurtAt >= 0 then
			local x = (now - hurtAt) / 0.5
			pin.ImageColor3 = C.bad:Lerp(WHITE, math.clamp(x, 0, 1))
			if x >= 1 then
				hurtAt = -1
			end
		end
		-- the fire breathes, the glow pulses (faster near the next rank)
		local breath = if quiet then 1 else 1 + 0.03 * math.sin(clock * 5) + 0.015 * math.sin(clock * 13)
		local side = 2 * FIRE_HALF * L.w * breath
		fire.Size, fireW.Size, fireHot.Size =
			UDim2.fromOffset(side, side), UDim2.fromOffset(side, side), UDim2.fromOffset(side, side)
		local _, _, p = RumbleRules.rank(shown)
		local hz = if p >= 0.85 and tier < #RANKS then 2.4 else 1.2
		glow.ImageTransparency = 1 - look.glow * (0.75 + 0.25 * math.sin(clock * hz * math.pi * 2))
		-- the flames behind the dial: swelling as it strains, a burst as it breaks, a grow on a rank-up
		if flare then
			local t = now - flareAt
			local k = 1
			if flare == "strain" then
				k = 1 + 0.5 * math.min(1, t / 0.5)
			else
				local peak = if flare == "burst" then 1.5 else 1.3
				k = if t < 0.12 then peak * t / 0.12 elseif t < 0.5 then peak - (peak - 1) * (t - 0.12) / 0.38 else 1
				if t >= 0.5 then
					flare = nil
				end
			end
			aura.scale(k)
		end
		local n = math.floor(shown + 0.5)
		if n ~= shownSet then
			shownSet = n
			setText.Text = `SET {n}`
		end
	end)

	-- The column down to the screen's bottom right corner, or up off the touch pad's PRESS while it is there.
	local rootH, tall, padUp = 900, 0, false
	local function seat()
		local from = rootH - (if padUp then L.padded else L.bottom) - tall
		root.Position = UDim2.new(1, -L.right, 0, math.max(L.top, from))
	end

	-- Place every piece for the layout L on a HUD root `rootH` design units tall.
	local function lay()
		local w = L.w
		local gh = w * ASPECT
		hub = HUB * w
		local y = gh + L.gap
		put(bar, w / 2, y + L.bar / 2, w * 0.9, L.bar)
		barText.TextSize = math.max(Style.MIN_TEXT, L.bar - 7)
		y += L.bar + L.gap + 2
		put(button, w / 2, y + L.button.Y / 2, L.button.X, L.button.Y)
		y += L.button.Y
		root.Size = UDim2.fromOffset(w, y)
		tall = y
		seat()
		plain.Position, plain.Size = UDim2.fromOffset(w / 2, gh * 0.08), UDim2.fromOffset(w * 0.94, gh * 0.78)
		face.Position, face.Size = UDim2.fromOffset(w / 2, 0), UDim2.fromOffset(w, gh)
		for _, b in { bandBase, bandFill, bandDim } do
			put(b, hub.X, hub.Y, 2 * BAND_HALF * w, 2 * BAND_HALF * w)
		end
		for _, f in { fire, fireW, fireHot, glint } do
			put(f, hub.X, hub.Y, 2 * FIRE_HALF * w, 2 * FIRE_HALF * w)
		end
		for _, p in { pin, ghost } do
			put(p, hub.X, hub.Y, 2 * PIN_LEN * w * PIN_ASPECT, 2 * PIN_LEN * w)
		end
		local mid = (R_IN + R_OUT) / 2 * w
		for i, l in letters do
			local r = math.rad((EDGES[i] + EDGES[i + 1]) / 2)
			put(l, hub.X + mid * math.cos(r), hub.Y - mid * math.sin(r), 2 * L.textNow, L.textNow + 4)
			edges[i].Thickness = if isCompact then 1.5 else 2
		end
		put(glow, hub.X, hub.Y - 0.1 * w, 2.4 * w, 2.4 * w) -- (the dot fills half its image)
		put(auraBox, w / 2, 0.3 * w, 0.62 * w, 2) -- its licks stand behind the dial and show over its rim
		put(emberBox, hub.X, hub.Y - 0.2 * w, 0.5 * w, 0.1 * w)
		put(boltBox, hub.X, hub.Y - R_OUT * w / 2, 2 * R_OUT * w, R_OUT * w)
		put(crackBox, hub.X, hub.Y - R_OUT * w / 2, 1.8 * R_OUT * w, R_OUT * w)
		put(rayBox, BADGE.X * w, BADGE.Y * w, 2 * BADGE_HALF * w, 2 * BADGE_HALF * w)
		put(badgeBox, BADGE.X * w, BADGE.Y * w, 2 * BADGE_HALF * w, 2 * BADGE_HALF * w)
		-- the numbers either side of the badge, under the dial's flat edge
		local ny = 0.64 * w
		put(setText, 0.2 * w, ny, 0.36 * w, L.text + 4)
		put(allText, 0.8 * w, ny, 0.36 * w, L.text + 4)
		setText.TextSize, allText.TextSize = L.text, L.text
	end

	local function lift(pad: boolean)
		padUp = pad
		seat()
	end

	local function compact(on: boolean, height: number)
		isCompact = on
		L, rootH = if on then PHONE else DESK, height
		lay()
		snap(if known then target else 0) -- (a relayout mid-moment: the value as it stands)
	end

	local function stop()
		known, armedOn, ahead = false, false, nil
		unleash(false)
		for _, c in fx:GetChildren() do
			c:Destroy()
		end
		callout = nil
		snap(0)
		charge(0, 0, false)
	end

	root.Destroying:Connect(function()
		conn:Disconnect()
		fx:Destroy()
	end)

	compact(false, 900) -- HudRumble's relayout sets the real height before the battle opens
	-- a picture loads only once it is drawn: the tinted fire would be missing at the first S
	task.spawn(function()
		ContentProvider:PreloadAsync({ face, bandBase, fire, fireW, fireHot, pin, badgeArt })
	end)
	charge(0, 0, false)

	return {
		root = root,
		button = button,
		set = set,
		charge = charge,
		armed = function(on: boolean, titan: boolean)
			armedOn, titanOn = on, titan
			label()
		end,
		compact = compact,
		lift = lift,
		unleash = unleash,
		forecast = function(points: number?)
			ahead = if points and points >= 1 then points else nil
			paintAhead()
		end,
		score = score,
		rated = function()
			local name = RumbleRules.rank(target)
			if target < 1 then
				return
			end
			RumbleFx.punch(badgeBox, 1.3)
			float(
				`{name} SET · {math.floor(target + 0.5)}`,
				COLOUR[name]:Lerp(WHITE, 0.3),
				Vector2.new(L.w / 2, -4),
				L.float + 2,
				Vector2.new(0.5, 1)
			)
		end,
		stop = stop,
	}
end

return RumbleMeter
