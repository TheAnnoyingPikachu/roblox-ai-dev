--!strict
-- The v5 HUD boards' pieces, drawn (decision 0199): the card face, the plum panel and its head, the team chip with its
-- power pips, the round line at the top, and the gold marker over the middle card. Every number is the boards' own
-- (1280 x 720 PC board) at the deck's 1000-wide design, so the pieces look as the boards do when the screen is 1280
-- wide. What each class and card looks like is `WheelCardLook`'s (pure, specced); this only draws it. The art is
-- placeholder: a glyph is an emoji until there is art for it, and a portrait is the animal's own `Portrait`.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Look = require(Shared:WaitForChild("WheelCardLook"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local Style = require(script.Parent:WaitForChild("Style"))

local FONT = Enum.Font.FredokaOne
local CREAM = Color3.fromRGB(255, 246, 220)
local GOLD = Color3.fromRGB(255, 210, 60)
local PLUM = Color3.fromRGB(31, 19, 48)
local EDGE = Color3.fromRGB(122, 79, 214)
local INK = Color3.fromRGB(18, 10, 30)
local RING_BG = Color3.fromRGB(58, 42, 82)

local WheelHudKit = {}

WheelHudKit.CARD_W, WheelHudKit.CARD_H = 71, 98 -- the middle card, at the 1000-wide design (the board's 91 x 126)
WheelHudKit.CHIP_H = 50 -- the team chips' row, with its gap under the deck

function WheelHudKit.rgb(n: number): Color3
	return Color3.fromRGB(bit32.rshift(n, 16), bit32.band(bit32.rshift(n, 8), 255), bit32.band(n, 255))
end
local rgb = WheelHudKit.rgb

local function label(
	parent: Instance,
	text: string,
	size: number,
	colour: Color3,
	at: Vector2,
	dim: Vector2,
	align: Enum.TextXAlignment?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Font, l.TextSize, l.Text, l.TextColor3 = 1, FONT, size, text, colour
	l.Position, l.Size = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(dim.X, dim.Y)
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.Parent = parent
	return l
end

local function gradient(parent: Instance, keys: { { number | Color3 } }, rotation: number): UIGradient
	local g = Instance.new("UIGradient")
	local points = {}
	for _, k in keys do
		table.insert(points, ColorSequenceKeypoint.new(k[1] :: number, k[2] :: Color3))
	end
	g.Color, g.Rotation = ColorSequence.new(points), rotation
	g.Parent = parent
	return g
end

---------------------------------------------------------------------------------------------------------------------
-- The card
---------------------------------------------------------------------------------------------------------------------

export type Card = {
	group: CanvasGroup, -- put it, fade it (GroupTransparency) and stack it (ZIndex)
	zoom: UIScale, -- its size next to the middle card
	rule: TextLabel, -- the one line of rule; the middle card shows it
	id: string, -- what it shows now (kept so a spinning reel does not repaint a card it still holds)
	edge: UIStroke,
	windowGrad: UIGradient,
	windowEdge: UIStroke,
	glyph: TextLabel,
	nameBar: Frame,
	name: TextLabel,
	badge: TextLabel,
	pill: TextLabel,
}

-- A card face at the middle card's size: the plum frame in its class colour, a cost badge top left (a purple number
-- for a move, a gold +N for an effect), a class pill, a picture, a name bar and one line of rule.
function WheelHudKit.card(parent: Instance): Card
	local W, H = WheelHudKit.CARD_W, WheelHudKit.CARD_H
	local g = Instance.new("CanvasGroup")
	g.AnchorPoint, g.BackgroundTransparency, g.Size = Vector2.new(0.5, 0.5), 1, UDim2.fromOffset(W + 14, H + 14) -- (room for the badge and the stroke)
	g.Parent = parent
	local body = Instance.new("Frame")
	body.AnchorPoint, body.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	body.Size, body.BorderSizePixel, body.BackgroundColor3 = UDim2.fromOffset(W, H), 0, Color3.new(1, 1, 1)
	local zoom = Instance.new("UIScale")
	zoom.Parent = body
	Style.round(body, 7)
	local edge = Style.stroke(body, Color3.new(1, 1, 1), 2.5)
	gradient(body, { { 0, rgb(Look.BODY_TOP) }, { 1, rgb(Look.BODY_BOTTOM) } }, 90)
	body.Parent = g

	local window = Instance.new("Frame") -- the picture: a class-coloured field with the glyph on it
	window.Position, window.Size = UDim2.fromOffset(5, 20), UDim2.fromOffset(61, 41)
	window.BackgroundColor3, window.BorderSizePixel = Color3.new(1, 1, 1), 0
	Style.round(window, 5)
	local windowEdge = Style.stroke(window, INK, 1.5)
	local windowGrad = gradient(window, { { 0, CREAM }, { 1, INK } }, 90)
	window.Parent = body
	local glyph = label(window, "", 26, CREAM, Vector2.new(0, 0), Vector2.new(61, 41))
	glyph.TextYAlignment = Enum.TextYAlignment.Center

	local nameBar = Instance.new("Frame")
	nameBar.Position, nameBar.Size, nameBar.BorderSizePixel = UDim2.fromOffset(3, 63), UDim2.fromOffset(65, 11), 0
	Style.round(nameBar, 3)
	nameBar.Parent = body
	local name = label(nameBar, "", 8, CREAM, Vector2.new(0, 0), Vector2.new(65, 11))
	name.Size, name.TextScaled = UDim2.fromScale(1, 1), true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize, limit.MinTextSize = 8, 4
	limit.Parent = name

	local rule = label(body, "", 5, Color3.fromRGB(241, 230, 208), Vector2.new(5, 75), Vector2.new(61, 16))
	rule.TextWrapped, rule.TextYAlignment, rule.Visible = true, Enum.TextYAlignment.Top, false

	local badge = label(body, "", 10, CREAM, Vector2.new(-3, -3), Vector2.new(19, 19))
	badge.BackgroundTransparency = 0
	Style.round(badge, 10)
	Style.stroke(badge, CREAM, 2)
	local pill = label(body, "", 6, CREAM, Vector2.new(26, 3), Vector2.new(43, 10))
	pill.BackgroundTransparency = 0
	Style.round(pill, 5)

	return {
		group = g,
		zoom = zoom,
		rule = rule,
		id = "",
		edge = edge,
		windowGrad = windowGrad,
		windowEdge = windowEdge,
		glyph = glyph,
		nameBar = nameBar,
		name = name,
		badge = badge,
		pill = pill,
	}
end

-- Paint `c` as the move (`kind` "move") or the effect card (`kind` "card") the rules' row `row` is.
function WheelHudKit.paint(c: Card, kind: string, row: { [string]: any })
	local look = Look.of(kind, row)
	local frame, light, dark = rgb(look.frame), rgb(look.light), rgb(look.dark)
	c.edge.Color = frame
	c.windowGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, light),
		ColorSequenceKeypoint.new(0.55, frame),
		ColorSequenceKeypoint.new(1, dark),
	})
	c.windowEdge.Color = dark
	c.glyph.Text = Look.glyph(kind, row)
	c.nameBar.BackgroundColor3, c.name.Text = dark, row.name
	c.rule.Text = Look.rule(kind, row)
	c.pill.BackgroundColor3, c.pill.TextColor3, c.pill.Text = dark, light, look.word
	if look.effect then
		c.badge.BackgroundColor3, c.badge.TextColor3 = rgb(Look.EFFECT_BADGE), rgb(Look.EFFECT_BADGE_TEXT)
		c.badge.Text = `+{row.qadd}`
	else
		c.badge.BackgroundColor3, c.badge.TextColor3 = rgb(Look.MOVE_BADGE), CREAM
		c.badge.Text = tostring(row.inputs)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Panels
