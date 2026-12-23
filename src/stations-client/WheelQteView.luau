--!strict
-- Draws Wheel Duel v5's QTEs (decision 0199) from a `WheelQte` run: a closing ring, a charge bar, a mash gauge,
-- arrow prompts and a pad, and a dial with its needle and gold zones, all plain frames (placeholder look: no
-- uploads). It only draws and reports the player's raw input (a tap or click or finger going down and coming up,
-- a swipe, a pad arrow); the screen that owns it steps the run and judges. Used by the admin QTE Lab now and by
-- the Wheel Duel round later. One view draws one run at a time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WheelQte = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WheelQte"))
local WheelShow = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WheelShow"))
local Style = require(script.Parent:WaitForChild("Style"))

local N = Style.N
local WHITE = Color3.new(1, 1, 1)
local FONT = Enum.Font.FredokaOne
local W, H = 560, 340 -- the view's size
local CX, CY = W / 2, 178 -- the middle of the ring and the dial
local DIAL = 96 -- the dial's radius
local RING = 232 -- the closing ring's diameter at its widest
local PROMPT = 136 -- a prompt's closing ring, at its widest
local BAR_W, BAR_H = 440, 44
local SWIPE = 26 -- pixels a finger or mouse moves before it counts as a swipe
local GLYPH = { U = "▲", R = "▶", D = "▼", L = "◀" } :: { [string]: string }
local ARROW_COLOUR = {
	U = Color3.fromRGB(124, 224, 122),
	R = Color3.fromRGB(255, 194, 58),
	D = Color3.fromRGB(104, 169, 255),
	L = Color3.fromRGB(255, 116, 97),
} :: { [string]: Color3 }
local SEGS = 36 -- rim pieces a gold zone is drawn with, at most

export type Input = { tap: () -> (), release: () -> (), dir: (d: string) -> () }
export type View = {
	root: Frame,
	show: (run: WheelQte.Run) -> (),
	draw: () -> (),
	hide: () -> (),
}

local WheelQteView = {}

local function frame(parent: Instance, at: Vector2, size: Vector2, colour: Color3?, alpha: number?): Frame
	local f = Instance.new("Frame")
	f.Position, f.Size, f.BorderSizePixel = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(size.X, size.Y), 0
	f.BackgroundColor3 = colour or WHITE
	f.BackgroundTransparency = if colour then alpha or 0 else 1
	f.Parent = parent
	return f
end

local function circle(parent: Instance, diameter: number, fill: Color3?, stroke: Color3?, thick: number?): Frame
	local f = frame(parent, Vector2.zero, Vector2.new(diameter, diameter), fill)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(CX, CY)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	if stroke then
		local s = Instance.new("UIStroke")
		s.Color, s.Thickness = stroke, thick or 4
		s.Parent = f
	end
	return f
end

