--!strict
-- Rumble Turns' score meter (decision 0163; SHANNON 2026-12-06: "make the bar like a down to up bar that fills slowly
-- and changes colour and burns brighter with each rank of score"): a Forge tube down the right side, ten ranks at equal
-- steps (RumbleRules.RANKS), the rank badge on top and RUMBLE! beside it from S. The fill climbs slowly behind a
-- lighter ghost; each rank has its colour and a bigger fire (flames on the fill's surface and round the tube, embers,
-- sparks, lightning, glow). Rank-ups flash and pop, bigger at S, SSS, Z and ZZZ; a lost rank shakes and dims the badge.
-- Display only: the number is the server's `b.rumble`. Moments queue and drop out when the meter is stopped; one
-- RenderStepped drives the looks and idles when nothing moves. Every pool is made once at its largest.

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
local _, S_TIER = RumbleRules.rank(RumbleRules.FULL) -- the first rank with RUMBLE! (S)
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

-- The glow: four soft dots down the tube, the Hot dot at the surface and the badge's Halo, `size` tube widths
-- across, `least` their lowest transparency at the pulse's peak, `hz` pulses a second (0 steady) or a flicker.
type Glow = { size: number, least: number, hz: number, flicker: boolean? }
type Skin = {
	fill: { Color3 }, -- bottom to top; five mirrored keys scroll as a climbing shimmer
	clear: number?, -- the fill's transparency (D only)
	scroll: number,
	crown: RumbleFx.Flame?, -- licks on the fill's surface, inside the glass
	aura: RumbleFx.Flame?, -- licks behind the tube at the surface, `auraW` tube widths wide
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
	tip: Color3
): RumbleFx.Flame
	return { count = count, low = low, high = high, speed = speed, clear = clear, core = core, tip = tip }
