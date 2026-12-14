--!strict
-- The presses' look in Rumble Turns (STATION-259, the Forge concepts s_meter_qte and s_moments): the ring with its
-- GOOD and PERFECT bands and the flame chain badge, the fire bar of Defence's Stop, the arrow combo, the RUMBLE!
-- button, CHAIN xN, the grade pops, a card's power-attack intro, BLOCK!, THEIR TURN: DODGE! with its queue, and the
-- touch pad. It only draws: HudRumble keeps every timing loop and calls a widget's draw with x = t/mark
-- (1 on the mark), so the bands are drawn from the very windows RumbleRules.judge grades by. It starts no loop of
-- its own; RumbleFx's effects end with their gui. A press counts as the finger or the mouse button goes down, on the
-- pad, the mash button or anywhere on the stage (QA sweep, RUM-2 and RUM-17).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RumbleRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RumbleRules"))
local Style = require(script.Parent:WaitForChild("Style"))
local RumbleFx = require(script.Parent:WaitForChild("RumbleFx"))
local RumbleArt = require(script.Parent:WaitForChild("RumbleArt"))

local N, C = Style.N, Style.C
local WHITE = Color3.new(1, 1, 1)
local FONT = Enum.Font.FredokaOne
local CENTRE, MID = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
local TURN = { right = 0, down = 90, left = 180, up = 270 } :: { [string]: number }
local STARS = { "★", "★★", "★★★" }
local GRADE = {
	perfect = { text = "PERFECT!", colour = N.gold, sound = "claim", pitch = 1.2 },
	great = { text = "GREAT", colour = N.lilac, sound = "press", pitch = 1.15 },
	good = { text = "GOOD", colour = WHITE, sound = "press", pitch = 1 },
	miss = { text = "MISS", colour = C.bad, sound = "denied", pitch = 1 },
} :: { [string]: { text: string, colour: Color3, sound: string, pitch: number } }
local MARK = 220 -- the ring's diameter on the mark
local CLOSE = 200 -- how much wider it starts
local CAP = 84 -- the key cap, and the least any disc or the closing ring gets
local RED = Color3.fromRGB(226, 46, 36) -- the concepts' red: the palette's berry reads pink on fire and RUMBLE!
local WINDOW = RumbleRules.WINDOW :: { [string]: number }

type RingO = { key: string?, wide: number, mark: number, foe: boolean?, block: boolean?, chain: number? }
type StopO = { wide: number, mark: number, hold: boolean? } -- `hold`: keep it down, let go in the gold
type MashO = { title: string, goal: number, colour: Color3, bolts: boolean? }
type IntroO = { title: string, colour: Color3, stars: number, wasted: string? }
export type Combo = { draw: (seconds: number) -> (), hit: (i: number) -> (), wrong: (i: number) -> () }
export type Mash = { draw: (seconds: number) -> (), count: (n: number) -> () }
export type Qte = {
	root: Frame,
	title: (text: string?) -> (),
	hint: (text: string?) -> (),
	ring: (o: RingO) -> (x: number) -> (),
	stop: (o: StopO) -> (x: number) -> (),
	combo: (keys: { string }) -> Combo,
	mash: (o: MashO) -> Mash,
	grade: (g: string, fix: boolean?, run: number?, paid: boolean?) -> (),
	chain: (n: number, need: number?, stars: number?) -> (),
	intro: (o: IntroO) -> (),
	words: (text: string, colour: Color3, seconds: number?) -> (),
	dodge: (k: number?, n: number?, line: string?) -> (),
	queue: (kinds: { string }, at: number) -> (),
	clear: () -> (),
	compact: (on: boolean) -> (),
}

local RumbleQte = {}

local function tween(
	inst: Instance,
	seconds: number,
	props: { [string]: any },
	style: Enum.EasingStyle?,
	delay: number?
): Tween
	local t = TweenService:Create(
		inst,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, delay or 0),
		props
	)
	t:Play()
	return t
end

