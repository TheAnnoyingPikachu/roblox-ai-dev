--!strict
-- Rumble Turns' score meter (decision 0163; SHANNON 2026-12-06: "make the bar like a down to up bar that fills slowly
-- and changes colour and burns brighter with each rank of score", then "it shouldnt tell you the highest score and
-- when it reaches like S it should do a cool little animation and stuff of it breaking through the limit"): a Forge
-- tube down the right side, the rank badge on top and RUMBLE! beside it from S. It never names a rank above the one
-- reached (RumbleRules.stage): under S the tube is a ladder of D C B A S, S on top as if it were the limit; each climb
-- into S and every rank past it is a limit break (the full tube strains and cracks, then bursts: shards, flash,
-- shockwave, the new letter slammed in, a callout; bigger each rank), and the tube then shows a layer: the rank
-- reached full with its fire, the next rank's charge rising from the bottom under a locked "?". The fill climbs slowly
-- behind a lighter ghost; each rank has its colour and a bigger fire (flames out of the surface over the tube, a glow
-- behind it, embers, sparks, lightning). Ladder rank-ups flash and pop; a loss drains red, a lost rank shakes and dims
-- the badge, and a loss under a layer's base collapses to the stage below. Display only: the number is the server's
-- `b.rumble`. Moments queue and drop out when the meter is stopped; one RenderStepped drives the looks and idles when
-- nothing moves. Every pool is made once at its largest.
--
-- API: RumbleMeter.new(layer, onRumble) -> Meter (below: root, button, set, armed, compact, unleash, stop);
-- RumbleMeter.COLOUR[rank name] each rank's colour.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local RumbleRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RumbleRules"))
local Style = require(script.Parent:WaitForChild("Style"))
local RumbleFx = require(script.Parent:WaitForChild("RumbleFx"))
local RumbleArt = require(script.Parent:WaitForChild("RumbleArt"))

local C, N = Style.C, Style.N
local WHITE = Color3.new(1, 1, 1)
local DIM = Color3.fromRGB(120, 120, 120) -- the badge after a lost rank
local TOP, RANKS = RumbleRules.TOP, RumbleRules.RANKS
local _, S_TIER = RumbleRules.rank(RumbleRules.FULL) -- RUMBLE!'s first rank (S): the ladder's top, the first break
local TEX = RumbleFx.TEX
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

-- The glow behind the tube: four soft dots down it, the Hot dot at the surface and the badge's Halo, `size` tube
-- widths across, `least` their lowest transparency at the pulse's peak, `hz` pulses a second (0 steady) or a flicker.
type Glow = { size: number, least: number, hz: number, flicker: boolean? }
type Skin = {
	fill: { Color3 }, -- bottom to top; five mirrored keys scroll as a climbing shimmer
	clear: number?, -- the fill's transparency (D only)
	scroll: number,
	crown: RumbleFx.Flame?, -- licks out of the fill's surface (a layer's charge) over the tube, `crownW` tube widths
	crownW: number?,
	aura: RumbleFx.Flame?, -- taller licks behind the tube at the surface (a layer's top cap), `auraW` tube widths wide
	auraW: number?,
	embers: number?,
	ember: Color3?,
	sparks: number?,
	glow: Glow?,
	bolts: number?,
	boltEdge: Color3?,
}
local function fire(
	count: number,
	low: number,
	high: number,
	speed: number,
	clear: number,
	core: Color3,
	tip: Color3,
	width: number
): RumbleFx.Flame
	return {
		count = count,
		low = low,
		high = high,
		speed = speed,
		clear = clear,
		core = core,
		tip = tip,
		width = width,
	}