local function label(parent: Instance, s: string, size: number, colour: Color3, at: Vector2, dim: Vector2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Font, l.TextSize, l.Text, l.TextColor3 = 1, FONT, size, s, colour
	l.Position, l.Size = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(dim.X, dim.Y)
	l.TextWrapped = true
	l.Parent = parent
	return l
end

local function rad(deg: number): number
	return math.rad(deg)
end

-- `area` takes the QTE's presses: a touch or a click is a tap (and its release), and a swipe lifts a direction as well
-- (`WheelShow.swipe`). The view's own box is one; on a touch screen the stage also puts one over the whole screen, behind
-- everything else (WheelPlay, P14d), so a thumb need not find the box.
function WheelQteView.bind(area: GuiButton, input: Input)
	local downAt: Vector3? = nil
	area.InputBegan:Connect(function(i: InputObject)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			downAt = i.Position
			input.tap()
		end
	end)
	area.InputEnded:Connect(function(i: InputObject)
		if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		input.release()
		local from = downAt
		downAt = nil
		if from then
			local d = WheelShow.swipe(i.Position.X - from.X, i.Position.Y - from.Y, SWIPE)
			if d then
				input.dir(d)
			end
		end
	end)
end

function WheelQteView.new(parent: Instance, input: Input): View
	local root = frame(parent, Vector2.zero, Vector2.new(W, H), N.key)
	root.Name = "WheelQte"
	root.ClipsDescendants = true
	Style.round(root, 18)
	Style.stroke(root, N.edge, 2)

	-- the whole view takes taps; a swipe lifts a direction (block and chain)
	local area = Instance.new("TextButton")
	area.Size, area.BackgroundTransparency, area.Text, area.AutoButtonColor = UDim2.fromScale(1, 1), 1, "", false
	area.Parent = root
	WheelQteView.bind(area, input)

	local titleL = label(root, "", 22, N.gold, Vector2.new(14, 8), Vector2.new(380, 28))
	titleL.TextXAlignment = Enum.TextXAlignment.Left
	local helpL = label(root, "", 15, N.muted, Vector2.new(14, 34), Vector2.new(W - 28, 22))
	helpL.TextXAlignment = Enum.TextXAlignment.Left
	local pips: { Frame } = {}
	for i = 1, WheelQte.MAX_N do
		local p = frame(root, Vector2.new(W - 18 - i * 22, 14), Vector2.new(16, 16), N.glass)
		Style.round(p, 8)
		p.Visible = false
		table.insert(pips, p)
	end
	local popL = label(root, "", 28, WHITE, Vector2.new(W - 274, 40), Vector2.new(260, 32))
	popL.TextXAlignment = Enum.TextXAlignment.Right
	popL.TextStrokeTransparency = 0
	popL.ZIndex = 10

	-- the closing ring (strike) ------------------------------------------------------------------------------------
	local ringG = frame(root, Vector2.zero, Vector2.new(W, H))
	local band = circle(ringG, RING * 0.3, nil, N.gold, 10)
	local bandStroke = band:FindFirstChildOfClass("UIStroke") :: UIStroke
	bandStroke.Transparency = 0.45
	circle(ringG, RING * 0.4, nil, N.gold, 3) -- the line the ring closes on
	local closing = circle(ringG, RING, nil, WHITE, 6)
	local ringHub = circle(ringG, 10, N.muted)

	-- the bars: charge's bar and flurry's gauge ------------------------------------------------------------------
	local barG = frame(root, Vector2.zero, Vector2.new(W, H))
	local bar = frame(barG, Vector2.new((W - BAR_W) / 2, CY - BAR_H / 2), Vector2.new(BAR_W, BAR_H), N.glass)
	Style.round(bar, 10)
	Style.stroke(bar, N.edge, 2)
	local zoneBar = frame(bar, Vector2.zero, Vector2.new(10, BAR_H), N.gold, 0.15)
	local fillBar = frame(bar, Vector2.zero, Vector2.new(0, BAR_H), Color3.fromRGB(124, 224, 122))
	Style.round(fillBar, 10)
	local ticks: { Frame } = {}
	for _ = 1, WheelQte.MAX_N do
		local t = frame(bar, Vector2.zero, Vector2.new(3, BAR_H), WHITE, 0.2)
		t.Visible = false
		table.insert(ticks, t)
	end
	local countL = label(barG, "", 22, WHITE, Vector2.new(0, CY + 36), Vector2.new(W, 30))
	local timeBar = frame(barG, Vector2.new((W - BAR_W) / 2, CY + 72), Vector2.new(BAR_W, 8), N.glass)
	local timeFill = frame(timeBar, Vector2.zero, Vector2.new(BAR_W, 8), N.gold)

	-- the prompts: an arrow with a closing ring, the next ones, and the pad ---------------------------------------
	local promptG = frame(root, Vector2.zero, Vector2.new(W, H))
	local timer = circle(promptG, PROMPT, nil, WHITE, 6)
	local timerStroke = timer:FindFirstChildOfClass("UIStroke") :: UIStroke
	timer.Position = UDim2.fromOffset(CX, 124)
	local arrowL = label(promptG, "", 84, WHITE, Vector2.new(CX - 60, 124 - 55), Vector2.new(120, 110))
	local nextL = label(promptG, "", 28, N.muted, Vector2.new(0, 192), Vector2.new(W, 32))
	nextL.RichText = true
	local padAt = {
		U = Vector2.new(CX, 250),
		L = Vector2.new(CX - 54, 296),
		D = Vector2.new(CX, 296),
		R = Vector2.new(CX + 54, 296),
	}
	for d, at in padAt do
		local b = Instance.new("TextButton")
		b.AnchorPoint, b.Position, b.Size =
			Vector2.new(0.5, 0.5), UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(46, 46)
		b.BackgroundColor3, b.BorderSizePixel, b.AutoButtonColor = N.glass, 0, false
		b.Font, b.TextSize, b.Text, b.TextColor3 = FONT, 24, GLYPH[d], ARROW_COLOUR[d]
		Style.round(b, 12)
		Style.stroke(b, N.edge, 2)
		b.Activated:Connect(function()
			input.dir(d)
		end)
		b.Parent = promptG
	end

	-- the dial: its face, rim zones and needle ------------------------------------------------------------------
	local dialG = frame(root, Vector2.zero, Vector2.new(W, H))
	circle(dialG, DIAL * 2, N.glass, N.edge, 4)
	local zones: { { Frame } } = {}
	for z = 1, 3 do
		local set = {}
		for _ = 1, SEGS do
			local seg = frame(dialG, Vector2.zero, Vector2.new(9, 20), N.gold)
			seg.AnchorPoint = Vector2.new(0.5, 0.5)
			seg.Visible = false
			table.insert(set, seg)
		end
		zones[z] = set
	end
	local needle = frame(dialG, Vector2.zero, Vector2.new(6, DIAL * 2))
	needle.AnchorPoint, needle.Position = Vector2.new(0.5, 0.5), UDim2.fromOffset(CX, CY)
	frame(needle, Vector2.zero, Vector2.new(6, DIAL - 6), WHITE)
	circle(dialG, 18, N.gold)
	local whatL = label(dialG, "?", 56, N.muted, Vector2.new(CX - 40, CY + 22), Vector2.new(80, 60))
	whatL.TextTransparency = 0.4

	-- showing one --------------------------------------------------------------------------------------------------
	local run: WheelQte.Run? = nil
	local counted = 0
	local popUntil = 0

	local function setZone(set: { Frame }, centre: number, half: number, alpha: number)
		local count = math.clamp(math.ceil(2 * half / 3) + 1, 2, SEGS)
		for i, seg in set do
			if i > count then
				seg.Visible = false
				continue
			end
			local a = centre - half + (i - 1) / (count - 1) * 2 * half
			local r = DIAL - 11
			seg.Position = UDim2.fromOffset(CX + r * math.sin(rad(a)), CY - r * math.cos(rad(a)))
			seg.Rotation = a
			seg.Size = UDim2.fromOffset(math.max(7, 2 * half / (count - 1) * rad(1) * r + 3), 20)
			seg.BackgroundTransparency = alpha
			seg.Visible = true
		end
	end
	local function hideZones(from: number)
		for z = from, 3 do
			for _, seg in zones[z] do
				seg.Visible = false
			end
		end
	end

	local function groups(kind: string)
		ringG.Visible = kind == "strike"
		barG.Visible = kind == "charge" or kind == "flurry"
		promptG.Visible = kind == "block" or kind == "chain"
		dialG.Visible = WheelQte.CLASS[kind] == "UTILITY"
		timeBar.Visible = kind == "flurry"
		countL.Visible = kind == "flurry"
		nextL.Visible = kind == "chain"
	end

	local function show(r: WheelQte.Run)
		run, counted, popUntil = r, 0, 0
		titleL.Text = WheelQte.TITLE[r.kind]
		helpL.Text = WheelQte.HELP[r.kind]
		popL.Text = ""
		groups(r.kind)
		hideZones(1)
		for i, p in pips do
			p.Visible = i <= r.n
			p.BackgroundColor3 = N.glass
		end
		root.Visible = true
	end

	local function popup()
		local r = run :: WheelQte.Run
		while counted < #r.res do
			counted += 1
			local ok = r.res[counted]
			pips[counted].BackgroundColor3 = if ok then N.good else N.bad
			popL.Text = if ok then "HIT" else r.why[counted]
			popL.TextColor3 = if ok then N.good else N.bad
			popUntil = os.clock() + 0.6
		end
		if os.clock() > popUntil then
			popL.Text = ""
		end
	end

	local function drawRing(s: any)
		local D = RING
		band.Size = UDim2.fromOffset(D * (0.4 - s.half), D * (0.4 - s.half))
		bandStroke.Thickness = D * s.half
		closing.Visible = s.ph == "ring" and s.r > 0
		local d = D * math.max(s.r, 0.02)
		closing.Size = UDim2.fromOffset(d, d)
		ringHub.Size = UDim2.fromOffset(10, 10)
	end

	local function drawBar(r: WheelQte.Run, s: any)
		if r.kind == "charge" then
			zoneBar.Visible = s.ph ~= "pause"
			zoneBar.Position = UDim2.fromOffset((s.zone - s.half) * BAR_W, 0)
			zoneBar.Size = UDim2.fromOffset(2 * s.half * BAR_W, BAR_H)
			fillBar.Size = UDim2.fromOffset(math.clamp(s.f, 0, 1) * BAR_W, BAR_H)
			for _, t in ticks do
				t.Visible = false
			end
		else
			zoneBar.Visible = false
			fillBar.Size = UDim2.fromOffset(s.fill * BAR_W, BAR_H)
			for i, t in ticks do
				t.Visible = i <= r.n
				t.Position = UDim2.fromOffset(i / r.n * BAR_W - 2, 0)
			end
			countL.Text = `{s.taps} taps  ·  fill the gauge ({s.need})`
			timeFill.Size = UDim2.fromOffset(BAR_W * (if s.started then math.clamp(1 - s.tt / s.D, 0, 1) else 1), 8)
		end
	end

	local function drawPrompt(r: WheelQte.Run, s: any)
		local showing, d, frac
		if r.kind == "block" then
			showing, d, frac = s.ph == "show", s.dir, 1 - s.t / s.T
		else
			showing, d, frac = s.show, s.dirs[s.i + 1], 1 - s.t / s.T
		end
		timer.Visible, arrowL.Visible = showing, showing
		if showing and d then
			arrowL.Text, arrowL.TextColor3 = GLYPH[d], ARROW_COLOUR[d]
			local size = PROMPT * math.clamp(frac, 0.2, 1)
			timer.Size = UDim2.fromOffset(size, size)
			timerStroke.Color = if frac < 0.35 then N.bad else WHITE
		end
		if r.kind == "chain" then
			local out = {}
			local first = s.i + 1 + (if s.show then 1 else 0)
			for k = 0, 5 do
				local nd = s.dirs[first + k]
				if nd then
					table.insert(out, `<font color="#{ARROW_COLOUR[nd]:ToHex()}">{GLYPH[nd]}</font>`)
				end
			end
			nextL.Text = table.concat(out, " ")
		end
	end

	local function drawDial(r: WheelQte.Run, s: any)
		whatL.Visible = false
		if r.kind == "triple" then
			for z = 1, 3 do
				local c = s.zones[z]
				if s.ph == "spin" and c then
					setZone(zones[z], c, s.half, if z <= s.k then 0.75 else 0)
				else
					for _, seg in zones[z] do
						seg.Visible = false
					end
				end
			end
			needle.Rotation = s.th
			return
		end
		hideZones(2)
		if r.kind == "reverse" then
			if s.ph == "spin" then
				setZone(zones[1], s.th0 + s.dir * s.zd, s.half, 0)
			else
				hideZones(1)
			end
		elseif r.kind == "echo" then
			if s.ph == "show" then
				setZone(zones[1], s.zone, s.half, 0)
			else
				hideZones(1)
			end
			whatL.Visible = s.ph == "spin"
		else
			if s.ph == "spin" then
				setZone(zones[1], s.zone, s.half, 0)
			else
				hideZones(1)
			end
		end
		needle.Rotation = s.th
	end

	local function draw()
		local r = run
		if r == nil then
			return
		end
		local s = r.st
		if r.kind == "strike" then
			drawRing(s)
		elseif r.kind == "charge" or r.kind == "flurry" then
			drawBar(r, s)
		elseif r.kind == "block" or r.kind == "chain" then
			drawPrompt(r, s)
		else
			drawDial(r, s)
		end
		popup()
	end

	return {
		root = root,
		show = show,
		draw = draw,
		hide = function()
			run = nil
			root.Visible = false
		end,
	}
end

return WheelQteView