---------------------------------------------------------------------------------------------------------------------

export type Panel = { root: Frame, word: TextLabel, rule: TextLabel }

-- The plum panel a reel sits in, with its word on the left ("MOVE", "EFFECT") and the middle card's rule on the right.
function WheelHudKit.panel(parent: Instance, word: string, at: Vector2, dim: Vector2): Panel
	local f = Instance.new("Frame")
	f.Position, f.Size, f.BorderSizePixel = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(dim.X, dim.Y), 0
	f.BackgroundColor3, f.BackgroundTransparency, f.ClipsDescendants = PLUM, 0.07, true
	Style.round(f, 11)
	Style.stroke(f, EDGE, 2)
	f.Parent = parent
	local w = label(
		f,
		word,
		10,
		Color3.fromRGB(217, 200, 255),
		Vector2.new(11, 3),
		Vector2.new(110, 16),
		Enum.TextXAlignment.Left
	)
	w.ZIndex = 40
	local r = label(f, "", 9, CREAM, Vector2.new(100, 3), Vector2.new(dim.X - 111, 16), Enum.TextXAlignment.Right)
	r.TextTransparency, r.TextTruncate, r.ZIndex = 0.1, Enum.TextTruncate.AtEnd, 40
	return { root = f, word = w, rule = r }
end