end
-- Every column only grows (or `clear` and `least` only fall) from D to ZZZ, so each rank burns brighter than the
-- last: C's flicker to S's purple blaze to ZZZ's gold storm; from S the full tube burns out of its top cap round the
-- badge. Sizes are desk units (the tube is 64 wide); a phone scales the flames by its `fx`.
local SKINS: { [string]: Skin } = {
	D = { fill = { COLOUR.D }, clear = 0.3, scroll = 0 },
	C = {
		fill = { hex("2F8CC4"), COLOUR.C, hex("9AD6F5") },
		scroll = 0,
		crown = fire(3, 8, 16, 3, 0.35, hex("E6F6FF"), COLOUR.C, 0.8),
		crownW = 1.1,
		embers = 2,
		ember = hex("BFE6FA"),
		glow = { size = 1.9, least = 0.8, hz = 0 },
	},
	B = {
		fill = { hex("3A9A3A"), COLOUR.B, hex("A6E59A") },
		scroll = 0,
		crown = fire(4, 12, 26, 3, 0.25, hex("E9FFE0"), COLOUR.B, 0.9),
		crownW = 1.3,
		embers = 3,
		ember = hex("C9F2C0"),
		glow = { size = 2.1, least = 0.7, hz = 0 },
	},
	A = {
		fill = { hex("D9821A"), COLOUR.A, hex("FFD98A") },
		scroll = 0,
		crown = fire(5, 18, 38, 3.5, 0.15, hex("FFF3C4"), COLOUR.A, 1),
		crownW = 1.5,
		aura = fire(4, 24, 48, 3.5, 0.25, hex("FFD98A"), hex("D9821A"), 1.1),
		auraW = 1.9,
		embers = 5,
		ember = N.gold,
		glow = { size = 2.2, least = 0.6, hz = 0.8 },
	},
	S = {
		fill = { N.main, N.edge, N.lilac, N.edge, N.main }, -- the old S's purple shimmer
		scroll = 0.5,
		crown = fire(6, 30, 64, 4, 0.05, WHITE, N.edge, 1.3),
		crownW = 1.9,
		aura = fire(8, 48, 96, 3.5, 0, N.lilac, N.main, 1.5),
		auraW = 2.4,
		embers = 8,
		ember = N.lilac,
		glow = { size = 3, least = 0.35, hz = 1.2 },
	},
	SS = {
		fill = { hex("8E2483"), COLOUR.SS, hex("F8B4F0"), COLOUR.SS, hex("8E2483") },
		scroll = 0.65,
		crown = fire(6, 36, 74, 4.5, 0, WHITE, COLOUR.SS, 1.35),
		crownW = 2,
		aura = fire(9, 56, 110, 4, 0, hex("F8B4F0"), hex("8E2483"), 1.6),
		auraW = 2.6,
		embers = 10,
		ember = hex("F8B4F0"),
		sparks = 3,
		glow = { size = 3.3, least = 0.3, hz = 1.4 },
	},
	SSS = {
		fill = { hex("A3122E"), COLOUR.SSS, hex("FFB3C0"), COLOUR.SSS, hex("A3122E") },
		scroll = 0.8,
		crown = fire(7, 42, 84, 5, 0, WHITE, COLOUR.SSS, 1.4),
		crownW = 2.2,
		aura = fire(10, 64, 124, 4.5, 0, hex("FFB3C0"), hex("A3122E"), 1.7),
		auraW = 2.8,
		embers = 12,
		ember = hex("FFB3C0"),
		sparks = 6,
		glow = { size = 3.6, least = 0.25, hz = 1.6 },
	},
	Z = {
		fill = { hex("0E8FA6"), COLOUR.Z, WHITE, COLOUR.Z, hex("0E8FA6") },
		scroll = 1.2,
		crown = fire(7, 48, 94, 6, 0, WHITE, COLOUR.Z, 1.45),
		crownW = 2.3,
		aura = fire(11, 72, 138, 5.5, 0, hex("C4FBFF"), hex("0E8FA6"), 1.8),
		auraW = 3,
		embers = 13,
		ember = hex("C4FBFF"),
		sparks = 8,
		glow = { size = 3.9, least = 0.2, hz = 0, flicker = true },
		bolts = 1,
		boltEdge = COLOUR.Z,
	},
	ZZ = {
		fill = { hex("3F8FC8"), COLOUR.ZZ, WHITE, COLOUR.ZZ, hex("3F8FC8") },
		scroll = 1.5,
		crown = fire(8, 54, 104, 6.5, 0, WHITE, hex("8ADFFF"), 1.5),
		crownW = 2.4,
		aura = fire(12, 80, 150, 6, 0, WHITE, hex("3F8FC8"), 1.9),
		auraW = 3.2,
		embers = 15,
		ember = WHITE,
		sparks = 10,
		glow = { size = 4.2, least = 0.15, hz = 0, flicker = true },
		bolts = 2,
		boltEdge = hex("8ADFFF"),
	},
	ZZZ = {
		fill = { C.accent, COLOUR.ZZZ, WHITE, COLOUR.ZZZ, C.accent },
		scroll = 1,
		crown = fire(9, 64, 120, 7, 0, WHITE, COLOUR.ZZZ, 1.6),
		crownW = 2.6,
		aura = fire(14, 96, 170, 7, 0, hex("FFF1B8"), C.accent, 2),
		auraW = 3.6,
		embers = 18,
		ember = N.gold,
		sparks = 14,
		glow = { size = 5, least = 0.05, hz = 1.4 },
		bolts = 3,
		boltEdge = C.hex,
	},
}
-- each limit break's sound and its speed, rising from S to ZZZ
local SOUND: { [string]: { id: string, speed: number } } = {
	S = { id = "hatch_high", speed = 1 },
	SS = { id = "hatch_high", speed = 1.15 },
	SSS = { id = "hatch_stat", speed = 1 },
	Z = { id = "hatch_epic", speed = 1 },
	ZZ = { id = "hatch_epic", speed = 1.12 },
	ZZZ = { id = "hatch_jackpot", speed = 1 },
}

-- The column down the right edge, in the HUD root's design units. The tube takes whatever height the screen leaves,
-- so one layout fits every desk and every phone.
local DESK = {
	right = 16, -- the column's right edge's inset
	top = 60,
	w = 164, -- letters to badge
	badge = 108, -- (its dark disc is 0.733 of it)
	gap = 2, -- badge to tube
	bottom = 240, -- the tube ends this far above the screen's bottom: clear of the GO coin and its chip
	minTube = 240,
	k = 0.6, -- the tube art's scale: 64 wide, caps 38
	tickW = 10,
	tickH = 3,
	labelW = 54,
	labelGap = 6,
	text = 18,
	textNow = 22,
	stroke = 2,
	letter = { 56, 42, 34 }, -- the badge letter's TextSize for 1, 2 and 3 letters
	button = Vector2.new(132, 46),
	buttonGap = 10,
	buttonText = 18,
	fx = 1, -- flames, bursts, rays and shakes scale by this
}
local PHONE = {
	right = 6,
	top = 48,
	w = 94,
	badge = 62,
	gap = 2,
	bottom = 124, -- clear of the touch pad's PRESS
	minTube = 140,
	k = 0.4,
	tickW = 5,
	tickH = 2,
	labelW = 30,
	labelGap = 3,
	text = 12, -- Style.MIN_TEXT
	textNow = 14,
	stroke = 1.5,
	letter = { 32, 24, 19 },
	button = Vector2.new(96, 40),
	buttonGap = 6,
	buttonText = 13,
	fx = 0.6,
}