end
-- Every column only grows (or `clear` and `least` only fall) from D to ZZZ, so each rank burns brighter than the
-- last. Sizes are desk units; a phone scales the flames by its `fx`.
local SKINS: { [string]: Skin } = {
	D = { fill = { COLOUR.D }, clear = 0.3, scroll = 0 },
	C = { fill = { hex("2F8CC4"), COLOUR.C, hex("9AD6F5") }, scroll = 0, embers = 2, ember = hex("BFE6FA") },
	B = {
		fill = { hex("3A9A3A"), COLOUR.B, hex("A6E59A") },
		scroll = 0,
		crown = fire(3, 6, 12, 3, 0.45, hex("E9FFE0"), COLOUR.B),
		embers = 3,
		ember = hex("C9F2C0"),
		glow = { size = 1.5, least = 0.82, hz = 0 },
	},
	A = {
		fill = { hex("D9821A"), COLOUR.A, hex("FFD98A") },
		scroll = 0,
		crown = fire(3, 10, 20, 3.5, 0.3, hex("FFF3C4"), COLOUR.A),
		embers = 5,
		ember = N.gold,
		glow = { size = 1.8, least = 0.72, hz = 0.8 },
	},
	S = {
		fill = { N.main, N.edge, N.lilac, N.edge, N.main }, -- the old S's purple shimmer
		scroll = 0.5,
		crown = fire(4, 16, 32, 4, 0.15, WHITE, N.edge),
		aura = fire(7, 26, 52, 3.5, 0.1, N.lilac, N.main),
		auraW = 1.6,
		embers = 7,
		ember = N.lilac,
		glow = { size = 2.3, least = 0.58, hz = 1.2 },
	},
	SS = {
		fill = { hex("8E2483"), COLOUR.SS, hex("F8B4F0"), COLOUR.SS, hex("8E2483") },
		scroll = 0.65,
		crown = fire(4, 20, 38, 4.5, 0.1, WHITE, COLOUR.SS),
		aura = fire(8, 32, 62, 4, 0.08, hex("F8B4F0"), hex("8E2483")),
		auraW = 1.8,
		embers = 9,
		ember = hex("F8B4F0"),
		sparks = 3,
		glow = { size = 2.6, least = 0.52, hz = 1.4 },
	},
	SSS = {
		fill = { hex("A3122E"), COLOUR.SSS, hex("FFB3C0"), COLOUR.SSS, hex("A3122E") },
		scroll = 0.8,
		crown = fire(5, 24, 44, 5, 0.05, WHITE, COLOUR.SSS),
		aura = fire(9, 40, 76, 4.5, 0.05, hex("FFB3C0"), hex("A3122E")),
		auraW = 2,
		embers = 11,
		ember = hex("FFB3C0"),
		sparks = 6,
		glow = { size = 3, least = 0.45, hz = 1.6 },
	},
	Z = {
		fill = { hex("0E8FA6"), COLOUR.Z, WHITE, COLOUR.Z, hex("0E8FA6") },
		scroll = 1.2,
		crown = fire(5, 26, 48, 6, 0, WHITE, COLOUR.Z),
		aura = fire(10, 46, 88, 5.5, 0, hex("C4FBFF"), hex("0E8FA6")),
		auraW = 2.1,
		embers = 12,
		ember = hex("C4FBFF"),
		sparks = 8,
		glow = { size = 3.3, least = 0.38, hz = 0, flicker = true },
		bolts = 1,
		boltEdge = COLOUR.Z,
	},
	ZZ = {
		fill = { hex("3F8FC8"), COLOUR.ZZ, WHITE, COLOUR.ZZ, hex("3F8FC8") },
		scroll = 1.5,
		crown = fire(5, 28, 54, 6.5, 0, WHITE, hex("8ADFFF")),
		aura = fire(10, 54, 100, 6, 0, WHITE, hex("3F8FC8")),
		auraW = 2.2,
		embers = 14,
		ember = WHITE,
		sparks = 10,
		glow = { size = 3.6, least = 0.32, hz = 0, flicker = true },
		bolts = 2,
		boltEdge = hex("8ADFFF"),
	},
	ZZZ = {
		fill = { C.accent, COLOUR.ZZZ, WHITE, COLOUR.ZZZ, C.accent },
		scroll = 1,
		crown = fire(6, 32, 60, 7, 0, WHITE, COLOUR.ZZZ),
		aura = fire(12, 64, 120, 7, 0, hex("FFF1B8"), C.accent),
		auraW = 2.5,
		embers = 18,
		ember = N.gold,
		sparks = 14,
		glow = { size = 4.2, least = 0.22, hz = 1.4 },
		bolts = 3,
		boltEdge = C.hex,
	},
}
-- the rank-ups with rays, a shake, the callout and their own sound (the number sizes the rays)
local BIG: { [string]: number } = { S = 1, SSS = 2, Z = 3, ZZZ = 4 }
local SOUND: { [string]: string } = { S = "hatch_high", SSS = "hatch_stat", Z = "hatch_epic", ZZZ = "hatch_jackpot" }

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

-- How full the tube is at score `v`: each step between two ranks the same height, whatever its points.
local function frac(v: number): number
	local _, tier, p = RumbleRules.rank(v)
	return if tier >= #RANKS then 1 else (tier - 1 + p) / (#RANKS - 1)
end

-- Self-check at load: every rank the rules list has a look, and the steps are equal.
for _, r in RANKS do
	assert(SKINS[r.name] and COLOUR[r.name], `RumbleMeter: no look for rank {r.name}`)