local function frame(parent: Instance, size: UDim2, at: UDim2, colour: Color3?, z: number?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint, f.Position, f.Size, f.BorderSizePixel = CENTRE, at, size, 0
	f.BackgroundColor3 = colour or WHITE
	f.BackgroundTransparency = if colour then 0 else 1
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end

-- Centred FredokaOne; `edge` outlines the letters in ink (a UIStroke on a label strokes its text).
local function word(parent: Instance, text: string, size: number, colour: Color3, edge: number?, at: UDim2?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Font, l.Text, l.TextSize, l.TextColor3 = 1, FONT, text, size, colour
	l.AnchorPoint, l.Position, l.Size = CENTRE, at or MID, UDim2.fromOffset(0, size)
	l.AutomaticSize = Enum.AutomaticSize.X
	if edge then
		local s = Instance.new("UIStroke")
		s.Color, s.Thickness, s.LineJoinMode = C.ink, edge, Enum.LineJoinMode.Round
		s.Parent = l
	end
	l.Parent = parent
	return l
end

local function gradient(parent: Instance, colours: { Color3 }, rotation: number): UIGradient
	local keys = {}
	for i, c in colours do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / (#colours - 1), c))
	end
	local g = Instance.new("UIGradient")
	g.Color, g.Rotation = ColorSequence.new(keys), rotation
	g.Parent = parent
	return g
end

local function disc(parent: Instance, d: number, colour: Color3, z: number, at: UDim2?): Frame
	local f = frame(parent, UDim2.fromOffset(d, d), at or MID, colour, z)
	Style.round(f, 999)
	return f
end

-- A soft glow behind something (Roblox's own particle dot, tinted).
local function glow(parent: Instance, size: number, colour: Color3, at: UDim2, see: number): ImageLabel
	local g = Instance.new("ImageLabel")
	g.BackgroundTransparency, g.Image, g.ImageColor3, g.ImageTransparency = 1, RumbleFx.TEX.glow, colour, see
	g.AnchorPoint, g.Position, g.Size, g.ZIndex = CENTRE, at, UDim2.fromOffset(size, size), 0
	g.Parent = parent
	return g
end

-- A chunky arrow from three bars (a font's arrow is thin), `size` across, pointing `key`.
local function arrow(parent: Instance, key: string, size: number, colour: Color3): Frame
	local a = frame(parent, UDim2.fromOffset(size, size), MID, nil, 2)
	a.Rotation = TURN[key] or 0
	local thick, tip, head = size * 0.24, size * 0.4, size * 0.52
	local o = head / (2 * math.sqrt(2))
	for _, b in { { -size * 0.04, 0, size * 0.8, 0 }, { tip - o, -o, head, 45 }, { tip - o, o, head, -45 } } do
		local bar = frame(a, UDim2.fromOffset(b[3], thick), UDim2.new(0.5, b[1], 0.5, b[2]), colour, 2)
		bar.Rotation = b[4]
		Style.round(bar, 999)
	end
	return a
end

-- A sand key cap with the ink outline and drop shadow (content parented to it sits on its face).
local function cap(parent: Instance, size: number, at: UDim2?, z: number?): Frame
	local c = Style.card(parent, UDim2.fromOffset(size, size))
	Style.paint(c, C.sand)
	c.AnchorPoint, c.Position, c.ZIndex = CENTRE, at or MID, z or 1
	return c
end

-- Text bent round a circle of radius `r` over its top, a letter at a time (the ring's GOOD and PERFECT).
local function arc(parent: Instance, text: string, r: number, size: number, z: number)
	local n = #text
	local step = size * 0.78 / r
	for i = 1, n do
		local a = (i - (n + 1) / 2) * step
		local l = word(
			parent,
			string.sub(text, i, i),
			size,
			WHITE,
			1.5,
			UDim2.new(0.5, math.sin(a) * r, 0.5, -math.cos(a) * r)
		)
		l.Rotation, l.ZIndex = math.deg(a), z
	end
end

local function gamepad(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

-- The press screen in `layer` (Visible is the caller's: pressing or dodging); `push(k)` queues a press for the
-- runner, from the touch pad and a tap on the mash button.
function RumbleQte.new(layer: Frame, push: (k: string) -> ()): Qte
	local random = Random.new()
	local root = frame(layer, UDim2.fromScale(1, 1), MID, nil, 20)
	root.Name, root.Visible = "Qte", false

	-- the stage: every widget floats here, no box behind it (UIScale 0.75 on a phone)
	local stage = frame(root, UDim2.fromOffset(560, 340), UDim2.fromScale(0.5, 0.6), nil, 1)
	local stageScale = Instance.new("UIScale")
	stageScale.Parent = stage
	local slot = frame(stage, UDim2.fromScale(1, 1), MID, nil, 1)
	local titleL = word(stage, "", 22, WHITE, 2.5, UDim2.new(0.5, 0, 0, -6))
	titleL.AnchorPoint, titleL.ZIndex = Vector2.new(0.5, 1), 6
	local hintL = Style.small(stage, "", 14, WHITE, UDim2.fromOffset(560, 20))
	hintL.AnchorPoint, hintL.Position, hintL.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 1, 6), 6
	hintL.TextXAlignment = Enum.TextXAlignment.Center
	Style.outline(hintL)
	local pop = word(stage, "", 40, WHITE, 4)
	pop.ZIndex, pop.Visible = 20, false
	local popEdge = pop:FindFirstChildOfClass("UIStroke") :: UIStroke
	local queueRow = frame(stage, UDim2.fromScale(1, 1), MID, nil, 5)
	local introAt = frame(stage, UDim2.fromScale(1, 1), MID, nil, 8)

	-- CHAIN xN over the top, flames behind it, and the next card's need under it. Like THEIR TURN and BLOCK! they
	-- hang off the stage's top edge, not the screen's, so a short or wide screen never puts them over the ring.
	local head = frame(stage, UDim2.fromOffset(520, 70), UDim2.new(0.5, 0, 0, -64), nil, 3)
	head.AnchorPoint, head.Visible = Vector2.new(0.5, 1), false
	local headFire = frame(head, UDim2.fromOffset(300, 10), UDim2.fromOffset(260, 32), nil, 1)
	local headFlames =
		RumbleFx.flames(headFire, { count = 8, low = 22, high = 46, core = N.gold, tip = C.accent, speed = 5 })
	local chainL = word(head, "CHAIN x2", 64, WHITE, 5, UDim2.fromOffset(260, 34))
	chainL.ZIndex = 2
	gradient(chainL, { N.gold, C.accent, RED }, 90)
	local needRow = frame(stage, UDim2.fromOffset(360, 30), UDim2.new(0.5, 0, 0, -34), nil, 3)
	needRow.AnchorPoint, needRow.Visible = Vector2.new(0.5, 1), false
	local needL = word(needRow, "", 20, WHITE, 2.5)
	needL.AnchorPoint = Vector2.new(1, 0.5)
	local pips = frame(needRow, UDim2.fromOffset(0, 14), UDim2.new(0.5, 10, 0.5, 0))
	pips.AnchorPoint, pips.AutomaticSize = Vector2.new(0, 0.5), Enum.AutomaticSize.X
	Style.list(pips, 4, true)

	-- their turn: the header, k of n, who hits whom
	-- (its lowest line ends above the BLOCK! ribbon, which crosses the ring's top as in the concept)
	local DODGE_IN, DODGE_OUT = UDim2.new(0.5, 0, 0, -145), UDim2.fromScale(0.5, -1.5)
	local dodgeBar = frame(stage, UDim2.fromOffset(560, 60), DODGE_OUT, C.ink, 4)
	dodgeBar.AnchorPoint, dodgeBar.Visible, dodgeBar.BackgroundTransparency = Vector2.new(0.5, 0), false, 0.08
	Style.round(dodgeBar, 30)
	Style.stroke(dodgeBar, N.lilac, 2)
	local dodgeL = word(dodgeBar, `THEIR TURN: <font color="#{C.bad:ToHex()}">DODGE!</font>`, 36, WHITE)
	dodgeL.RichText = true
	local ofPill = frame(dodgeBar, UDim2.fromOffset(90, 30), UDim2.new(0.5, 0, 1, 24), C.sand, 2)
	Style.round(ofPill, 15)
	Style.stroke(ofPill, C.ink, 2)
	local ofL = word(ofPill, "1 of 3", 18, C.ink)
	local lineL = Style.small(dodgeBar, "", 14, WHITE, UDim2.fromOffset(560, 20))
	lineL.AnchorPoint, lineL.Position, lineL.TextXAlignment =
		CENTRE, UDim2.new(0.5, 0, 1, 56), Enum.TextXAlignment.Center
	Style.outline(lineL)

	local extras = frame(stage, UDim2.fromScale(1, 1), MID, nil, 2) -- a widget's pieces wider than the stage (BLOCK!)
	local fx = frame(root, UDim2.fromScale(1, 1), MID, nil, 30) -- shards and bursts over everything

	-- Key `k` the moment a finger or the mouse button goes down on `g`, not when it lifts: the presses are timed, and
	-- a tap rests on the glass 60 to 120 ms (QA sweep, RUM-2; PressPops does the same for the old fights). One press
	-- is one key whatever it lands on: where two of these lie over each other the one that is not `under` wins.
	local took: InputObject?, tookAt = nil, 0
	local function down(g: GuiObject, k: string, under: boolean?)
		g.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then
				return
			end
			local function go()
				if took == input and os.clock() - tookAt < 0.05 then
					return
				end
				took, tookAt = input, os.clock()
				push(k)
			end
			if under then
				task.defer(go) -- (within the frame: after whatever lies over it has had the press)
			else
				go()
			end
		end)
	end
	-- a tap anywhere on the stage is a press: the ring says TAP (QA sweep, RUM-17)
	down(stage, "press", true)
	-- the finger or button coming up: a held press is judged by it (HudRumble drops it at any other time)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input == took then
			push("release")
		end
	end)

	-- the touch pad: arrows bottom left, PRESS bottom right
	local pad = frame(root, UDim2.fromScale(1, 1), MID, nil, 7)
	local padKeys: { { b: TextButton, col: number, row: number } } = {}
	local function nothing() end -- (a pad button acts as it goes down, not on Style.button's click)
	for _, d in { { "left", 0, 1 }, { "up", 1, 0 }, { "down", 1, 2 }, { "right", 2, 1 } } do
		local k = d[1] :: string
		local b = Style.button(pad, "", nothing, "ghost", UDim2.fromOffset(76, 64))
		down(b, k)
		b.BackgroundColor3, b.AnchorPoint = C.sand, Vector2.new(0, 1)
		arrow(b, k, 34, C.ink)
		table.insert(padKeys, { b = b, col = d[2] :: number, row = d[3] :: number })
	end
	local pressBtn = Style.button(pad, "PRESS", nothing, "primary", UDim2.fromOffset(180, 120))
	down(pressBtn, "press")
	pressBtn.TextSize, pressBtn.AnchorPoint = 28, Vector2.new(1, 1)
	local small = false
	local function layPad()
		pad.Visible = Style.touch()
		local w, h, gap = if small then 64 else 76, if small then 56 else 64, 6
		for _, p in padKeys do
			p.b.Size = UDim2.fromOffset(w, h)
			p.b.Position = UDim2.new(0, 16 + p.col * (w + gap), 1, -16 - (2 - p.row) * (h + gap))
		end
		pressBtn.Size = if small then UDim2.fromOffset(150, 96) else UDim2.fromOffset(180, 120)
		pressBtn.Position = UDim2.new(1, -20, 1, -20)
		hintL.Visible = not Style.touch()
	end
	Style.onInput(layPad)

	-- the widget on the stage now
	local cur = {
		kind = "",
		w = nil :: Frame?,
		popAt = MID,
		hitAt = MID,
		discs = {} :: { Frame },
		badge = nil :: Frame?,
		badgeL = nil :: TextLabel?,
		badgeFlames = nil :: RumbleFx.Flames?,
		flames = nil :: RumbleFx.Flames?,
		pulse = nil :: Tween?,
		ribbon = nil :: Frame?,
		foe = false,
	}
	local function fresh(kind: string, popAt: UDim2, hitAt: UDim2): Frame
		if cur.pulse then
			cur.pulse:Cancel()
		end
		if cur.w then
			cur.w:Destroy()
		end
		extras:ClearAllChildren()
		local w = frame(slot, UDim2.fromScale(1, 1), MID)
		w.Name = kind
		Instance.new("UIScale").Parent = w
		cur = {
			kind = kind,
			w = w,
			popAt = popAt,
			hitAt = hitAt,
			discs = {},
			badge = nil,
			badgeL = nil,
			badgeFlames = nil,
			flames = nil,
			pulse = nil,
			ribbon = nil,
			foe = false,
		}
		return w
	end

	local qte = {} :: Qte
	qte.root = root
	local chainNow = 0

	function qte.title(text: string?)
		titleL.Text, titleL.Visible = text or "", text ~= nil
	end

	-- (the runner writes a keyboard's words: a pad and a touch screen read their own, QA sweep card 41)
	function qte.hint(text: string?)
		local s = text or ""
		if Style.touch() then
			s = string.gsub(string.gsub(s, "Press %(Space%)", "Tap"), "Press", "Tap")
		elseif gamepad() then
			s = string.gsub(s, "%(Space%)", "(A)")
		end
		hintL.Text = s
	end

	-- Tap, a dodge's arrow or BLOCK!: a ring closing on the mark over bands as wide as the judge's windows.
	function qte.ring(o: RingO): (x: number) -> ()
		local w = fresh("ring", UDim2.new(0.5, 150, 0.5, -128), MID)
		cur.foe = o.foe == true
		-- the ring narrows `v` units of diameter a second, so a press `ms` off the mark is `v * ms` off its size
		local v = CLOSE / o.mark
		local function band(g: string): number
			return v * WINDOW[g] / 1000 * o.wide
		end
		local good, great, perfect = band("good"), band("great"), band("perfect")
		local base = if o.foe then C.bad else C.good
		local light = base:Lerp(WHITE, 0.35)
		glow(w, MARK + good + 150, base, MID, 0.35)
		-- discs from the outside in, each leaving the one under it showing as a band
		for i, d in
			{
				{ MARK + good, base },
				{ MARK + great, light },
				{ MARK + perfect, N.gold },
				{ MARK - perfect, light },
				{ MARK - great, base },
				{ MARK - good, N.glass },
			}
		do
			table.insert(cur.discs, disc(w, math.max(CAP, d[1] :: number), d[2] :: Color3, i))
		end
		Style.stroke(cur.discs[1], C.ink, 3)
		local gold = Style.stroke(cur.discs[3], C.ink, 1.5)
		gold.Transparency = 0.5
		cur.discs[6].BackgroundTransparency = 0.15
		arc(w, "GOOD", (MARK * 2 + good + great) / 4, 12, 7)
		arc(w, "PERFECT", MARK / 2, 12, 7)
		local closing = frame(w, UDim2.fromOffset(MARK, MARK), MID, nil, 8)
		Style.round(closing, 999)
		gradient(Style.stroke(closing, WHITE, 5), { WHITE, N.lilac }, 90)
		local k = cap(w, CAP, MID, 9)
		-- (BLOCK!'s middle names its key as every tap's does: a shield there said nothing of what to press. QA sweep,
		-- PLAY-17)
		if o.key and TURN[o.key] then
			arrow(k, o.key, 52, C.ink)
		else
			local t = if Style.touch() then "TAP" elseif gamepad() then "A" else "SPACE"
			word(k, t, if #t > 3 then 20 else 28, C.ink)
		end
		-- the chain badge: xN on fire at the lower right
		local badge = frame(w, UDim2.fromOffset(70, 52), UDim2.new(0.5, 104, 0.5, 96), nil, 10)
		badge.Rotation = -10
		local fire = frame(badge, UDim2.fromOffset(56, 10), UDim2.new(0.5, 0, 0, 12), nil, 1)
		cur.badgeFlames =
			RumbleFx.flames(fire, { count = 5, low = 16, high = 30, core = N.gold, tip = C.bad, speed = 6 })
		local face = frame(badge, UDim2.fromScale(1, 1), MID, WHITE, 2)
		Style.round(face, 12)
		Style.stroke(face, C.ink, 3)
		gradient(face, { C.accent, RED }, 90)
		local n = o.chain or chainNow
		local l = word(badge, `x{n}`, 34, WHITE, 3)
		l.ZIndex = 3
		gradient(l, { WHITE, N.gold }, 90)
		badge.Visible = n >= 2
		cur.badge, cur.badgeL = badge, l
		if o.block then
			-- BLOCK!: a berry ribbon across the screen, in from the left
			-- (3000 units: wider than any screen; it crosses the top of the ring)
			local ribbon = frame(extras, UDim2.fromOffset(3000, 70), UDim2.new(0.5, -3000, 0.5, -150), RED, 1)
			ribbon.Rotation = -4
			Style.stroke(ribbon, C.ink, 3)
			word(ribbon, "BLOCK!", 52, WHITE, 4).ZIndex = 2
			tween(ribbon, 0.18, { Position = UDim2.new(0.5, 0, 0.5, -150) })
			Style.sound("denied", 0.6)
			cur.ribbon = ribbon
		end
		return function(x: number)
			local d = math.max(CAP, MARK + CLOSE * (1 - x)) - 5 -- the 5-unit stroke lies outside the frame
			closing.Size = UDim2.fromOffset(d, d)
		end
	end

	-- Defence's Stop: a fire bar whose edge is the needle, the windows as bands round the mark at its middle.
	function qte.stop(o: StopO): (x: number) -> ()
		local w = fresh("stop", UDim2.new(0.5, 200, 0.5, -64), UDim2.new(0.5, 44, 0.5, 0))
		local k = cap(w, 76, UDim2.new(0.5, -226, 0.5, 0), 2)
		word(k, if o.hold then "HOLD" else "STOP", 20, C.ink, nil, UDim2.new(0.5, 0, 0.5, -10)).ZIndex = 2
		local key = Style.key(k, "Space")
		key.AnchorPoint, key.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -8)
		local bar = frame(w, UDim2.fromOffset(440, 48), UDim2.new(0.5, 44, 0.5, 0), N.glass, 2)
		Style.round(bar, 12)
		Style.stroke(bar, C.ink, 3)
		-- the needle is at x/2 of the bar, so a press `ms` off the mark is 0.5 * ms / mark of it off the middle
		local function zone(g: string, colour: Color3, see: number, z: number): Frame
			local half = 0.5 / o.mark * WINDOW[g] / 1000 * o.wide
			local f = frame(bar, UDim2.fromScale(half * 2, 1), MID, colour, z)
			f.BackgroundTransparency = see
			return f
		end
		zone("good", N.gold, 0.6, 1)
		zone("great", N.gold, 0.3, 2)
		Style.stroke(zone("perfect", N.gold:Lerp(WHITE, 0.6), 0, 3), C.ink, 2)
		local fill = frame(bar, UDim2.fromScale(0, 1), UDim2.fromScale(0, 0.5), WHITE, 4)
		fill.AnchorPoint = Vector2.new(0, 0.5)
		Style.round(fill, 12)
		gradient(fill, { RED, C.accent, N.gold }, 0)
		local heat = frame(fill, UDim2.fromScale(1, 1), MID, WHITE, 5)
		Style.round(heat, 12)
		local shimmer = gradient(heat, { N.gold, WHITE }, 0)
		shimmer.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 1),
			NumberSequenceKeypoint.new(0.3, 0.55),
			NumberSequenceKeypoint.new(0.4, 1),
			NumberSequenceKeypoint.new(0.6, 1),
			NumberSequenceKeypoint.new(0.7, 0.45),
			NumberSequenceKeypoint.new(0.8, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		local edge = frame(fill, UDim2.new(0, 5, 1, 4), UDim2.fromScale(1, 0.5), WHITE, 6)
		edge.AnchorPoint = Vector2.new(1, 0.5)
		Style.round(edge, 3)
		local fire = frame(fill, UDim2.new(1, -16, 0, 4), UDim2.new(0.5, 0, 0, 2), nil, 3)
		cur.flames = RumbleFx.flames(fire, { count = 8, low = 8, high = 18, core = N.gold, tip = C.bad, speed = 5 })
		local tag = frame(w, UDim2.fromOffset(74, 26), UDim2.new(0.5, 44, 0.5, -62), C.sand, 3)
		Style.round(tag, 8)
		Style.stroke(tag, C.ink, 2)
		word(tag, if o.hold then "LET GO!" else "STOP!", 16, C.ink)
		word(w, "▼", 22, N.gold, 2, UDim2.new(0.5, 44, 0.5, -38)).ZIndex = 3
		return function(x: number)
			fill.Size = UDim2.fromScale(math.clamp(x * 0.5, 0, 1), 1)
			shimmer.Offset = Vector2.new((os.clock() * 0.6) % 2 - 1, 0)
		end
	end

	-- Utility's combo: three caps in order, the next one pulsing, over a timer split by COMBO_SECONDS.
	function qte.combo(keys: { string }): Combo
		local w = fresh("combo", UDim2.new(0.5, 190, 0.5, -96), UDim2.new(0.5, 0, 0.5, -10))
		word(w, "ARROW COMBO", 18, WHITE, 2.5, UDim2.new(0.5, 0, 0.5, -84))
		local caps: { Frame } = {}
		for i, k in keys do
			local c = cap(w, 96, UDim2.new(0.5, (i - (#keys + 1) / 2) * 122, 0.5, -10), 2)
			arrow(c, k, 56, C.ink).Name = "Arrow"
			caps[i] = c
		end
		local s = RumbleRules.COMBO_SECONDS
		local timer = frame(w, UDim2.fromOffset(380, 12), UDim2.new(0.5, 0, 0.5, 66), WHITE, 2)
		timer.BackgroundTransparency = 1
		local from = 0
		for _, part in { { s.perfect, N.gold, 0 }, { s.great, N.lilac, 0 }, { s.good, WHITE, 0.5 } } do
			local f = frame(
				timer,
				UDim2.fromScale(((part[1] :: number) - from) / s.good, 1),
				UDim2.fromScale(from / s.good, 0.5),
				part[2] :: Color3
			)
			f.AnchorPoint, f.BackgroundTransparency = Vector2.new(0, 0.5), part[3] :: number
			from = part[1] :: number
		end
		Style.stroke(timer, C.ink, 2)
		local marker = frame(timer, UDim2.fromOffset(6, 24), UDim2.fromScale(0, 0.5), WHITE, 3)
		Style.round(marker, 3)
		Style.stroke(marker, C.ink, 2)
		local function pulse(i: number)
			if cur.pulse then
				cur.pulse:Cancel()
				cur.pulse = nil
			end
			local c = caps[i]
			if c == nil then
				return
			end
			local ring = frame(c, UDim2.new(1, 10, 1, 10), MID, nil, 3)
			ring.Name = "Next"
			Style.round(ring, 18)
			local edge = Style.stroke(ring, N.gold, 5)
			cur.pulse = TweenService:Create(
				edge,
				TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Transparency = 0.5 }
			);
			(cur.pulse :: Tween):Play()
		end
		pulse(1)
		local function done(i: number, colour: Color3)
			local c = caps[i]
			Style.paint(c, colour)
			local next = c:FindFirstChild("Next")
			if next then
				next:Destroy()
			end
			return c
		end
		return {
			draw = function(seconds: number)
				marker.Position = UDim2.fromScale(math.clamp(seconds / s.good, 0, 1), 0.5)
			end,
			hit = function(i: number)
				local c = done(i, C.good)
				local a = c:FindFirstChild("Arrow") :: Frame?
				if a then
					a.Visible = false
				end
				local tick = Style.icon(c, "check", 60)
				tick.AnchorPoint, tick.Position, tick.ZIndex = CENTRE, MID, 3
				RumbleFx.punch(c, 1.2)
				pulse(i + 1)
			end,
			wrong = function(i: number)
				RumbleFx.shake(done(i, C.bad), 6, 0.25)
				if cur.pulse then
					cur.pulse:Cancel()
				end
			end,
		}
	end

	-- The Titan's mash and RUMBLE!: a big red button (tap it too) in a ring filling to the goal.
	function qte.mash(o: MashO): Mash
		local at = UDim2.new(0.5, 0, 0.5, -24)
		local w = fresh("mash", UDim2.new(0.5, 160, 0.5, -150), at)
		glow(w, 440, o.colour, at, 0.3)
		local ring, set = Style.pie(w, 260, o.colour, N.glass)
		ring.AnchorPoint, ring.Position, ring.ZIndex = CENTRE, at, 2
		Style.stroke(ring, C.ink, 4)
		if o.bolts then
			local around = frame(w, UDim2.fromOffset(330, 330), at, nil, 1)
			RumbleFx.bolts(around, 3, 0.09, C.hex)
		end
		local button = Instance.new("TextButton")
		button.AnchorPoint, button.Position, button.Size = CENTRE, at, UDim2.fromOffset(210, 210)
		button.BackgroundColor3, button.BorderSizePixel, button.Text, button.AutoButtonColor, button.ZIndex =
			WHITE, 0, "", false, 4
		Style.round(button, 999)
		Style.stroke(button, C.ink, 6)
		gradient(button, { RED:Lerp(WHITE, 0.35), RED, RED:Lerp(C.ink, 0.35) }, 90)
		local bump = Instance.new("UIScale")
		bump.Parent = button
		local gloss = frame(button, UDim2.fromOffset(150, 60), UDim2.new(0.5, 0, 0, 52), WHITE, 2)
		gloss.BackgroundTransparency = 0.7
		local oval = Instance.new("UICorner")
		oval.CornerRadius = UDim.new(0.5, 0)
		oval.Parent = gloss
		word(button, o.title, if #o.title > 8 then 30 else 40, WHITE, 4).ZIndex = 3
		down(button, "press") -- (it lies on the stage, whose own press is dropped for the same finger)
		button.Parent = w
		local countL = word(w, "0", 44, WHITE, 4, UDim2.new(0.5, 0, 0.5, 132))
		local track, left = Style.track(w, UDim2.fromOffset(220, 8), o.colour)
		track.AnchorPoint, track.Position = CENTRE, UDim2.new(0.5, 0, 0.5, 162)
		left(1)
		-- the TAP! bursts: a pool of eight, reused round and round
		local taps: { { l: TextLabel, e: UIStroke, s: UIScale } } = {}
		for i = 1, 8 do
			local l = word(w, "TAP!", 40, WHITE, 4)
			l.ZIndex, l.TextTransparency = 6, 1
			gradient(l, { N.gold:Lerp(WHITE, 0.5), C.accent }, 90)
			local e = l:FindFirstChildOfClass("UIStroke") :: UIStroke
			e.Transparency = 1
			local s = Instance.new("UIScale")
			s.Parent = l
			taps[i] = { l = l, e = e, s = s }
		end
		local turn = 0
		return {
			draw = function(seconds: number)
				left(1 - seconds / RumbleRules.MASH_SECONDS)
			end,
			count = function(n: number)
				countL.Text = tostring(n)
				set(n / o.goal)
				bump.Scale = 0.9
				tween(bump, 0.08, { Scale = 1 })
				turn = turn % #taps + 1
				local t = taps[turn]
				local a, r = random:NextNumber(0, 2 * math.pi), random:NextNumber(150, 175)
				t.l.Position = UDim2.new(0.5, math.cos(a) * r, 0.5, -24 + math.sin(a) * r)
				t.l.Rotation, t.l.TextTransparency, t.e.Transparency, t.s.Scale = random:NextInteger(-20, 20), 0, 0, 0.6
				tween(t.s, 0.08, { Scale = 1.15 })
				tween(t.s, 0.1, { Scale = 1 }, nil, 0.08)
				-- held a beat before it fades, so a fast mash keeps a few on screen as in the concept
				tween(t.l, 0.25, { TextTransparency = 1 }, nil, 0.2)
				tween(t.e, 0.25, { Transparency = 1 }, nil, 0.2)
				Style.sound("hatch_tick", math.min(2, 1 + 0.04 * n))
			end,
		}
	end

	-- `fix`: the server judged the press otherwise (HudRumble): only the word and its sound, over whatever is on
	-- the stage by now.
	local popFade: { Tween } = {}
	-- `run`: Perfect presses in a row, shown from the second on; `paid`: this one brought 1 stamina back
	function qte.grade(g: string, fix: boolean?, run: number?, paid: boolean?)
		local look = GRADE[g]
		if look == nil then
			return
		end
		for _, t in popFade do
			t:Cancel()
		end
		local text = look.text
		if run and run >= 2 then
			text = if paid then `×{run}  +1 STAMINA!` else `{text} ×{run}`
		end
		pop.Text, pop.TextColor3, pop.Position, pop.Visible = text, look.colour, cur.popAt, true
		pop.TextTransparency, popEdge.Transparency = 0, 0
		RumbleFx.punch(pop, 1.3)
		popFade = {
			tween(pop, 0.15, { TextTransparency = 1 }, nil, 0.45),
			tween(popEdge, 0.15, { Transparency = 1 }, nil, 0.45),
		}
		Style.sound(look.sound, look.pitch)
		if fix then
			return
		end
		if g == "perfect" then
			RumbleFx.burst(stage, cur.hitAt, N.gold, 12)
			-- a hit-stop: the fire holds for a beat
			headFlames.freeze(true)
			task.delay(0.05, headFlames.freeze, false)
			local badge = cur.badgeFlames
			if badge then
				badge.freeze(true)
				task.delay(0.05, badge.freeze, false)
			end
			local ribbon = cur.ribbon
			if ribbon then
				RumbleFx.flash(ribbon, WHITE, 0, 0.25)
				local core = frame(ribbon, UDim2.fromOffset(560, 70), MID) -- shards from its middle, not all 3000 u
				task.delay(0.12, function()
					if ribbon.Parent then
						RumbleFx.shatter(core, fx, { RED, WHITE, RED:Lerp(WHITE, 0.4) }, 10)
						ribbon.Visible = false
					end
				end)
			end
		elseif g == "miss" and cur.w then
			RumbleFx.shake(cur.w :: Frame, 6, 0.25)
			RumbleFx.shake(head, 6, 0.25)
		end
		local fire = cur.flames
		if fire then
			fire.freeze(true) -- a Stop's fire stops where it was pressed
		end
		if cur.foe and cur.w then
			-- a dodge done: its ring takes the grade's colour and shrinks out of the way
			for _, d in cur.discs do
				tween(d, 0.12, { BackgroundColor3 = d.BackgroundColor3:Lerp(look.colour, 0.6) })
			end
			tween(
				(cur.w :: Frame):FindFirstChildOfClass("UIScale") :: UIScale,
				0.3,
				{ Scale = 0.6 },
				Enum.EasingStyle.Quad,
				0.05
			)
		end
	end

	local needKey, ready = "", false
	function qte.chain(n: number, need: number?, stars: number?)
		if n > chainNow and n >= 2 then
			RumbleFx.punch(head, 1.25)
		end
		chainNow = n
		head.Visible = n >= 2
		chainL.Text = `CHAIN x{n}`
		if cur.badge and cur.badgeL then
			cur.badge.Visible, cur.badgeL.Text = n >= 2, `x{n}`
		end
		needRow.Visible = need ~= nil and stars ~= nil
		if need == nil or stars == nil then
			needKey, ready = "", false -- (the next turn's first card of the same need is met afresh)
			return
		end
		local key = `{need}:{stars}`
		if key ~= needKey then
			needKey, ready = key, false
			pips:ClearAllChildren()
			Style.list(pips, 4, true)
			for i = 1, need do
				local p = Instance.new("Frame")
				p.Size, p.BorderSizePixel, p.LayoutOrder = UDim2.fromOffset(14, 14), 0, i
				Style.round(p, 4)
				Style.stroke(p, C.ink, 2)
				p.Parent = pips
			end
		end
		for _, p in pips:GetChildren() do
			if p:IsA("Frame") then
				p.BackgroundColor3 = if p.LayoutOrder <= n then N.gold else N.glass
			end
		end
		if n >= need and not ready then
			ready = true
			needL.Text, needL.TextColor3 = `{STARS[stars]} READY`, N.gold
			RumbleFx.burst(needRow, MID, N.gold, 10)
			RumbleFx.punch(needRow, 1.4)
			Style.sound("hatch_high")
		elseif not ready then
			needL.Text, needL.TextColor3 = `{STARS[stars]} needs {need}`, WHITE
		end
	end

	-- Nothing of the last phase is left to show when the next one opens.
	function qte.clear()
		if cur.w then
			cur.w:Destroy()
			cur.w = nil
		end
		extras:ClearAllChildren()
		pop.Visible, hintL.Text = false, ""
		qte.title(nil)
		qte.dodge(nil)
		qte.chain(0)
		qte.queue({}, 0)
	end

	-- A card's power attack slams in; a wasted one greys, breaks under a WASTED stamp.
	function qte.intro(o: IntroO)
		fresh("intro", MID, MID) -- (a first segment's intro would slam over the last turn's widget and hint)
		hintL.Text = ""
		local card = frame(introAt, UDim2.fromOffset(150, 210), UDim2.new(0.5, 0, 0.5, 20), nil, 2)
		local face = frame(card, UDim2.fromScale(1, 1), MID, WHITE, 1)
		Style.round(face, 12)
		Style.stroke(face, C.ink, 3)
		local colour = if o.wasted then C.off else o.colour
		gradient(face, { colour, colour:Lerp(C.ink, 0.35) }, 90)
		local rim = frame(card, UDim2.new(1, -12, 1, -12), MID, nil, 2)
		Style.round(rim, 8)
		Style.stroke(rim, N.gold, 3)
		word(card, STARS[o.stars] or "", 44, N.gold, 3, UDim2.fromScale(0.5, 0.38)).ZIndex = 3
		local ribbon = frame(card, UDim2.new(1, 8, 0, 34), UDim2.new(0.5, 0, 1, -34), C.sand, 3)
		Style.round(ribbon, 8)
		Style.stroke(ribbon, C.ink, 2)
		local title = word(ribbon, string.upper(o.title), 18, C.ink)
		title.AutomaticSize, title.Size, title.TextScaled = Enum.AutomaticSize.None, UDim2.new(1, -12, 1, -8), true
		local most = Instance.new("UITextSizeConstraint")
		most.MaxTextSize = 18
		most.Parent = title
		RumbleFx.slam(card, 2, 0.3, -8)
		if o.wasted == nil then
			RumbleFx.words(introAt, `{STARS[o.stars] or ""} POWER ATTACK!`, {
				size = 48,
				at = UDim2.new(0.5, 0, 0.5, -126),
				top = N.gold:Lerp(WHITE, 0.4),
				bottom = C.accent,
				hold = 0.35,
			})
			Style.sound("hatch_stat")
			tween(card, 0.15, { Position = UDim2.new(0.5, 0, 0.5, -60) }, Enum.EasingStyle.Quad, 0.3)
			task.delay(0.5, card.Destroy, card)
			return
		end
		Style.sound("denied")
		local stamp = frame(introAt, UDim2.fromOffset(250, 64), UDim2.new(0.5, 0, 0.5, 20), nil, 4)
		stamp.Rotation, stamp.Visible = -12, false
		Style.round(stamp, 10)
		Style.stroke(stamp, C.bad, 5)
		word(stamp, `WASTED {o.wasted}`, 36, C.bad, 2)
		task.delay(0.25, function()
			stamp.Visible = true
			RumbleFx.slam(stamp, 2, 0.2)
		end)
		task.delay(0.4, function()
			if card.Parent then
				RumbleFx.shatter(card, fx, { C.off, C.muted, WHITE }, 8)
				Style.sound("hatch_land")
				card:Destroy()
			end
		end)
		task.delay(0.65, stamp.Destroy, stamp)
	end

	function qte.words(text: string, colour: Color3, seconds: number?)
		RumbleFx.words(root, text, {
			size = 52,
			at = UDim2.fromScale(0.5, 0.3),
			top = colour:Lerp(WHITE, 0.45),
			bottom = colour,
			hold = seconds,
		})
	end

	local dodging, queued = 0, ""
	function qte.dodge(k: number?, n: number?, line: string?)
		if k == nil or n == nil then
			if dodging > 0 then
				dodging = 0
				tween(dodgeBar, 0.2, { Position = DODGE_OUT }, Enum.EasingStyle.Quad)
			else -- asked with the bar away (a turn's start): gone for sure, words and all (QA sweep, PLAY-14)
				dodgeBar.Visible, dodgeBar.Position = false, DODGE_OUT
				lineL.Text = ""
			end
			queueRow:ClearAllChildren()
			queued = ""
			return
		end
		if dodging == 0 then
			dodging = 1
			if cur.w then -- the last turn's last widget would wait under the header until the first ring
				cur.w:Destroy()
				cur.w = nil
			end
			extras:ClearAllChildren()
			dodgeBar.Position, dodgeBar.Visible = DODGE_OUT, true
			tween(dodgeBar, 0.25, { Position = DODGE_IN }, Enum.EasingStyle.Back)
			Style.sound("close", 0.6)
		end
		ofL.Text, lineL.Text = `{k} of {n}`, line or ""
		RumbleFx.punch(ofPill, 1.25)
	end

	-- The presses still to come (a turn's by kind, or the volley's dodges), small, in a row right of the ring; the
	-- one being pressed is the ring itself. `far`: a turn's, smaller and further out, past the Stop's wide bar.
	function qte.queue(kinds: { string }, at: number, far: boolean?)
		local key = table.concat(kinds, ",")
		local rebuilt = key ~= queued
		if rebuilt then
			queued = key
			queueRow:ClearAllChildren()
			for i, kind in kinds do
				local r = disc(queueRow, 70, N.glass, 1)
				local press = kind == "hold" or (RumbleArt.ICON[kind] ~= nil and kind ~= "block")
				if press then
					local shrink = Instance.new("UIScale")
					shrink.Scale, shrink.Parent = 0.75, r
				end
				r.Name, r.BackgroundTransparency = `Dodge{i}`, 0.35
				Style.stroke(r, if press then C.ink else C.bad, 5)
				local face = disc(r, 50, C.sand, 2)
				Style.stroke(face, C.ink, 2)
				if kind == "hold" then
					word(face, "HOLD", 14, C.ink).ZIndex = 3
				elseif press then
					local s = RumbleArt.icon(face, kind, 34)
					s.AnchorPoint, s.Position = CENTRE, MID
				elseif kind == "block" then
					local s = Style.icon(face, "shield", 34)
					s.AnchorPoint, s.Position = CENTRE, MID
				else
					arrow(face, kind, 32, C.ink)
				end
			end
		end
		for i = 1, #kinds do
			local r = queueRow:FindFirstChild(`Dodge{i}`) :: Frame
			local place = i - at - 1
			r.Visible = place >= 0 and place < (if far then 3 else 4)
			local to = UDim2.new(0.5, if far then 318 + place * 60 else 212 + place * 82, 0.5, 0)
			if rebuilt then
				r.Position = to
			elseif r.Visible then
				tween(r, 0.2, { Position = to })
			end
		end
	end

	function qte.compact(on: boolean)
		small = on
		stageScale.Scale = if on then 0.75 else 1
		-- lower on a phone: what hangs over the stage (CHAIN, THEIR TURN) needs the room
		stage.Position = UDim2.fromScale(0.5, if on then 0.64 else 0.55)
		layPad()
	end

	layPad()
	return qte
end

return RumbleQte