-- The gold frame the landing card is in, with a pointer over it and one under it.
function WheelHudKit.marker(parent: Instance, centre: UDim2): Frame
	local W, H = WheelHudKit.CARD_W, WheelHudKit.CARD_H
	local f = Instance.new("Frame")
	f.AnchorPoint, f.Position, f.Size = Vector2.new(0.5, 0.5), centre, UDim2.fromOffset(W + 12, H + 4)
	f.BackgroundTransparency, f.ZIndex = 1, 30
	Style.round(f, 11)
	Style.stroke(f, GOLD, 2.4)
	f.Parent = parent
	local function tip(glyph: string, y: number, shift: number)
		local t = label(f, glyph, 10, GOLD, Vector2.new(0, 0), Vector2.new(14, 10))
		t.AnchorPoint, t.Position, t.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, y, shift), 31
	end
	tip("▼", 0, -3) -- (a pointer over the card, and one under it, kept inside the panel)
	tip("▲", 1, 3)
	return f
end

---------------------------------------------------------------------------------------------------------------------
-- The round line and the team chips
---------------------------------------------------------------------------------------------------------------------

export type Part = { text: string, colour: Color3 }

-- The pill at the top: "FIGHT 1  ·  ROUND 2  ·  ROLL 3/4", each in its colour.
function WheelHudKit.roundLine(parent: Instance): (Frame, (parts: { Part }) -> ())
	local f = Instance.new("Frame")
	f.AnchorPoint, f.Size, f.BorderSizePixel = Vector2.new(0.5, 0), UDim2.fromOffset(531, 33), 0
	f.BackgroundColor3, f.BackgroundTransparency = PLUM, 0.07
	Style.round(f, 17)
	Style.stroke(f, EDGE, 2)
	f.Parent = parent
	local t = label(f, "", 13, CREAM, Vector2.new(0, 0), Vector2.new(531, 33))
	t.RichText = true
	return f,
		function(parts)
			local out = {}
			for i, p in parts do
				local c = p.colour
				table.insert(
					out,
					`{if i > 1 then '<font transparency="0.6">  ·  </font>' else ""}<font color="rgb({math.floor(
						c.R * 255 + 0.5
					)},{math.floor(c.G * 255 + 0.5)},{math.floor(c.B * 255 + 0.5)})">{p.text}</font>`
				)
			end
			t.Text = table.concat(out)
		end
end

export type ChipState = { hp: number, maxHp: number, pw: number, down: boolean, active: boolean, offer: boolean }
export type Chip = { root: Frame, set: (s: ChipState) -> (), face: (name: string, asset: string?) -> () }

-- Role colours of a chip's portrait ring (the boards': attack red, defence blue, utility green).
local ROLE = {
	attack = Color3.fromRGB(232, 85, 58),
	defense = Color3.fromRGB(74, 151, 232),
	utility = Color3.fromRGB(68, 196, 111),
} :: { [string]: Color3 }