-- How full the tube is at `v` in the stage it shows there (the ladder or that rank's layer).
local function frac(v: number): number
	local _, _, _, f = RumbleRules.stage(v)
	return f
end

-- `v` on the tube as the stage at `from` shows it: full when it is at or past that stage's top (a break to come).
local function reach(v: number, from: number): number
	local _, _, top = RumbleRules.stage(from)
	return if top and v >= RANKS[top].at then 1 else frac(v)
end

-- Self-check at load: every rank the rules list has a look, and every one from S its break's sound.
for _, r in RANKS do
	assert(SKINS[r.name] and COLOUR[r.name], `RumbleMeter: no look for rank {r.name}`)
	assert(r.at < RumbleRules.FULL or SOUND[r.name], `RumbleMeter: no limit break sound for rank {r.name}`)
end

-- A climb's time: slow, about 0.85 s a rank whatever the tube shows, never under 0.5 s.
local function legTime(a: number, b: number): number
	local function steps(v: number): number -- ranks up from D
		local _, t, p = RumbleRules.rank(v)
		return if t >= #RANKS then #RANKS - 1 else t - 1 + p
	end
	return math.clamp(0.45 + 3.5 * (steps(b) - steps(a)) / (#RANKS - 1), 0.5, 1.6)
end

-- A flame look scaled for a phone (`k` < 1): shorter and narrower licks.
local function sized(look: RumbleFx.Flame?, k: number): RumbleFx.Flame?
	if look == nil or k == 1 then
		return look
	end
	local s = table.clone(look)
	s.low, s.high, s.width = look.low * k, look.high * k, (look.width or 1) * k
	return s
end

export type Meter = {
	root: Frame,
	button: TextButton,
	-- a rise climbs leg by leg, breaking through at S and each rank past it; a fall above 0 is a loss, 0 empties
	set: (value: number, animate: boolean) -> (),
	armed: (on: boolean, titan: boolean) -> (), -- titan: one stands to join a ZZZ RUMBLE!
	compact: (on: boolean, height: number) -> (), -- height: the HUD root's design height; the meter places itself
	-- (go, later) while shown; onGo/onLater run when they are pressed (kept until replaced)
	unleash: (show: boolean, onGo: (() -> ())?, onLater: (() -> ())?) -> (TextButton?, TextButton?),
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

local function put(gui: GuiObject, x: number, y: number, w: number, h: number)
	gui.Position, gui.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
end

local function glowDot(parent: Instance, name: string, z: number): ImageLabel
	local g = Instance.new("ImageLabel")
	g.Name = name
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.BackgroundTransparency = 1
	g.Image = TEX.glow
	g.ImageTransparency = 1
	g.ZIndex = z
	g.Parent = parent
	return g
end

local function sequence(colours: { Color3 }): ColorSequence
	if #colours == 1 then
		return ColorSequence.new(colours[1])
	end
	local keys = {}
	for i, c in colours do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#colours - 1), c)
	end
	return ColorSequence.new(keys)
end

function RumbleMeter.new(layer: Frame, onRumble: () -> ()): Meter
	local L = DESK -- the layout shown (compact swaps it)
	local G = { tw = 0, th = 0, cx = 0, tx = 0, ty = 0, chY = 0, chW = 0, chH = 0 } -- lay()'s numbers

	local root = Instance.new("Frame")
	root.Name = "Meter"
	root.AnchorPoint = Vector2.new(1, 0)
	root.BackgroundTransparency = 1
	root.ZIndex = 2
	root.Parent = layer

	-- callouts, the ZZZ storm and the UNLEASH screen: over everything the battle shows
	local fx = Instance.new("Frame")
	fx.Name = "MeterFx"
	fx.Size = UDim2.fromScale(1, 1)
	fx.BackgroundTransparency = 1
	fx.ZIndex = 30
	fx.Parent = layer

	local body = Instance.new("Frame") -- what a big rank-up shakes (not root: compact moves root)
	body.Name = "Body"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundTransparency = 1
	body.ZIndex = 1
	body.Parent = root

	-- behind the tube: the glow, the Hot dot and the aura's licks
	local glows: { ImageLabel } = {}
	for i = 1, 4 do
		glows[i] = glowDot(body, `Glow{i}`, 1)
	end
	local hot = glowDot(body, "Hot", 1)
	local auraBox = frame(body, "AuraBox", 2)
	auraBox.AnchorPoint = Vector2.new(0.5, 0)

	-- the tube: plain frames show until the Forge picture loads and covers them
	local tubeBack = frame(body, "TubeBack", 3)
	tubeBack.BackgroundColor3, tubeBack.BackgroundTransparency = C.sand, 0
	Style.round(tubeBack, 999)
	Style.stroke(tubeBack, C.ink, 2)
	local channelBack = frame(body, "ChannelBack", 4)
	channelBack.BackgroundColor3, channelBack.BackgroundTransparency = Color3.fromRGB(48, 30, 51), 0 -- the art's plum
	Style.round(channelBack, 999)
	local tube = Instance.new("ImageLabel")
	tube.Name = "Tube"
	tube.AnchorPoint = Vector2.new(0.5, 0.5)
	tube.BackgroundTransparency = 1
	tube.Image = RumbleArt.ART.tube.id
	tube.ScaleType = Enum.ScaleType.Slice
	tube.SliceCenter = RumbleArt.ART.tube.slice :: Rect
	tube.ZIndex = 5
	tube.Parent = body

	-- the channel: a layer's full base, then the ghost, then the fill (a layer's charge), each clipped from the top,
	-- then the glass
	local channel = frame(body, "Channel", 6)
	Style.round(channel, 999) -- (RumbleFx.flash copies it)
	local baseFill = Style.frame(channel, UDim2.fromScale(1, 1), WHITE)
	baseFill.Name, baseFill.ZIndex, baseFill.BackgroundTransparency = "Base", 1, 0.2 -- a shade under its charge
	Style.round(baseFill, 999)
	local baseShade = Instance.new("UIGradient")
	baseShade.Rotation = -90
	baseShade.Parent = baseFill
	local function clip(name: string, z: number): (Frame, Frame)
		local c = Instance.new("Frame")
		c.Name = name
		c.AnchorPoint, c.Position = Vector2.new(0, 1), UDim2.fromScale(0, 1)
		c.BackgroundTransparency = 1
		c.ClipsDescendants = true
		c.ZIndex = z
		c.Parent = channel
		local f = Style.frame(c, UDim2.new(), WHITE)
		f.AnchorPoint, f.Position = Vector2.new(0, 1), UDim2.fromScale(0, 1)
		Style.round(f, 999)
		return c, f
	end
	local ghostClip, ghost = clip("GhostClip", 2)
	local fillClip, fill = clip("FillClip", 3)
	local shade = Instance.new("UIGradient")
	shade.Rotation = -90 -- key 0 at the bottom
	shade.Parent = fill
	local glass = Style.frame(channel, UDim2.new(0.2, 0, 1, -8), WHITE)
	glass.Name, glass.Position, glass.BackgroundTransparency, glass.ZIndex = "Glass", UDim2.new(0.14, 0, 0, 4), 0.72, 4
	Style.round(glass, 999)

	-- over the tube: the crown's licks out of the surface, free of the channel and wider than the tube
	local crownBox = frame(body, "CrownBox", 7)
	crownBox.AnchorPoint = Vector2.new(0.5, 0)

	-- the ticks and letters on the tube's left (the screen's edge is on its right), as many as the ladder's ranks:
	-- D C B A S, or a layer's rank at the bottom and the locked "?" on top
	local ticks: { Frame } = {}
	local labels: { TextLabel } = {}
	local edges: { UIStroke } = {}
	for i = 1, S_TIER do
		local t = Style.frame(body, UDim2.new(), C.sand)
		t.Name, t.AnchorPoint, t.ZIndex = `Tick{i}`, Vector2.new(1, 0.5), 8
		Style.stroke(t, C.ink, 1)
		ticks[i] = t
		local l = Instance.new("TextLabel")
		l.Name, l.AnchorPoint, l.ZIndex = `Label{i}`, Vector2.new(1, 0.5), 8
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.FredokaOne
		l.TextXAlignment = Enum.TextXAlignment.Right
		local edge = Instance.new("UIStroke") -- (on a label a UIStroke strokes its text)
		edge.Color = C.ink
		edge.Parent = l
		l.Parent = body
		labels[i], edges[i] = l, edge
	end

	-- over the tube: embers at the surface, sparks in the fill, lightning down the tube, a limit break's cracks
	local emberBox = frame(body, "EmberBox", 9)
	local sparkBox = frame(body, "SparkBox", 9)
	sparkBox.AnchorPoint = Vector2.new(0.5, 0)
	local boltBox = frame(body, "BoltBox", 9)
	local crackBox = frame(body, "CrackBox", 9)

	-- the badge on top, with its rays and halo behind (the halo under the crown, so a full tube's licks show)
	local rayBox = frame(body, "RayBox", 10)
	local halo = glowDot(body, "Halo", 6)
	local badgeBox = frame(body, "BadgeBox", 12) -- slams, shakes and dims as one
	local badgeBack = Style.frame(badgeBox, UDim2.fromScale(1, 1), C.sand)
	badgeBack.Name, badgeBack.ZIndex = "BadgeBack", 1
	Style.round(badgeBack, 999)
	Style.stroke(badgeBack, C.ink, 3)
	local function disc(name: string, colour: Color3, z: number): Frame -- the size of the art's dark disc
		local d = Style.frame(badgeBox, UDim2.fromScale(0.733, 0.733), colour)
		d.Name, d.AnchorPoint, d.Position, d.ZIndex = name, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), z
		Style.round(d, 999)
		return d
	end
	disc("DiscBack", Color3.fromRGB(34, 19, 40), 2)
	local badgeArt = Instance.new("ImageLabel")
	badgeArt.Name = "BadgeArt"
	badgeArt.Size = UDim2.fromScale(1, 1)
	badgeArt.BackgroundTransparency = 1
	badgeArt.Image = RumbleArt.ART.badge.id
	badgeArt.ScaleType = Enum.ScaleType.Fit
	badgeArt.ZIndex = 3
	badgeArt.Parent = badgeBox
	local tint = disc("Tint", WHITE, 4)
	local tintShade = Instance.new("UIGradient")
	tintShade.Rotation = 90
	tintShade.Color = ColorSequence.new(WHITE, Color3.new(0.55, 0.55, 0.55))
	tintShade.Parent = tint
	local letter = Instance.new("TextLabel")
	letter.Name = "Letter"
	letter.Size = UDim2.fromScale(1, 1)
	letter.BackgroundTransparency = 1
	letter.Font = Enum.Font.FredokaOne
	letter.ZIndex = 5
	letter.Parent = badgeBox
	local letterEdge = Instance.new("UIStroke")
	letterEdge.Name = "LetterEdge"
	letterEdge.Parent = letter
	local letterShade = Instance.new("UIGradient")
	letterShade.Name = "LetterShade"
	letterShade.Rotation = 90
	letterShade.Parent = letter

	local button = Style.button(root, "RUMBLE!", onRumble, "gold")
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.ZIndex = 16

	-- the pools, made once at their largest: a rank change only shows or hides
	local crown = RumbleFx.flames(crownBox, SKINS.ZZZ.crown :: RumbleFx.Flame)
	crown.set(nil)
	local aura = RumbleFx.flames(auraBox, SKINS.ZZZ.aura :: RumbleFx.Flame)
	aura.set(nil)
	local embers = RumbleFx.embers(emberBox, SKINS.ZZZ.embers :: number, WHITE)
	embers.set(0, WHITE)
	local sparks = RumbleFx.embers(sparkBox, SKINS.ZZZ.sparks :: number, WHITE, "spark")
	sparks.set(0, WHITE)
	local bolts = RumbleFx.bolts(boltBox, SKINS.ZZZ.bolts :: number, 0.09, WHITE)
	bolts.set(0, WHITE)

	-- state ------------------------------------------------------------------------------------------------
	local known, value = false, 0 -- the last value set (moments may still be catching up to it)
	local tier, progress = 1, 0 -- what is shown
	-- its stage (RumbleRules.stage): "ladder" or "layer" and the ranks at the tube's bottom and top (nil: none above)
	local view, bottomRank, topRank = "ladder", 1, S_TIER :: number?
	local skin = SKINS.D
	local armedOn, titanOn, isCompact = false, false, false
	local gen, free, busyUntil = 0, 0, 0 -- moments: generation, when the next may start, when the last ends
	local flare: string?, flareAt = nil :: string?, 0
	local glowK, glowWant, flickerAt, flicker = 0, 0, 0, 0.5
	-- the player's Reduce Motion (no shakes, storm, flicker or bolts), read once a set so a climb's holds and its
	-- breaks agree
	local quiet = false
	local drawn = false -- the frame loop has drawn the current look (it idles only then)
	local callout: TextLabel? = nil
	local screen: Frame? = nil -- the UNLEASH screen while it is up
	local moving: { [Instance]: Tween } = {}

	local function move(
		inst: Instance,
		seconds: number,
		goal: { [string]: any },
		dir: Enum.EasingDirection?,
		style: Enum.EasingStyle?
	)
		local was = moving[inst]
		if was then
			was:Cancel()
		end
		local t = TweenService:Create(
			inst,
			TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
			goal
		)
		moving[inst] = t
		t:Play()
	end
	local function halt()
		for _, t in moving do
			t:Cancel()
		end
		table.clear(moving)
	end
	local function later(seconds: number, fn: () -> ())
		local g = gen
		task.delay(seconds, function()
			if g == gen and root.Parent then
				fn()
			end
		end)
	end
	local function level(f: number): UDim2 -- a clip's size with the tube `f` full
		return UDim2.new(1, 0, 0, G.chH * math.clamp(f, 0, 1))
	end

	-- Place every piece for the layout L on a HUD root `rootH` design units tall.
	local function lay(rootH: number)
		local k = L.k
		G.th = math.max(L.minTube, rootH - L.top - L.badge - L.gap - L.bottom)
		G.tw, G.cx, G.ty = 106 * k, L.w - L.badge / 2, L.badge + L.gap -- the tube art is 106x512
		G.tx = G.cx - G.tw / 2
		-- its dark channel: x 24..82, y 26..485 of the art; the ends sit in the 9-slice caps, so they scale by k
		G.chY, G.chW, G.chH = G.ty + 26 * k, 58 * k, G.th - 53 * k
		root.Position = UDim2.new(1, -L.right, 0, L.top)
		root.Size = UDim2.fromOffset(L.w, G.ty + G.th)
		local mid = G.ty + G.th / 2
		put(tubeBack, G.cx, mid, G.tw, G.th)
		put(tube, G.cx, mid, G.tw, G.th)
		tube.SliceScale = k
		put(channelBack, G.cx, G.chY + G.chH / 2, G.chW, G.chH)
		put(channel, G.cx, G.chY + G.chH / 2, G.chW, G.chH)
		ghost.Size, fill.Size = UDim2.fromOffset(G.chW, G.chH), UDim2.fromOffset(G.chW, G.chH)
		for i, d in glows do
			d.Position = UDim2.fromOffset(G.cx, G.ty + G.th * (i - 0.5) / 4)
		end
		for i, t in ticks do
			local y = G.chY + G.chH * (1 - (i - 1) / (#ticks - 1)) -- equal steps: D at the bottom, S at the very top
			put(t, G.tx + 2, y, L.tickW * (if i == #ticks then 1.4 else 1) + 2, L.tickH) -- S's longer: RUMBLE! from it
			put(labels[i], G.tx - L.tickW - L.labelGap, y, L.labelW, L.textNow + 4)
			edges[i].Thickness = L.stroke
		end
		emberBox.Size = UDim2.fromOffset(G.tw * 1.4, 16)
		put(boltBox, G.cx, mid, G.tw + 16 * L.fx, G.th)
		put(rayBox, G.cx, L.badge / 2, L.badge, L.badge)
		put(badgeBox, G.cx, L.badge / 2, L.badge, L.badge)
		halo.Position = UDim2.fromOffset(G.cx, L.badge / 2)
		put(button, G.cx - L.badge / 2 - L.buttonGap, L.badge / 2, L.button.X, L.button.Y)
	end

	-- The surface's followers (mid-tween the fill's height is the tween's). In a layer the crown and embers ride the
	-- charge, where the badge does not hide them, and the aura, Hot dot and sparks burn the full tube from its top cap.
	local function follow()
		local y = G.chY + G.chH - fillClip.Size.Y.Offset
		local top = if view == "layer" then G.chY else y
		crownBox.Position = UDim2.fromOffset(G.cx, y)
		auraBox.Position = UDim2.fromOffset(G.cx, top)
		emberBox.Position = UDim2.fromOffset(G.cx, y)
		hot.Position = UDim2.fromOffset(G.cx, top)
		put(sparkBox, G.cx, top, G.tw + 24 * L.fx, math.max(G.chY + G.chH - top, 1))
	end

	local function label()
		local name = RANKS[tier].name
		button.Text = if armedOn
			then "RUMBLE! ON ✓"
			elseif tier == #RANKS and titanOn then "TITAN RUMBLE!"
			elseif tier <= S_TIER then "RUMBLE!"
			else `{name} RUMBLE!`
		button.TextSize = if #button.Text <= 9 then L.buttonText else math.max(Style.MIN_TEXT, L.buttonText - 3)
		button.TextWrapped = isCompact -- a phone's button is too narrow for "TITAN RUMBLE!" on one line
	end

	local function paintFace(name: string)
		local c = COLOUR[name]
		local thin = if isCompact then 0.7 else 1
		letter.Text = name
		letter.TextSize = L.letter[math.min(#name, 3)]
		tint.BackgroundColor3 = c
		if tier < S_TIER then
			letter.TextColor3 = c
			letterEdge.Color, letterEdge.Thickness = C.ink, 2.5 * thin
			letterShade.Enabled = false
			tint.BackgroundTransparency = 0.8
		else
			letter.TextColor3 = WHITE
			letterShade.Color = ColorSequence.new(WHITE, c:Lerp(WHITE, 0.45))
			letterShade.Enabled = true
			-- darkened, so ZZ's near-white letter still has an edge
			letterEdge.Color, letterEdge.Thickness = c:Lerp(Color3.new(), 0.35), 3 * thin
			tint.BackgroundTransparency = 0.55
		end
		halo.ImageColor3 = c:Lerp(WHITE, 0.35)
	end

	-- The ladder's D C B A S, or a layer's rank at the bottom under a locked "?" (none at the top rank). Reached
	-- ranks lit in their colours, the current one's letter white and bigger; the rest faded with their ink edge, so
	-- every letter reads over any scene.
	local function paintLabels()
		for i, l in labels do
			local r: number? = if view == "ladder" then i elseif i == 1 then bottomRank else nil
			local lock = r == nil and i == #labels and topRank ~= nil
			local on = r ~= nil or lock
			l.Visible, ticks[i].Visible = on, on
			local reached = r ~= nil and r <= tier
			local c = if r then COLOUR[RANKS[r].name] else C.sand
			local faint = if reached then 0 elseif lock then 0.2 else 0.4
			l.Text = if r then RANKS[r].name else "?"
			l.TextColor3 = if r == tier then WHITE else c
			l.TextSize = if r == tier then L.textNow else L.text
			l.TextTransparency, edges[i].Transparency = faint, faint
			ticks[i].BackgroundColor3 = if reached then c else C.sand
			ticks[i].BackgroundTransparency = faint
		end
	end

	-- On the ladder the rank's colours; in a layer the rank's full base under the next rank's charge.
	local function paintFill()
		local up = if view == "layer" then topRank else nil
		baseFill.Visible = view == "layer"
		baseShade.Color = sequence(skin.fill)
		shade.Color = sequence(if up then SKINS[RANKS[up].name].fill else skin.fill)
		shade.Offset, baseShade.Offset = Vector2.zero, Vector2.zero
		fill.BackgroundTransparency = if view == "layer" then 0 else skin.clear or 0
	end

	-- A flame look for the layout; in a layer, where licks can stand on the top cap, the back licks (1.3 times a lick)
	-- stay inside the column, under HudRumble's LEAVE just above it.
	local function look(f: RumbleFx.Flame?): RumbleFx.Flame?
		local s = sized(f, L.fx)
		local room = G.chY / 1.3
		if s == nil or view ~= "layer" or s.high <= room then
			return s
		end
		s = table.clone(s)
		s.high, s.low = room, math.min(s.low, room)
		return s
	end

	local function effects()
		local name = RANKS[tier].name
		crown.set(look(skin.crown))
		aura.set(look(skin.aura))
		crownBox.Size = UDim2.fromOffset(G.tw * (skin.crownW or 1), 2)
		auraBox.Size = UDim2.fromOffset(G.tw * (skin.auraW or 1), 2)
		if flare == nil then
			crown.scale(1)
			aura.scale(1)
		end
		embers.set(skin.embers or 0, skin.ember or WHITE)
		sparks.set(skin.sparks or 0, WHITE)
		bolts.set(if quiet then 0 else skin.bolts or 0, skin.boltEdge or WHITE)
		local g = skin.glow
		local tint2 = COLOUR[name]:Lerp(WHITE, 0.2)
		local size = if g then g.size else 1
		-- the dot fills half its image: each is `size` tube widths across and half the tube tall, so the four overlap
		for _, d in glows do
			d.ImageColor3, d.Size = tint2, UDim2.fromOffset(2 * G.tw * size, G.th * 0.9)
		end
		hot.ImageColor3, hot.Size = tint2:Lerp(WHITE, 0.3), UDim2.fromOffset(1.2 * G.tw * size, 1.2 * G.tw * size)
		halo.Size = UDim2.fromOffset(L.badge * 2 * (0.6 + 0.15 * size), L.badge * 2 * (0.6 + 0.15 * size))
		glowWant = if g then 1 else 0
		drawn = false
	end

	-- The tube at `v`: its stage, the fill's height and colours, and the letters (apply adds the badge and fire).
	local function stageAt(v: number)
		local name
		name, tier, progress = RumbleRules.rank(v)
		skin = SKINS[name]
		view, bottomRank, topRank = RumbleRules.stage(v)
		local climb = moving[fillClip] -- (a leg's last tween step would undo this)
		if climb then
			climb:Cancel()
			moving[fillClip] = nil
		end
		fillClip.Size = level(frac(v))
		paintFill()
		paintLabels()
	end

	-- Show `v` as it stands, with no moment.
	local function apply(v: number)
		halt()
		stageAt(v)
		ghostClip.Visible = false
		badgeArt.ImageColor3, letter.TextTransparency = WHITE, 0
		paintFace(RANKS[tier].name)
		effects()
		follow()
		label()
	end

	-- A "+N" or "-N" rising off the tube at `f` of its height.
	local function float(text: string, colour: Color3, f: number)
		local t = Instance.new("TextLabel")
		t.Name = "Plus"
		t.AnchorPoint = Vector2.new(0.5, 1)
		t.Position = UDim2.fromOffset(G.cx, G.chY + G.chH * (1 - f) - 4)
		t.Size = UDim2.fromOffset(80, 24)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextSize = if isCompact then 14 else 20
		t.TextColor3 = colour
		t.Text = text
		t.ZIndex = 20
		local edge = Style.stroke(t, C.ink, 2)
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		t.Parent = body
		TweenService:Create(t, TweenInfo.new(0.7), { Position = t.Position - UDim2.fromOffset(0, 20) }):Play()
		-- read it first, then fade: a half-faded white number over a solid outline reads as a brown smudge
		local fade = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.45)
		TweenService:Create(t, fade, { TextTransparency = 1 }):Play()
		TweenService:Create(edge, fade, { Transparency = 1 }):Play()
		task.delay(0.72, function()
			t:Destroy()
		end)
	end

	-- A limit break's callout: the rank slammed in over a LIMIT BREAK! ribbon, bigger each rank (`k` 1 at S).
	local function shout(name: string, k: number)
		if callout then
			callout:Destroy()
			callout = nil
		end
		if screen then -- the UNLEASH screen has its own ZZZ! up (a catching-up meter ranks up under it)
			return
		end
		local c = COLOUR[name]
		local o: RumbleFx.Words = {
			size = 96 + 12 * k,
			at = UDim2.fromScale(0.5, 0.26),
			top = if name == "S" then N.lilac else c:Lerp(WHITE, 0.55),
			bottom = if name == "S" then N.main else c,
			ribbon = "LIMIT BREAK!",
			rot = -4 - 1.5 * k,
		}
		if k == #RANKS - S_TIER + 1 then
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

	-- moments --------------------------------------------------------------------------------------------
	-- Rank `t` lands: the old letter pops off as the new one shows, the tube takes its stage (a break's layer starts
	-- empty) and the fire grows in (`how`: "grow", or "burst" past its size first). Returns the rank's colour.
	local function land(t: number, how: string): Color3
		local gone = letter:Clone()
		gone.Name, gone.ZIndex, gone.Parent = "Gone", 6, badgeBox
		local pop = Instance.new("UIScale")
		pop.Parent = gone
		TweenService:Create(pop, TweenInfo.new(0.12), { Scale = 1.6 }):Play()
		TweenService:Create(gone, TweenInfo.new(0.12), { TextTransparency = 1 }):Play()
		TweenService
			:Create(gone:FindFirstChildOfClass("UIStroke") :: UIStroke, TweenInfo.new(0.12), { Transparency = 1 })
			:Play()
		task.delay(0.14, function()
			gone:Destroy()
		end)
		stageAt(RANKS[t].at)
		paintFace(RANKS[t].name)
		label()
		flare, flareAt = how, os.clock()
		crown.scale(0)
		aura.scale(0)
		effects()
		return COLOUR[RANKS[t].name]
	end

	-- A rank-up on the ladder (C, B, A): the tube flashes, the tick's letter punches, sparks burst at the tick and
	-- round the badge, and the badge lands the new letter.
	local function rankUp(t: number)
		local c = land(t, "grow")
		RumbleFx.flash(channel, WHITE, 0.3, 0.3)
		RumbleFx.punch(labels[t], 1.6)
		RumbleFx.burst(
			body,
			UDim2.fromOffset(G.tx - L.tickW / 2, G.chY + G.chH * (1 - frac(RANKS[t].at))),
			c,
			6,
			28 * L.fx
		)
		RumbleFx.burst(rayBox, UDim2.fromScale(0.5, 0.5), c, 8, L.badge)
		if quiet then
			RumbleFx.punch(badgeBox, 1.15)
		else
			RumbleFx.slam(badgeBox, 1.5, 0.25)
		end
		Style.sound("tab")
	end

	-- How long a limit break into rank `t` holds the moments after it: S 0.9 s up to ZZZ 1.4 s.
	local function breakTime(t: number): number
		return if quiet then 0.45 else 0.8 + 0.1 * (t - S_TIER + 1)
	end

	-- A limit break into rank `t` (S and up), the tube full: it strains (a building shake, cracks of light across the
	-- glass and cap, the fire swelling), then bursts: shards fly, a white flash, a shockwave off the cap, the new
	-- letter slammed in with sparks and rays, the callout and its sound, and the next layer starts empty. Each rank's
	-- is bigger than the one below; ZZZ's whole tube erupts into the storm. Reduce Motion: a flash and the letter.
	-- `goal` is where the moment's ghost is headed.
	local function limitBreak(t: number, goal: number)
		local name = RANKS[t].name
		local k = t - S_TIER + 1 -- 1 at S .. 6 at ZZZ
		local c = COLOUR[name]
		local strain = if quiet then 0 else 0.35 + 0.05 * k
		local share = math.min(1, 0.3 + 0.12 * k) -- how much of the tube cracks, from the cap down
		put(crackBox, G.cx, G.ty + G.th * share / 2, G.tw, G.th * share)
		if not quiet then
			flare, flareAt = "strain", os.clock()
			RumbleFx.shake(body, (1.5 + 0.75 * k) * L.fx, strain, true)
			RumbleFx.cracks(crackBox, Vector2.new(G.tw, G.th * share), 2 + k, strain, c)
		end
		later(strain, function()
			land(t, if quiet then "grow" else "burst")
			if ghostClip.Visible then -- the rest of the climb, seen in the new layer
				ghostClip.Size = level(reach(goal, RANKS[t].at))
			end
			RumbleFx.flash(channel, WHITE, 0, 0.35)
			Style.sound(SOUND[name].id, SOUND[name].speed)
			if quiet then
				return
			end
			RumbleFx.shatter(crackBox, fx, { WHITE, c, c:Lerp(WHITE, 0.5), C.sand }, 6 + 4 * k)
			RumbleFx.flash(fx, WHITE, 0.9 - 0.08 * k, 0.3)
			RumbleFx.burst(body, UDim2.fromOffset(G.cx, G.chY), c, 6 + 2 * k, (40 + 16 * k) * L.fx)
			RumbleFx.burst(rayBox, UDim2.fromScale(0.5, 0.5), c, 8 + 2 * k, L.badge)
			RumbleFx.rays(rayBox, (130 + 30 * k) * L.fx, 0.8, c:Lerp(WHITE, 0.3))
			RumbleFx.slam(badgeBox, 1.8 + 0.15 * k, 0.35, -6 - 2 * k)
			RumbleFx.punch(labels[1], 1.6)
			RumbleFx.shake(body, (3 + 1.5 * k) * L.fx, 0.35)
			shout(name, k)
			if t == #RANKS then
				for i = 1, 3 do
					RumbleFx.burst(body, UDim2.fromOffset(G.cx, G.ty + G.th * i / 4), c, 6, 64 * L.fx)
				end
				storm()
			end
		end)
	end

	-- The ghost afresh for a moment, `f` of the tube full: a gain's fade still running from the moment before (it
	-- outlives its 0.15 s hold) is stopped, so it neither fades nor hides this one.
	local function ghostTo(colour: Color3, transparency: number, f: number)
		local fade = moving[ghost]
		if fade then
			fade:Cancel()
			moving[ghost] = nil
		end
		ghost.BackgroundColor3, ghost.BackgroundTransparency = colour, transparency
		ghostClip.Size, ghostClip.Visible = level(f), true
	end

	-- One leg of a gain from `from`: the ghost marks `goal`; the fill climbs to `to` over `d` s. A leg ending on a
	-- tick (`t` its rank) ranks up there, or from S climbs to the top and breaks through.
	local function rise(from: number, to: number, d: number, t: number?, goal: number, last: boolean)
		local breaks = t ~= nil and t >= S_TIER
		ghostTo(WHITE, 0.45, reach(goal, from))
		local f = if breaks then 1 else frac(to)
		move(fillClip, d, { Size = level(f) }, Enum.EasingDirection.InOut, Enum.EasingStyle.Sine)
		later(d, function()
			if t and breaks then
				limitBreak(t, goal)
			elseif t then
				rankUp(t)
			end
			Style.sound("hatch_tick", 1.2 + 0.05 * tier)
			if last then
				local _, _, p = RumbleRules.rank(goal)
				progress = p
				move(ghost, 0.25, { BackgroundTransparency = 1 })
				local fade = moving[ghost]
				later(0.25, function()
					if moving[ghost] == fade then -- (else the next moment has the ghost now)
						ghostClip.Visible = false
					end
				end)
			end
		end)
	end

	-- A loss (a Miss press, a hit let through): the lost part shows berry and drains; a lost rank also shakes and
	-- dims the badge, and the fire drops and grows back a size smaller. A loss under a layer's base collapses: the
	-- charge drains, then the stage below shows with the red draining from its top. Never a break.
	local function fall(from: number, v: number)
		local _, was = RumbleRules.rank(from)
		local _, now = RumbleRules.rank(v)
		local fromView, fromBottom = RumbleRules.stage(from)
		local toView, toBottom = RumbleRules.stage(v)
		local collapse = fromView ~= toView or fromBottom ~= toBottom
		ghostTo(C.bad, 0.15, frac(from))
		move(fillClip, 0.15, { Size = level(if collapse then 0 else frac(v)) }, Enum.EasingDirection.In)
		later(0.3, function()
			if collapse then
				stageAt(v)
				ghostTo(C.bad, 0.15, 1)
			end
			move(ghostClip, 0.35, { Size = level(frac(v)) })
		end)
		local n = math.floor(from - v + 0.5)
		if n >= 1 then -- (a share of a low meter can round to nothing: no "-0")
			float(`-{n}`, C.bad, frac(from))
		end
		local lost = now < was
		if lost then
			flare, flareAt = "die", os.clock()
			glowWant = 0
			badgeArt.ImageColor3, letter.TextTransparency = DIM, 0.45
			if not quiet then
				RumbleFx.shake(badgeBox, 6 * L.fx, 0.35)
			end
			Style.sound("hatch_spin", 0.8)
		end
		later(0.7, function()
			flare = nil
			apply(v)
			if lost then -- (apply lit the badge: dim it again and let it come back)
				badgeArt.ImageColor3, letter.TextTransparency = DIM, 0.45
				move(badgeArt, 0.35, { ImageColor3 = WHITE })
				move(letter, 0.35, { TextTransparency = 0 })
				flare, flareAt = "grow", os.clock()
				crown.scale(0)
				aura.scale(0)
			end
		end)
	end

	-- A drop to exactly 0 is the meter poured out (RUMBLE! spent it, a stage cleared, AGAIN), never a mistake: the
	-- fire leaps and goes out as the fill drains (a layer's base with it), with no shake and no dimming.
	local function empty()
		flare, flareAt = "die", os.clock()
		glowWant = 0
		ghostClip.Visible = false
		if view == "layer" then -- the whole tube drains as one: the fill takes the base's look, full
			view = "ladder"
			paintFill()
			fillClip.Size = level(1)
		end
		if not quiet then
			RumbleFx.flash(channel, WHITE, 0.2, 0.3)
		end
		move(fillClip, 0.5, { Size = level(0) }, Enum.EasingDirection.In)
		later(0.5, function()
			flare = nil
			apply(0)
		end)
	end

	local function queue(seconds: number, fn: () -> ())
		local now = os.clock()
		local at = math.max(now, free)
		free = at + seconds
		busyUntil = math.max(busyUntil, free + 0.2) -- the frame loop moves the followers for the whole moment
		if at <= now then
			fn()
		else
			later(at - now, fn)
		end
	end

	local function set(v: number, animate: boolean)
		v = math.clamp(v, 0, TOP)
		if known and v == value then
			return
		end
		quiet = GuiService.ReducedMotionEnabled
		if not known or not animate then
			known, value = true, v
			gen += 1
			free, flare = 0, nil
			apply(v)
			glowK = glowWant
			crown.scale(1)
			aura.scale(1)
			return
		end
		local from = value
		value = v
		if v < from then
			queue(if v == 0 then 0.6 else 0.8, function()
				if v == 0 then
					empty()
				else
					fall(from, v)
				end
			end)
			return
		end
		-- a gain, split at every tick it crosses: each leg a slow climb, a leg ending on a tick its rank-up or break
		local _, a = RumbleRules.rank(from)
		local _, b = RumbleRules.rank(v)
		local at, first = from, true
		local function leg(to: number, t: number?)
			local d = legTime(at, to) * (if free - os.clock() > 2 then 0.5 else 1) -- catching up: twice as fast
			local hold = if t == nil then 0.15 elseif t >= S_TIER then breakTime(t) else 0.45
			local opens, closes, start = first, to == v, at
			first = false
			queue(d + hold, function()
				if opens and v - from >= 5 then
					float(`+{math.floor(v - from + 0.5)}`, WHITE, reach(v, from))
				end
				rise(start, to, d, t, v, closes)
			end)
			at = to
		end
		for t = a + 1, b do
			leg(RANKS[t].at, t)
		end
		if v > at then
			leg(v, nil)
		end
	end

	-- the UNLEASH screen ---------------------------------------------------------------------------------
	local go: TextButton?, later2: TextButton? = nil, nil
	local pulse: UIScale? = nil
	local onGo: (() -> ())?, onLater: (() -> ())? = nil, nil
	local function unleash(show: boolean, goFn: (() -> ())?, laterFn: (() -> ())?): (TextButton?, TextButton?)
		onGo = goFn or onGo
		onLater = laterFn or onLater
		if not show then
			if screen then
				screen:Destroy()
				screen, go, later2, pulse = nil, nil, nil, nil
			end
			return nil, nil
		end
		if screen then
			return go, later2
		end
		if callout then -- the rank-up's own ZZZ! would sit over the screen's (it can still be up at the next plan)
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
		RumbleFx.words(s, "ZZZ!", {
			size = if isCompact then 110 else 160,
			at = UDim2.fromScale(0.5, 0.17),
			top = WHITE,
			mid = N.gold,
			bottom = C.accent,
			ribbon = if titanOn then "TITAN RUMBLE READY" else "ZZZ RUMBLE READY",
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
		screen, go, later2, pulse = s, g, l, beat
		return g, l
	end

	-- the frame loop ---------------------------------------------------------------------------------------
	local clock = 0
	local conn = RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		if pulse then
			pulse.Scale = 1.03 + 0.03 * math.sin(now * 7.5)
		end
		if not (layer.Visible and root.Visible) then
			return
		end
		local g = skin.glow
		local settled = math.abs(glowK - glowWant) < 0.01
		if
			drawn
			and now > busyUntil
			and flare == nil
			and skin.scroll == 0
			and (g == nil or (g.hz == 0 and not g.flicker and settled))
		then
			return -- D, C and a settled B: nothing moves here (RumbleFx runs their embers and licks)
		end
		drawn = true
		clock += dt
		if skin.scroll > 0 then -- the shimmer climbs (Offset is in the frame's own space: a falling Y moves it up)
			shade.Offset = Vector2.new(0, 1 - (clock * skin.scroll) % 2)
			baseShade.Offset = shade.Offset
		end
		-- glow: fades toward its rank's, pulses (twice as fast near the next rank), Z and ZZ flicker
		glowK = if settled then glowWant else glowK + (glowWant - glowK) * math.min(1, dt * 5)
		local seen = 1
		if g then
			local base = g.least
			if g.flicker and not quiet then
				if now >= flickerAt then
					flicker, flickerAt = math.random(), now + 0.06
				end
				base += 0.3 * flicker
			elseif g.flicker then
				base += 0.125
			elseif g.hz > 0 then
				local hz = g.hz * (if progress >= 0.85 and tier < #RANKS then 2 else 1)
				base += 0.25 * (0.5 - 0.5 * math.sin(clock * hz * math.pi * 2))
			end
			seen = 1 - (1 - base) * glowK
		end
		for _, d in glows do
			d.ImageTransparency = seen
		end
		halo.ImageTransparency = seen
		hot.ImageTransparency = if skin.crown then math.max(0, seen - 0.1) else 1
		-- the fire: swelling as a full tube strains, a burst as it breaks through, a grow on a ladder rank-up and after
		-- a loss, a flare and death on a fall
		if flare then
			local t = now - flareAt
			local k = 1
			if flare == "die" then
				k = if t < 0.15 then 1 + t / 0.15 else math.max(0, 2 * (1 - (t - 0.15) / 0.3))
			elseif flare == "strain" then
				k = 1 + 0.5 * math.min(1, t / 0.5)
			else
				local peak = if flare == "burst" then 1.5 else 1.3
				k = if t < 0.12 then peak * t / 0.12 elseif t < 0.5 then peak - (peak - 1) * (t - 0.12) / 0.38 else 1
				if t >= 0.5 then
					flare = nil
				end
			end
			crown.scale(k)
			aura.scale(k)
		end
		follow()
	end)

	local function compact(on: boolean, height: number)
		isCompact = on
		L = if on then PHONE else DESK
		lay(height)
		gen += 1 -- a relayout mid-moment would replay legs against new heights: drop them, show the value as it stands
		free, flare = 0, nil
		apply(if known then value else 0)
	end

	local function stop()
		gen += 1
		known, free, busyUntil, flare = false, 0, 0, nil
		armedOn = false
		unleash(false)
		for _, c in fx:GetChildren() do
			c:Destroy()
		end
		callout = nil
		apply(0)
		glowK = 0
	end

	root.Destroying:Connect(function()
		conn:Disconnect()
		fx:Destroy()
	end)

	compact(false, 900) -- HudRumble's relayout sets the real height before the battle opens

	return {
		root = root,
		button = button,
		set = set,
		armed = function(on: boolean, titan: boolean)
			armedOn, titanOn = on, titan
			label()
		end,
		compact = compact,
		unleash = unleash,
		stop = stop,
	}
end

return RumbleMeter