end
assert(
	frac(0) == 0 and frac(TOP) == 1 and math.abs(frac(RANKS[2].at) - 1 / (#RANKS - 1)) < 1e-9,
	"RumbleMeter: the tube's steps are not equal"
)

-- A climb's time: slow, about 0.85 s a step, never under 0.5 s.
local function legTime(a: number, b: number): number
	return math.clamp(0.45 + 3.5 * (frac(b) - frac(a)), 0.5, 1.6)
end

-- A flame look scaled for a phone (`k` < 1): shorter and narrower licks.
local function sized(look: RumbleFx.Flame?, k: number): RumbleFx.Flame?
	if look == nil or k == 1 then
		return look
	end
	local s = table.clone(look)
	s.low, s.high, s.width = look.low * k, look.high * k, k
	return s
end

export type Meter = {
	root: Frame,
	button: TextButton,
	set: (value: number, animate: boolean) -> (), -- a rise climbs leg by leg, a fall above 0 is a loss, 0 empties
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

	-- the channel: the crown's licks, then the ghost, then the fill, each clipped from the top, then the glass
	local channel = frame(body, "Channel", 6)
	Style.round(channel, 999) -- (RumbleFx.flash copies it)
	local crownClip = Instance.new("Frame")
	crownClip.Name = "CrownClip"
	crownClip.Size = UDim2.fromScale(1, 1)
	crownClip.BackgroundTransparency = 1
	crownClip.ClipsDescendants = true
	crownClip.ZIndex = 1
	crownClip.Parent = channel
	local crownBox = Instance.new("Frame")
	crownBox.Name = "CrownBox"
	crownBox.Size = UDim2.new(1, 0, 0, 2)
	crownBox.BackgroundTransparency = 1
	crownBox.Parent = crownClip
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

	-- a tick and a letter for every rank on the tube's left (the screen's edge is on its right)
	local ticks: { Frame } = {}
	local labels: { TextLabel } = {}
	for i, r in RANKS do
		local t = Style.frame(body, UDim2.new(), C.sand)
		t.Name, t.AnchorPoint, t.ZIndex = `Tick{i}`, Vector2.new(1, 0.5), 8
		Style.stroke(t, C.ink, 1)
		ticks[i] = t
		local l = Instance.new("TextLabel")
		l.Name, l.AnchorPoint, l.ZIndex = `Label{i}`, Vector2.new(1, 0.5), 8
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.FredokaOne
		l.Text = r.name
		l.TextXAlignment = Enum.TextXAlignment.Right
		local edge = Instance.new("UIStroke") -- (on a label a UIStroke strokes its text)
		edge.Color = C.ink
		edge.Parent = l
		l.Parent = body
		labels[i] = l
	end

	-- over the tube: embers at the surface, sparks in the fill, lightning down the tube
	local emberBox = frame(body, "EmberBox", 9)
	local sparkBox = frame(body, "SparkBox", 9)
	sparkBox.AnchorPoint = Vector2.new(0.5, 0)
	local boltBox = frame(body, "BoltBox", 9)

	-- the badge on top, with its rays and halo behind
	local rayBox = frame(body, "RayBox", 10)
	local halo = glowDot(body, "Halo", 11)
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
	local skin = SKINS.D
	local armedOn, titanOn, isCompact = false, false, false
	local gen, free, busyUntil = 0, 0, 0 -- moments: generation, when the next may start, when the last ends
	local flare: string?, flareAt = nil :: string?, 0
	local glowK, glowWant, flickerAt, flicker = 0, 0, 0, 0.5
	local quiet = false -- the player's Reduce Motion (no shakes, storm, flicker or bolts), read at each rank change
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
			local y = G.chY + G.chH * (1 - (i - 1) / (#RANKS - 1)) -- equal steps: D at the bottom, the top rank on top
			put(t, G.tx + 2, y, L.tickW * (if i == S_TIER then 1.4 else 1) + 2, L.tickH) -- S's longer: RUMBLE! from it
			put(labels[i], G.tx - L.tickW - L.labelGap, y, L.labelW, L.textNow + 4)
			local edge = labels[i]:FindFirstChildOfClass("UIStroke") :: UIStroke
			edge.Thickness = L.stroke
		end
		emberBox.Size = UDim2.fromOffset(G.chW * 1.6, 16)
		put(boltBox, G.cx, mid, G.tw + 16 * L.fx, G.th)
		put(rayBox, G.cx, L.badge / 2, L.badge, L.badge)
		put(badgeBox, G.cx, L.badge / 2, L.badge, L.badge)
		halo.Position = UDim2.fromOffset(G.cx, L.badge / 2)
		put(button, G.cx - L.badge / 2 - L.buttonGap, L.badge / 2, L.button.X, L.button.Y)
	end

	-- The surface's followers (mid-tween the fill's height is the tween's).
	local function follow()
		local h = fillClip.Size.Y.Offset
		local y = G.chY + G.chH - h
		crownBox.Position = UDim2.fromOffset(0, G.chH - h)
		auraBox.Position = UDim2.fromOffset(G.cx, y)
		emberBox.Position = UDim2.fromOffset(G.cx, y)
		hot.Position = UDim2.fromOffset(G.cx, y)
		put(sparkBox, G.cx, y, G.tw + 24 * L.fx, math.max(h, 1))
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

	-- Reached ranks lit in their colours, the current one's letter white and bigger, the rest faint.
	local function paintLabels()
		for i, r in RANKS do
			local c, reached = COLOUR[r.name], i <= tier
			ticks[i].BackgroundColor3 = if reached then c else C.sand
			ticks[i].BackgroundTransparency = if reached then 0 else 0.35
			local l = labels[i]
			l.TextColor3 = if i == tier then WHITE else c
			l.TextSize = if i == tier then L.textNow else L.text
			l.TextTransparency = if reached then 0 else 0.5
			local edge = l:FindFirstChildOfClass("UIStroke") :: UIStroke
			edge.Transparency = if reached then 0 else 0.6
		end
	end

	local function paintFill()
		shade.Color = sequence(skin.fill)
		shade.Offset = Vector2.zero
		fill.BackgroundTransparency = skin.clear or 0
	end

	local function effects()
		quiet = GuiService.ReducedMotionEnabled
		local name = RANKS[tier].name
		crown.set(sized(skin.crown, L.fx))
		aura.set(sized(skin.aura, L.fx))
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
		for _, d in glows do
			d.ImageColor3, d.Size = tint2, UDim2.fromOffset(2 * G.tw * size, G.th * 0.55) -- the dot fills half its image
		end
		hot.ImageColor3, hot.Size = tint2:Lerp(WHITE, 0.3), UDim2.fromOffset(1.2 * G.tw * size, 1.2 * G.tw * size)
		halo.Size = UDim2.fromOffset(L.badge * 2 * (0.6 + 0.2 * size), L.badge * 2 * (0.6 + 0.2 * size))
		glowWant = if g then 1 else 0
		drawn = false
	end

	-- Show `v` as it stands, with no moment.
	local function apply(v: number)
		halt()
		local name
		name, tier, progress = RumbleRules.rank(v)
		skin = SKINS[name]
		fillClip.Size = level(frac(v))
		ghostClip.Visible = false
		badgeArt.ImageColor3, letter.TextTransparency = WHITE, 0
		paintFill()
		paintFace(name)
		paintLabels()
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

	local function shout(name: string)
		if callout then
			callout:Destroy()
			callout = nil
		end
		if screen then -- the UNLEASH screen has its own ZZZ! up (a catching-up meter ranks up under it)
			return
		end
		local power = 1
		for _, k in RANKS do
			if k.name == name then
				power = k.power or 1
			end
		end
		local o: RumbleFx.Words = if name == "S"
			then { size = 110, at = UDim2.fromScale(0.5, 0.26), top = N.lilac, bottom = N.main, sub = "RUMBLE! READY" }
			elseif name == "SSS" then {
				size = 120,
				at = UDim2.fromScale(0.5, 0.26),
				top = hex("FFB3C0"),
				bottom = COLOUR.SSS,
				sub = `RUMBLE! x{power}`,
				rot = -8,
			}
			elseif name == "Z" then {
				size = 130,
				at = UDim2.fromScale(0.5, 0.26),
				top = WHITE,
				bottom = COLOUR.Z,
				sub = `RUMBLE! x{power}`,
				rot = -10,
			}
			else {
				size = 160,
				at = UDim2.fromScale(0.5, 0.26),
				top = WHITE,
				mid = COLOUR.ZZZ,
				bottom = C.accent,
				ribbon = if titanOn then "TITAN RUMBLE READY" else "ZZZ RUMBLE READY",
				hold = 1.6,
				rot = -12,
			}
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
	-- A rank-up: the tube flashes, the tick's letter punches, sparks burst at the tick and round the badge, the old
	-- letter pops off as the new one lands and the fire grows in. S, SSS, Z and ZZZ add rays, a shake, the callout
	-- and their sound; the top rank adds the storm.
	local function rankUp(t: number)
		local name = RANKS[t].name
		local c, big = COLOUR[name], BIG[name]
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
		tier, progress = t, 0
		skin = SKINS[name]
		paintFill()
		paintFace(name)
		paintLabels()
		label()
		flare, flareAt = if big and not quiet then "burst" else "grow", os.clock()
		crown.scale(0)
		aura.scale(0)
		effects()
		RumbleFx.flash(channel, WHITE, if big then 0 else 0.3, 0.3)
		RumbleFx.punch(labels[t], 1.6)
		RumbleFx.burst(
			body,
			UDim2.fromOffset(G.tx - L.tickW / 2, G.chY + G.chH * (1 - frac(RANKS[t].at))),
			c,
			6,
			28 * L.fx
		)
		RumbleFx.burst(rayBox, UDim2.fromScale(0.5, 0.5), c, if big then 12 else 8, L.badge)
		if quiet then
			RumbleFx.punch(badgeBox, 1.15)
		else
			RumbleFx.slam(badgeBox, if big then 2.2 else 1.5, if big then 0.35 else 0.25, if big then -12 else nil)
		end
		if big then
			RumbleFx.rays(rayBox, (150 + 30 * (big - 1)) * L.fx, 0.8, c:Lerp(WHITE, 0.3))
			if not quiet then
				RumbleFx.shake(body, (4 + 2 * big) * L.fx, 0.35)
			end
			shout(name)
			Style.sound(SOUND[name])
			if t == #RANKS and not quiet then
				storm()
			end
		else
			Style.sound(if name == "SS" or name == "ZZ" then "hatch_land" else "tab")
		end
	end

	-- The ghost afresh for a moment, up to `v`: a gain's fade still running from the moment before (it outlives its
	-- 0.15 s hold) is stopped, so it neither fades nor hides this one.
	local function ghostTo(colour: Color3, transparency: number, v: number)
		local fade = moving[ghost]
		if fade then
			fade:Cancel()
			moving[ghost] = nil
		end
		ghost.BackgroundColor3, ghost.BackgroundTransparency = colour, transparency
		ghostClip.Size, ghostClip.Visible = level(frac(v)), true
	end

	-- One leg of a gain: the ghost marks `goal`; the fill climbs to `to` (a tick when `t` is its rank) over `d` s.
	local function rise(to: number, d: number, t: number?, goal: number, last: boolean)
		ghostTo(WHITE, 0.45, goal)
		move(fillClip, d, { Size = level(frac(to)) }, Enum.EasingDirection.InOut, Enum.EasingStyle.Sine)
		later(d, function()
			if t then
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
	-- dims the badge, and the fire drops and grows back a size smaller.
	local function fall(from: number, v: number)
		local _, was = RumbleRules.rank(from)
		local _, now = RumbleRules.rank(v)
		ghostTo(C.bad, 0.15, from)
		move(fillClip, 0.15, { Size = level(frac(v)) }, Enum.EasingDirection.In)
		later(0.3, function()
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
	-- fire leaps and goes out as the fill drains, with no shake and no dimming.
	local function empty()
		flare, flareAt = "die", os.clock()
		glowWant = 0
		ghostClip.Visible = false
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
		-- a gain, split at every tick it crosses: each leg a slow climb, a leg ending on a tick its rank-up
		local _, a = RumbleRules.rank(from)
		local _, b = RumbleRules.rank(v)
		local at, first = from, true
		local function leg(to: number, t: number?)
			local d = legTime(at, to) * (if free - os.clock() > 2 then 0.5 else 1) -- catching up: twice as fast
			local hold = if t == nil then 0.15 elseif t == #RANKS then 1.4 elseif BIG[RANKS[t].name] then 0.9 else 0.45
			local opens, closes = first, to == v
			first = false
			queue(d + hold, function()
				if opens and v - from >= 5 then
					float(`+{math.floor(v - from + 0.5)}`, WHITE, frac(v))
				end
				rise(to, d, t, v, closes)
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
		-- the fire: a burst on a big rank-up, a grow on the others and after a loss, a flare and death on a fall
		if flare then
			local t = now - flareAt
			local k = 1
			if flare == "die" then
				k = if t < 0.15 then 1 + t / 0.15 else math.max(0, 2 * (1 - (t - 0.15) / 0.3))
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