-- One animal's chip: portrait, name, health, and three power pips (a flame when a level can be spent).
-- `face` puts its name and portrait on when the model has streamed in (`asset` is the model's name for `Portrait`).
function WheelHudKit.chip(parent: Instance, class: string, at: number, width: number): Chip
	local f = Instance.new("Frame")
	f.Position, f.Size, f.BorderSizePixel = UDim2.fromOffset(at, 0), UDim2.fromOffset(width, 48), 0
	f.BackgroundColor3, f.BackgroundTransparency = PLUM, 0.06
	Style.round(f, 9)
	local edge = Style.stroke(f, Color3.fromRGB(75, 52, 112), 2)
	f.Parent = parent

	local ring = Instance.new("Frame")
	ring.Position, ring.Size, ring.BackgroundColor3 = UDim2.fromOffset(4, 4), UDim2.fromOffset(41, 41), RING_BG
	ring.BorderSizePixel = 0
	Style.round(ring, 21)
	local ringEdge = Style.stroke(ring, ROLE[class] or CREAM, 2.4)
	ring.Parent = f
	local who = label(
		f,
		string.upper(class),
		11,
		CREAM,
		Vector2.new(50, 2),
		Vector2.new(width - 56, 16),
		Enum.TextXAlignment.Left
	)
	who.TextTruncate = Enum.TextTruncate.AtEnd
	local track = Instance.new("Frame")
	track.Position, track.Size, track.BackgroundColor3 = UDim2.fromOffset(50, 22), UDim2.fromOffset(width - 56, 6), INK
	track.BorderSizePixel = 0
	Style.round(track, 3)
	Style.stroke(track, Color3.new(0, 0, 0), 1)
	track.Parent = f
	local fill = Instance.new("Frame")
	fill.Size, fill.BackgroundColor3, fill.BorderSizePixel = UDim2.fromScale(1, 1), Color3.new(1, 1, 1), 0
	Style.round(fill, 3)
	gradient(fill, { { 0, Color3.fromRGB(154, 240, 181) }, { 1, Color3.fromRGB(107, 224, 122) } }, 90)
	fill.Parent = track
	local pips = {}
	for i = 1, 3 do
		local p = Instance.new("Frame")
		p.Position, p.Size, p.BorderSizePixel = UDim2.fromOffset(50 + (i - 1) * 13, 35), UDim2.fromOffset(11, 5.5), 0
		Style.round(p, 2)
		Style.stroke(p, Color3.new(0, 0, 0), 1).Transparency = 0.55
		p.Parent = f
		pips[i] = p
	end
	local flame = label(f, "🔥", 13, CREAM, Vector2.new(width - 24, 27), Vector2.new(20, 18))
	flame.Visible = false
	local gone = label(
		f,
		"DOWN",
		11,
		Color3.fromRGB(255, 120, 100),
		Vector2.new(50, 17),
		Vector2.new(width - 56, 16),
		Enum.TextXAlignment.Left
	)
	gone.Visible = false

	return {
		root = f,
		face = function(display: string, asset: string?)
			who.Text = display
			if asset and ring:FindFirstChildOfClass("ViewportFrame") == nil then
				local view = Portrait.new(ring, asset, { size = UDim2.fromScale(1, 1), background = RING_BG })
				local corner = view:FindFirstChildOfClass("UICorner")
				if corner then
					corner.CornerRadius = UDim.new(0.5, 0)
				end
			end
		end,
		set = function(s: ChipState)
			fill.Size = UDim2.fromScale(math.clamp(s.hp / math.max(1, s.maxHp), 0, 1), 1)
			local level = math.min(3, math.floor(s.pw / 100))
			for i, p in pips do
				p.BackgroundColor3 = if i <= level then GOLD else Color3.fromRGB(70, 60, 85)
			end
			flame.Visible = s.offer and not s.down
			gone.Visible = s.down
			track.Visible = not s.down
			edge.Color = if s.active then GOLD else Color3.fromRGB(75, 52, 112)
			ringEdge.Color = if s.active then GOLD else (ROLE[class] or CREAM)
			f.BackgroundTransparency = if s.down then 0.45 else 0.06
		end,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- The SPECIAL button
---------------------------------------------------------------------------------------------------------------------

export type SpecialButton = { button: TextButton, set: (level: number, sub: string) -> () }

-- The boards' SPECIAL button (pc-05): a gold face (#ffd23c down to #f2b632) in a dark gold edge on a drop shadow, the
-- word SPECIAL with a star for each whole level the bar holds, and a line under it. `size` is in deck units (the board's
-- is 330 x 56 at 1280 wide; the deck gives it more for a thumb). `onClick` is called when it is pressed.
function WheelHudKit.special(parent: Instance, size: Vector2, onClick: () -> ()): SpecialButton
	local b = Instance.new("TextButton")
	b.Name, b.Size, b.Text, b.AutoButtonColor = "Special", UDim2.fromOffset(size.X, size.Y), "", false
	b.BackgroundTransparency = 1
	b.Parent = parent
	local shadow = Instance.new("Frame") -- the board's 0 4px 0 shadow
	shadow.Name = "Shadow"
	shadow.Size, shadow.Position = UDim2.fromScale(1, 1), UDim2.fromOffset(0, 4)
	shadow.BackgroundColor3, shadow.BackgroundTransparency, shadow.BorderSizePixel = Color3.new(0, 0, 0), 0.6, 0
	Style.round(shadow, 16)
	shadow.Parent = b
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size, face.BackgroundColor3, face.BorderSizePixel = UDim2.fromScale(1, 1), Color3.new(1, 1, 1), 0
	Style.round(face, 16)
	Style.stroke(face, rgb(0x6b4a0a), 3)
	gradient(face, { { 0, rgb(0xffd23c) }, { 1, rgb(0xf2b632) } }, 90)
	face.Parent = b
	local ink = rgb(0x3a2606)
	local title = label(face, "SPECIAL", 28, ink, Vector2.new(0, 9), Vector2.new(size.X, 34))
	local sub = label(face, "", 15, ink, Vector2.new(0, 46), Vector2.new(size.X, 20))
	sub.TextTransparency = 0.15
	local function rest()
		face.Position = UDim2.fromOffset(0, 0)
	end
	b.MouseButton1Down:Connect(function()
		face.Position = UDim2.fromOffset(0, 3) -- (it sinks into its shadow)
	end)
	b.MouseButton1Up:Connect(rest)
	b.MouseLeave:Connect(rest)
	b.Activated:Connect(onClick)
	return {
		button = b,
		set = function(level: number, line: string)
			title.Text = `SPECIAL  {string.rep("★", level)}`
			sub.Text = line
		end,
	}
end

return WheelHudKit
