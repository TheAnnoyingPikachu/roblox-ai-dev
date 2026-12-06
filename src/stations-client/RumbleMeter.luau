--!strict
-- Rumble Turns' score meter (STATION-257, decision 0163; SHANNON, 2026-12-06: "full and all flaming and glowing
-- purple when you hit S and then when you reach enough score it should like shatter and reveal the SSS and then
-- again for the Z and the same goes for the ZZZ"). D C B A fill a capsule; S is the capsule full, on purple fire
-- and glowing; past S it cracks and shatters into SSS, Z and ZZZ, each louder than the last. Display only: the
-- number is the server's `b.rumble`, the ranks are `RumbleRules.rank`.
--
-- Laid out at desk size in a body that a UIScale shrinks for a phone. Moments (gain, ignite, shatter, fall)
-- queue 0.6 s apart and drop out when the meter is stopped; one RenderStepped drives the looks, idle below A.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local RumbleRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RumbleRules"))
local Style = require(script.Parent:WaitForChild("Style"))
local RumbleFx = require(script.Parent:WaitForChild("RumbleFx"))

local C, N = Style.C, Style.N
local WHITE = Color3.new(1, 1, 1)
local FULL, TOP, RANKS = RumbleRules.FULL, RumbleRules.TOP, RumbleRules.RANKS
local S_TIER = 5 -- the first rank with fire (S), and the shatters after it
local TEX = RumbleFx.TEX

local RumbleMeter = {}

-- Each rank's main colour (RumbleQte's mash ring uses it too).
RumbleMeter.COLOUR = {
	D = N.muted,
	C = C.info,
	B = C.good,
	A = C.accent,
	S = N.edge,
	SSS = C.bad,
	Z = C.info,
	ZZZ = N.gold,
} :: { [string]: Color3 }
local COLOUR = RumbleMeter.COLOUR

type Skin = {
	fill: { Color3 }, -- one colour: flat; five: a shimmer scrolling at `scroll` a second
	clear: number?,
	scroll: number,
	flame: RumbleFx.Flame?,
	glow: Color3?,
	pulse: number?, -- glow pulses a second; nil with a glow: it flickers (Z's plasma)
	bloom: number?, -- a purple halo this much bigger than the capsule
	embers: number?,
	ember: Color3?,
	sparks: boolean?,
	bolts: number?,
	boltEdge: Color3?,
}
local SKINS: { [string]: Skin } = {
	D = { fill = { N.muted }, clear = 0.4, scroll = 0 },
	C = { fill = { C.info }, scroll = 0 },
	B = { fill = { C.good }, scroll = 0 },
	A = { fill = { C.accent }, scroll = 0, embers = 3, ember = N.gold }, -- at the fill's edge, from 0.6 of A
	S = {
		fill = { N.main, N.edge, N.lilac, N.edge, N.main },
		scroll = 0.5,
		flame = { count = 14, low = 34, high = 58, core = N.lilac:Lerp(WHITE, 0.6), tip = N.main, speed = 3 },
		glow = N.edge,
		pulse = 1.2,
		bloom = 16,
		embers = 6,
		ember = N.lilac,
	},
	SSS = {
		fill = { C.bad, N.main, N.lilac, N.main, C.bad },
		scroll = 0.8,
		flame = { count = 16, low = 40, high = 70, core = WHITE, tip = C.bad, speed = 4.5 },
		glow = C.bad:Lerp(N.edge, 0.5),
		pulse = 1.6,
		embers = 10,
		ember = C.bad:Lerp(WHITE, 0.3),
		sparks = true,
	},
	Z = {
		fill = { N.main, C.info, WHITE, C.info, N.main },
		scroll = 1.2,
		flame = { count = 16, low = 36, high = 62, core = WHITE, tip = C.info, speed = 6 },
		glow = C.info,
		bolts = 2,
		boltEdge = C.info,
	},
	ZZZ = {
		fill = { C.accent, N.gold, WHITE, N.gold, C.accent },
		scroll = 1,
		flame = { count = 18, low = 46, high = 80, core = WHITE, tip = N.gold, speed = 7 },
		glow = N.gold,
		pulse = 1.4,
		bloom = 18,
		embers = 12,
		ember = N.gold,
		bolts = 3,
		boltEdge = C.hex,
	},
}
local BUTTON = { S = "RUMBLE!", SSS = "SSS RUMBLE!", Z = "Z RUMBLE!", ZZZ = "TITAN RUMBLE!" }
local SOUND = { SSS = "hatch_stat", Z = "hatch_epic", ZZZ = "hatch_jackpot" }

-- Desk layout, in the body's design units (a phone scales the body by PHONE).
local W, H = 640, 80
local PHONE = 420 / 640
local CAP = Vector2.new(440, 40)
local CAP_AT = Vector2.new(44 + 220, 16 + 20) -- the capsule's middle
local INNER = Vector2.new(434, 34) -- the fill's room inside the capsule's edge
local BADGE = 64
local STRIP_X, STRIP_Y, STRIP_W, STRIP_H, GAP = 54, 64, 430, 14, 6

export type Meter = {
	root: Frame,
	button: TextButton,
	set: (value: number, animate: boolean) -> (),
	armed: (on: boolean, titan: boolean) -> (), -- titan: one stands to join a ZZZ RUMBLE!
	compact: (on: boolean) -> (),
	-- (go, later) while shown; onGo/onLater run when they are pressed (kept until replaced)
	unleash: (show: boolean, onGo: (() -> ())?, onLater: (() -> ())?) -> (TextButton?, TextButton?),
	stop: () -> (),
}

local function frame(parent: Instance, name: string, size: Vector2, at: Vector2, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(at.X, at.Y)
	f.Size = UDim2.fromOffset(size.X, size.Y)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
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
	local root = Instance.new("Frame")
	root.Name = "Meter"
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Size = UDim2.fromOffset(W, H)
	root.BackgroundTransparency = 1
	root.ZIndex = 2
	root.Parent = layer

	-- shards, callouts and the UNLEASH screen: over everything the battle shows
	local fx = Instance.new("Frame")
	fx.Name = "MeterFx"
	fx.Size = UDim2.fromScale(1, 1)
	fx.BackgroundTransparency = 1
	fx.ZIndex = 30
	fx.Parent = layer

	local body = frame(root, "Body", Vector2.new(W, H), Vector2.new(W / 2, H / 2), 1)
	body.Position = UDim2.fromScale(0.5, 0.5)
	local fit = Instance.new("UIScale")
	fit.Parent = body

	-- behind the capsule: the soft glow, the halo, the flames
	-- the glow: three soft dots along the capsule make an even band (one stretched dot fades out at the ends);
	-- the dot fills half its image, so each image is twice the halo
	local glows: { ImageLabel } = {}
	for i = 1, 3 do
		local g = Instance.new("ImageLabel")
		g.Name = "Glow"
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.fromOffset(CAP_AT.X + (i - 2) * CAP.X * 0.36, CAP_AT.Y)
		g.Size = UDim2.fromOffset(CAP.X * 0.95, CAP.Y * 4.2)
		g.BackgroundTransparency = 1
		g.Image = TEX.glow
		g.ImageTransparency = 1
		g.ZIndex = 1
		g.Parent = body
		glows[i] = g
	end
	local bloom = frame(body, "Bloom", CAP, CAP_AT, 2)
	Style.round(bloom, 40)
	local bloomEdge = Style.stroke(bloom, N.edge, 14)
	bloomEdge.Transparency = 0.85
	local flameBox = frame(body, "FlameBox", CAP, CAP_AT, 3)
	local flames = RumbleFx.flames(flameBox, SKINS.S.flame :: RumbleFx.Flame)
	flames.set(nil)
	local rim = frame(body, "Rim", CAP + Vector2.new(4, 4), CAP_AT, 4)
	Style.round(rim, 22)
	Style.stroke(rim, N.gold, 2).Transparency = 0.4

	-- the capsule: an ink track whose fill is clipped to its width, so its leading edge is a clean cut
	local capsule = frame(body, "Capsule", CAP, CAP_AT, 5)
	Style.lip(capsule, 20)
	local track = Style.frame(capsule, UDim2.fromScale(1, 1), C.ink)
	track.ZIndex = 0
	Style.round(track, 20)
	Style.stroke(track, C.ink, 3)
	local function clip(name: string, z: number): (Frame, Frame)
		local c = Instance.new("Frame")
		c.Name = name
		c.Position = UDim2.fromOffset((CAP.X - INNER.X) / 2, (CAP.Y - INNER.Y) / 2)
		c.Size = UDim2.fromOffset(0, INNER.Y)
		c.BackgroundTransparency = 1
		c.ClipsDescendants = true
		c.ZIndex = z
		c.Parent = capsule
		local f = Style.frame(c, UDim2.fromOffset(INNER.X, INNER.Y), WHITE)
		f.ZIndex = z
		Style.round(f, 17)
		return c, f
	end
	local ghostClip, ghost = clip("Ghost", 1)
	ghost.BackgroundTransparency = 0.15
	local fillClip, fill = clip("Fill", 2)
	local shade = Instance.new("UIGradient")
	shade.Parent = fill
	local shine = Style.frame(capsule, UDim2.fromOffset(INNER.X - 16, INNER.Y * 0.4), WHITE)
	shine.Position = UDim2.fromOffset((CAP.X - INNER.X) / 2 + 8, (CAP.Y - INNER.Y) / 2 + 2)
	shine.BackgroundTransparency = 0.75
	shine.ZIndex = 3
	Style.round(shine, 7)
	local ticks: { Frame } = {}
	for i = 1, 3 do
		local t = Style.frame(capsule, UDim2.fromOffset(2, 16), C.ink)
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromOffset((CAP.X - INNER.X) / 2 + INNER.X * i / 4, CAP.Y / 2)
		t.BackgroundTransparency = 0.5
		t.ZIndex = 4
		ticks[i] = t
	end
	local crackBox = frame(capsule, "Cracks", CAP, CAP / 2, 5)

	-- over the capsule: embers, lightning, the flash
	local over = frame(body, "Over", CAP, CAP_AT, 6)
	Style.round(over, 20)
	local edgeBox = frame(over, "Edge", Vector2.new(16, CAP.Y), Vector2.new(0, CAP.Y / 2), 1)
	local edgeEmbers = RumbleFx.embers(edgeBox, 0, N.gold)
	local embers = RumbleFx.embers(over, 0, N.lilac)
	local sparks = RumbleFx.embers(over, 0, WHITE, "spark")
	local edgeRate = 0
	local bolts: RumbleFx.Bolts? = nil
	local boltsKey = ""

	-- the ladder past S: S→SSS, SSS→Z, Z→ZZZ, each in the colour of the rank it leads to
	local strip = Instance.new("Frame")
	strip.Name = "Ladder"
	strip.Position = UDim2.fromOffset(STRIP_X, STRIP_Y)
	strip.Size = UDim2.fromOffset(STRIP_W, STRIP_H)
	strip.BackgroundTransparency = 1
	strip.ZIndex = 5
	strip.Parent = body
	local legs: { { back: Frame, fill: Frame, label: TextLabel, colour: Color3 } } = {}
	local legW = (STRIP_W - 2 * GAP) / 3
	for i = 1, 3 do
		local name = RANKS[S_TIER + i].name
		local back, _, legFill = Style.track(strip, UDim2.fromOffset(legW, STRIP_H), COLOUR[name])
		back.Position = UDim2.fromOffset((i - 1) * (legW + GAP), 0)
		back.ZIndex = 5
		legFill.ZIndex = 5
		Style.stroke(back, C.ink, 2).Transparency = 0.3
		local label = Style.small(back, name, 12, WHITE, UDim2.new(1, -8, 1, 0))
		label.TextXAlignment = Enum.TextXAlignment.Right
		label.Position = UDim2.fromOffset(0, 0)
		label.ZIndex = 6
		Style.outline(label)
		legs[i] = { back = back, fill = legFill, label = label, colour = COLOUR[name] }
	end

	-- the rank badge on the capsule's left end, with its glow and rays behind it
	local BADGE_AT = Vector2.new(BADGE / 2, CAP_AT.Y)
	local rayBox = frame(body, "Rays", Vector2.new(BADGE, BADGE), BADGE_AT, 7)
	local halo = Instance.new("ImageLabel")
	halo.Name = "Halo"
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.fromScale(0.5, 0.5)
	halo.Size = UDim2.fromOffset(BADGE * 3.4, BADGE * 3.4)
	halo.BackgroundTransparency = 1
	halo.Image = TEX.glow
	halo.ImageTransparency = 1
	halo.ZIndex = 7
	halo.Parent = rayBox
	local badge = frame(body, "Badge", Vector2.new(BADGE, BADGE), BADGE_AT, 8)
	Style.lip(badge, BADGE / 2)
	local face = Style.frame(badge, UDim2.fromScale(1, 1), C.sand)
	face.ZIndex = 0
	Style.round(face, BADGE / 2)
	local faceEdge = Style.stroke(face, C.ink, 3)
	local letter = Instance.new("TextLabel")
	letter.Name = "Letter"
	letter.Size = UDim2.fromScale(1, 1)
	letter.BackgroundTransparency = 1
	letter.Font = Enum.Font.FredokaOne
	letter.TextSize = 40
	letter.ZIndex = 1
	letter.Parent = badge
	local letterEdge = Instance.new("UIStroke")
	letterEdge.Parent = letter
	local letterShade = Instance.new("UIGradient")
	letterShade.Rotation = 90
	letterShade.Parent = letter

	local button = Style.button(root, "RUMBLE!", onRumble, "gold", UDim2.fromOffset(124, 44))
	button.AnchorPoint = Vector2.new(0, 0.5)

	-- state ------------------------------------------------------------------------------------------------
	local known, value = false, 0 -- the last value set (moments may still be catching up to it)
	local tier, progress = 1, 0 -- what is shown
	local skin = SKINS.D
	local armedOn, titanOn, isCompact = false, false, false
	local gen, free, busyUntil = 0, 0, 0 -- moments: generation, when the next may start, when the last ends
	local flare: string?, flareAt = nil :: string?, 0
	local glowK, glowWant, flickerAt, flicker = 0, 0, 0, 0.5
	local jolt, joltAt = 0, 0
	local trembling = false
	local callout: TextLabel? = nil
	local screen: Frame? = nil -- the UNLEASH screen while it is up
	local moving: { [Instance]: Tween } = {}

	local function move(inst: Instance, seconds: number, goal: { [string]: any }, dir: Enum.EasingDirection?)
		local was = moving[inst]
		if was then
			was:Cancel()
		end
		local t = TweenService:Create(
			inst,
			TweenInfo.new(seconds, Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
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
	local function width(f: number): UDim2
		return UDim2.fromOffset(INNER.X * math.clamp(f, 0, 1), INNER.Y)
	end

	local function label()
		local name = RANKS[tier].name
		button.Text = if armedOn
			then "RUMBLE! ON ✓"
			elseif name == "ZZZ" and not titanOn then "ZZZ RUMBLE!"
			else (BUTTON :: { [string]: string })[name] or "RUMBLE!"
		button.TextSize = if #button.Text <= 9 then 18 elseif isCompact then 13 else 15
		button.TextWrapped = isCompact -- a phone's button is too narrow for "TITAN RUMBLE!" on one line
	end

	local function paintFace(name: string)
		local c = COLOUR[name]
		letter.Text = name
		letter.TextSize = if #name > 1 then 26 else 40
		if tier < S_TIER then
			face.BackgroundColor3, face.BackgroundTransparency = C.sand, 0
			faceEdge.Color, faceEdge.Thickness = C.ink, 3
			letter.TextColor3 = c
			letterEdge.Color, letterEdge.Thickness = C.ink, 2
			letterShade.Enabled = false
		else
			face.BackgroundColor3, face.BackgroundTransparency = N.glass, 0.05
			faceEdge.Color, faceEdge.Thickness = c, 4
			letter.TextColor3 = WHITE
			letterEdge.Color, letterEdge.Thickness = c, 3
			letterShade.Color = ColorSequence.new(WHITE, c:Lerp(WHITE, 0.45))
			letterShade.Enabled = true
		end
		halo.ImageColor3 = c:Lerp(WHITE, 0.35)
	end

	-- the cracks of the rank shown: two sets of three, generated once a rank, shown at 1/3 and 2/3 of it
	local crackSets: { { Frame } } = { {}, {} }
	local cracksOf = 0
	local function buildCracks()
		for _, set in crackSets do
			for _, f in set do
				f:Destroy()
			end
			table.clear(set)
		end
		cracksOf = tier
		if tier < S_TIER or tier >= #RANKS then
			return
		end
		local rng = Random.new(tier * 7919)
		local edge = COLOUR[RANKS[tier + 1].name]
		for s = 1, 2 do
			for j = 1, 3 do -- six slots along the capsule, the sets taking turns, so both spread end to end
				local slot = (j - 1) * 2 + s
				local top = rng:NextNumber() < 0.5
				local x = 30 + (CAP.X - 60) * (slot - 0.5) / 6 + rng:NextNumber(-20, 20)
				local p = Vector2.new(x, if top then 4 else CAP.Y - 4)
				local aim = if top then 90 else -90 -- in from the edge, then sideways along the capsule
				local along = if rng:NextNumber() < 0.5 then 0 else 180
				for i = 1, rng:NextInteger(3, 4) do
					local a = math.rad((if i == 1 then aim else along) + rng:NextNumber(-50, 50))
					local len = rng:NextNumber(10, 30)
					local q = p + Vector2.new(math.cos(a), math.sin(a)) * len
					q = Vector2.new(math.clamp(q.X, 6, CAP.X - 6), math.clamp(q.Y, 4, CAP.Y - 4))
					local f = RumbleFx.segment(crackBox, p, q, 2, WHITE)
					f.ZIndex = 5
					f.Visible = false
					Style.stroke(f, edge, 1)
					table.insert(crackSets[s], f)
					p = q
				end
			end
		end
	end
	local function showCracks(animate: boolean)
		for s, set in crackSets do
			local on = tier >= S_TIER and progress >= s / 3
			local was = #set > 0 and set[1].Visible
			for _, f in set do
				f.Visible = on
			end
			if on and not was and animate then
				Style.sound("hatch_tick", 0.7)
				jolt, joltAt = 2, os.clock()
				RumbleFx.shatter(capsule, fx, { COLOUR[RANKS[math.min(tier + 1, #RANKS)].name], WHITE }, 4)
			end
		end
	end

	-- the ladder: the legs before this rank full, its own at `progress`, the rest empty; gold and MAX at the top
	local function ladder(seconds: number)
		for i, leg in legs do
			local f = if tier >= S_TIER + i then 1 elseif tier == S_TIER + i - 1 then progress else 0
			local goal = { Size = UDim2.fromScale(f, 1) }
			if seconds > 0 then
				move(leg.fill, seconds, goal)
			else
				leg.fill.Size = goal.Size
			end
			local top = tier >= #RANKS
			leg.fill.BackgroundColor3 = if top then N.gold else leg.colour
			leg.label.Text = if top and i == 3 then "MAX" else RANKS[S_TIER + i].name
		end
		strip.Visible = true
	end

	local function effects()
		local lit = tier >= S_TIER
		local look = skin.flame
		flames.set(look)
		if flare == nil then
			flames.scale(1)
		end
		embers.set(if lit then skin.embers or 0 else 0, skin.ember or WHITE)
		sparks.set(if skin.sparks then 8 else 0, WHITE)
		if tier ~= 4 and edgeRate ~= 0 then
			edgeRate = 0
			edgeEmbers.set(0, N.gold)
		end
		local key = if skin.bolts then `{skin.bolts}{skin.boltEdge}` else ""
		if key ~= boltsKey then
			if bolts then
				bolts.stop()
				bolts = nil
			end
			if skin.bolts then
				bolts = RumbleFx.bolts(over, skin.bolts, 0.09, skin.boltEdge or C.info)
			end
			boltsKey = key
		end
		local tint = (skin.glow or WHITE):Lerp(WHITE, 0.2)
		for _, g in glows do
			g.ImageColor3 = tint
		end
		if skin.glow == nil then -- below A the frame loop idles: put them out here, or a stop or snap leaves them lit
			for _, g in glows do
				g.ImageTransparency = 1
			end
			halo.ImageTransparency = 1
		end
		glowWant = if skin.glow then 1 else 0
		bloom.Visible = skin.bloom ~= nil
		if skin.bloom then
			bloom.Size = UDim2.fromOffset(CAP.X + skin.bloom * 2 - 14, CAP.Y + skin.bloom * 2 - 14)
		end
		for _, t in ticks do
			t.Visible = not lit
		end
	end

	local function paintFill()
		shade.Color = sequence(skin.fill)
		shade.Offset = Vector2.zero
		fill.BackgroundTransparency = skin.clear or 0
	end

	-- Show `v` as it stands, with no moment.
	local function apply(v: number)
		halt()
		local name
		name, tier, progress = RumbleRules.rank(v)
		skin = SKINS[name]
		fillClip.Size = width(if tier >= S_TIER then 1 else v / FULL)
		ghostClip.Visible = false
		capsule.Visible, flameBox.Visible = true, true
		flames.freeze(false) -- a snap may land in a shatter's hit-stop
		if bolts then
			bolts.freeze(false)
		end
		paintFill()
		paintFace(name)
		effects()
		ladder(0)
		if cracksOf ~= tier then
			buildCracks()
		end
		showCracks(false)
		label()
	end

	local function float(plus: number)
		local x = if tier >= S_TIER
			then CAP_AT.X + CAP.X / 2 - 30
			else CAP_AT.X - CAP.X / 2 + 3 + INNER.X * value / FULL
		local t = Instance.new("TextLabel")
		t.Name = "Plus"
		t.AnchorPoint = Vector2.new(0.5, 1)
		t.Position = UDim2.fromOffset(math.min(x, CAP_AT.X + CAP.X / 2 - 20), CAP_AT.Y - CAP.Y / 2 - 2)
		t.Size = UDim2.fromOffset(80, 24)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextSize = 20
		t.TextColor3 = WHITE
		t.Text = `+{math.floor(plus + 0.5)}`
		t.ZIndex = 9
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
		if screen then -- the UNLEASH screen has its own ZZZ! up (a catching-up meter shatters under it)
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
				size = 110,
				at = UDim2.fromScale(0.5, 0.26),
				top = C.bad,
				bottom = N.lilac,
				sub = `RUMBLE! x{power}`,
				rot = -8,
			}
			elseif name == "Z" then {
				size = 130,
				at = UDim2.fromScale(0.5, 0.26),
				top = C.info,
				bottom = WHITE,
				sub = `RUMBLE! x{power}`,
				rot = -10,
			}
			else {
				size = 160,
				at = UDim2.fromScale(0.5, 0.26),
				top = WHITE,
				mid = N.gold,
				bottom = C.accent,
				ribbon = if titanOn then "TITAN RUMBLE READY" else "ZZZ RUMBLE READY",
				hold = 1.6,
				rot = -12,
			}
		if isCompact then -- smaller, and lower: a phone's meter reaches a quarter of the screen down
			o.size *= 0.7
			o.at = UDim2.fromScale(0.5, 0.36)
		end
		callout = RumbleFx.words(fx, `{name}!`, o)
	end

	-- moments --------------------------------------------------------------------------------------------
	local function gain(b: number)
		local was = tier
		local name
		name, tier, progress = RumbleRules.rank(b)
		if tier < S_TIER then
			ghostClip.Size, ghostClip.Visible = width(b / FULL), true
			ghost.BackgroundTransparency = 0.15
			later(0.15, function()
				move(fillClip, 0.35, { Size = width(b / FULL) })
			end)
			later(0.5, function()
				move(ghost, 0.2, { BackgroundTransparency = 1 })
			end)
			if tier ~= was then
				skin = SKINS[name]
				paintFill()
				paintFace(name)
				effects()
				RumbleFx.punch(badge, 1.3)
				Style.sound("tab")
			end
		else
			ladder(0.35)
			showCracks(true)
		end
		label()
		Style.sound("hatch_tick", 1.6)
	end

	local function ignite()
		ghostClip.Visible = false
		move(fillClip, 0.2, { Size = width(1) })
		RumbleFx.flash(over, WHITE, 0, 0.2)
		tier, progress = S_TIER, 0
		skin = SKINS.S
		paintFill()
		paintFace("S")
		flare, flareAt = "burst", os.clock()
		flames.scale(0)
		effects()
		glowK = 0
		ladder(0)
		buildCracks()
		showCracks(false)
		label()
		RumbleFx.slam(badge, 2.2, 0.35, -12)
		RumbleFx.burst(rayBox, UDim2.fromScale(0.5, 0.5), N.edge, 8, BADGE)
		RumbleFx.rays(rayBox, 150, 0.8, N.lilac)
		shout("S")
		Style.sound("hatch_high")
	end

	local function shatter(to: number)
		local old = skin
		-- hit-stop: the fire holds, every crack runs and turns white, the meter jumps
		flames.freeze(true)
		if bolts then
			bolts.freeze(true)
		end
		for _, set in crackSets do
			for _, f in set do
				f.Visible = true
				(f:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = WHITE
			end
		end
		RumbleFx.punch(root, 1.08)
		Style.sound("hatch_land")
		later(0.06, function()
			local colours = { old.fill[1], old.fill[2] or old.fill[1], old.fill[3] or old.fill[1], WHITE }
			RumbleFx.shatter(capsule, fx, colours, 18)
			RumbleFx.flash(over, WHITE, 0, 0.25)
			capsule.Visible, flameBox.Visible = false, false
			glowK = 0.3
			RumbleFx.shake(body, 7, 0.35) -- (not root: relayout moves root, and a shake puts back where it began)
			if to >= #RANKS then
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
		end)
		later(0.1, function()
			local name = RANKS[to].name
			local gone = letter:Clone()
			gone.Name = "Gone"
			gone.ZIndex = 2
			gone.Parent = badge
			tier, progress = to, 0
			skin = SKINS[name]
			paintFill()
			paintFace(name)
			flames.freeze(false)
			flare, flareAt = "grow", os.clock()
			flames.scale(0)
			effects()
			buildCracks()
			showCracks(false)
			ladder(0.2)
			label()
			capsule.Visible, flameBox.Visible = true, true
			RumbleFx.slam(capsule, 0.9, 0.3)
			RumbleFx.burst(rayBox, UDim2.fromScale(0.5, 0.5), COLOUR[name], 10, BADGE)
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
			RumbleFx.slam(badge, 2.4, 0.35, -15)
			RumbleFx.rays(rayBox, 150 + 30 * (to - S_TIER), 0.8, COLOUR[name]:Lerp(WHITE, 0.3))
			Style.sound((SOUND :: { [string]: string })[name] or "hatch_stat")
		end)
		later(0.15, function()
			shout(RANKS[to].name)
		end)
	end

	local function fall(v: number)
		flare, flareAt = "die", os.clock()
		glowWant = 0
		Style.sound("hatch_spin", 0.8)
		ghostClip.Visible = false
		local _, t = RumbleRules.rank(v)
		move(fillClip, 0.5, { Size = width(if t >= S_TIER then 1 else v / FULL) }, Enum.EasingDirection.In)
		for _, leg in legs do
			move(leg.fill, 0.5, { Size = UDim2.fromScale(0, 1) }, Enum.EasingDirection.In)
		end
		later(0.5, function()
			flare = nil
			apply(v)
		end)
	end

	local function queue(seconds: number, fn: () -> ())
		local now = os.clock()
		local at = math.max(now, free)
		free = at + seconds
		busyUntil = math.max(busyUntil, at + 1.2)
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
			flames.scale(1)
			return
		end
		local from = value
		value = v
		if v < from then
			queue(0.6, function()
				fall(v)
			end)
			return
		end
		local plus = v - from
		local function q(seconds: number, fn: () -> ())
			local shown = plus
			plus = 0
			queue(seconds, function()
				fn()
				if shown >= 5 then
					float(shown)
				end
			end)
		end
		local _, a = RumbleRules.rank(from)
		local _, b = RumbleRules.rank(v)
		if b < S_TIER then
			q(0.5, function()
				gain(v)
			end)
			return
		end
		local at = from
		if a < S_TIER then
			q(0.6, ignite)
			at = FULL
		end
		for t = math.max(a, S_TIER) + 1, b do
			q(0.6, function()
				shatter(t)
			end)
			at = RANKS[t].at
		end
		if v > at then
			q(0.5, function()
				gain(v)
			end)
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
		if callout then -- the shatter's own ZZZ! would sit over the screen's (it can still be up at the next plan)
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
		if not (layer.Visible and root.Visible) or (tier < 4 and now > busyUntil) then
			return
		end
		clock += dt
		if skin.scroll > 0 then
			shade.Offset = Vector2.new((clock * skin.scroll) % 2 - 1, 0)
		end
		-- glow: fades toward its rank's, pulses (twice as fast about to crack), Z flickers
		glowK += (glowWant - glowK) * math.min(1, dt * 5)
		local base = 1
		if skin.glow then
			if skin.pulse then
				local hz = skin.pulse * (if progress >= 0.85 and tier < #RANKS then 2 else 1)
				base = 0.12 + 0.3 * (0.5 + 0.5 * math.sin(clock * hz * math.pi * 2))
			else
				if now >= flickerAt then
					flicker, flickerAt = 0.1 + 0.4 * math.random(), now + 0.06
				end
				base = flicker
			end
		end
		local seen = 1 - (1 - base) * glowK
		for _, g in glows do
			g.ImageTransparency = seen
		end
		halo.ImageTransparency = 1 - (1 - base) * glowK
		bloomEdge.Transparency = 1 - 0.15 * glowK
		-- flames: a burst on ignite, a grow after a shatter, a flare and death on a fall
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
			flames.scale(k)
		end
		-- about to crack: the capsule trembles; a crack jolts it
		local amp = if tier >= S_TIER and tier < #RANKS and progress >= 0.85 then 1.5 else 0
		if jolt > 0 then
			local j = 1 - (now - joltAt) / 0.15
			if j <= 0 then
				jolt = 0
			else
				amp += jolt * j
			end
		end
		if amp > 0 then
			capsule.Position =
				UDim2.fromOffset(CAP_AT.X + (math.random() * 2 - 1) * amp, CAP_AT.Y + (math.random() * 2 - 1) * amp)
			trembling = true
		elseif trembling then
			capsule.Position = UDim2.fromOffset(CAP_AT.X, CAP_AT.Y)
			trembling = false
		end
		-- A's embers ride the fill's leading edge from 0.6 of the way
		if tier == 4 then
			edgeBox.Position = UDim2.fromOffset((CAP.X - INNER.X) / 2 + fillClip.Size.X.Offset, CAP.Y / 2)
			local r = if progress >= 0.6 then 3 else 0
			if r ~= edgeRate then
				edgeRate = r
				edgeEmbers.set(r, N.gold)
			end
		end
	end)

	local function compact(on: boolean)
		isCompact = on
		root.Size = if on then UDim2.fromOffset(math.floor(W * PHONE), 56) else UDim2.fromOffset(W, H)
		fit.Scale = if on then PHONE else 1
		button.Size = if on then UDim2.fromOffset(92, 44) else UDim2.fromOffset(124, 44)
		button.Position = if on
			then UDim2.fromOffset(326, 28 + (CAP_AT.Y - H / 2) * PHONE)
			else UDim2.fromOffset(500, CAP_AT.Y)
		for _, leg in legs do
			leg.label.Visible = not on
		end
		label()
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

	compact(false)
	apply(0)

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
