--!strict
-- Rumble Turns' cards (STATION-258, decisions 0163 and 0164; the concept sheet s_cards and the HUD design board's
-- card faces): a power card in its suit's colour with a gold rim, its stars, its cost gem, its animal's 3D portrait in
-- the art window (painted art would need uploads), its film's title on a cream ribbon inside the card, its suit and a
-- foot with the chain it needs and its stamina; a move card (Sweep, Double, Drain) in its own colour with its icon,
-- what it does and its extra presses; a mini card for the press strip. Display only: HudRumble decides what is
-- playable and the words of every state.
--
-- API (sizes in board px inside the menu's scaled frame, which is never under 1 design unit a px; `compact` is a
-- phone):
--   RumbleCards.size(c, compact?): Vector2   w = 104 (phone 74) x (1 + 0.12 a star past the first), a move card 104
--                                            (74); h = 1.4 w: the bigger the card, the longer the chain
--   RumbleCards.colour(c): Color3            attack berry, defence sky, utility leaf; Sweep sun, Double gold, Drain purple
--   RumbleCards.face(parent, c, o?): Frame   the card at size(c, o.compact), AnchorPoint and Position left to the
--                                            caller; laid out in fractions of its width (k = w/110), every text 12 or
--                                            more. A phone card has no title ribbon or suit word (a taller picture).
--       o.art     an asset name for the portrait (the first living team animal of the suit); nil shows the suit's icon
--       o.title   the film's title ("SUNFALL"); nil shows the card's name ("ATTACK ★★")
--       o.off     why it cannot be played, short ("DEFENCE ONLY"): an ink veil and a berry ribbon, and the card's
--                 "Kind" attribute is "off"
--       o.warn    a gold ribbon in the same place ("NEEDS 6: WASTED"), shown only when not off
--       o.on      an ink pill on the top-left corner ("ON LION"): the card is on another animal
--       o.chosen  the tick ("Chosen", AnchorPoint 0.5, so it can pop) on the top-left corner
--       o.sell    a gold "SELL +n" ribbon with the stamina icon (sell mode)
--     Nothing rotates (the art is a ViewportFrame).
--   RumbleCards.mini(parent, c): Frame       30x40: the colour and its stars, or SWP / DBL / DRN
--   RumbleCards.text(parent, s, size, colour?): TextLabel   FredokaOne that shrinks to fit its box (up to `size`),
--                                            wrapping when the box has room for lines, never under Style.MIN_TEXT; the
--                                            Rumble menu modules share it. Never set its TextWrapped to false: Roblox
--                                            then turns TextScaled off and the text drops to 8

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RumbleRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RumbleRules"))
local Style = require(script.Parent:WaitForChild("Style"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local RumbleArt = require(script.Parent:WaitForChild("RumbleArt"))

local C, N = Style.C, Style.N
local WHITE = Color3.new(1, 1, 1)
local SMALL = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.ExtraBold)
local CENTRE_X, CENTRE_Y = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center

type Card = RumbleRules.Card
export type Options = {
	art: string?,
	title: string?,
	compact: boolean?,
	chosen: boolean?,
	sell: number?,
	off: string?, -- the berry ribbon's short words ("DEFENCE ONLY", "NEEDS A MOVE", "NO STAMINA", "SOLD")
	warn: string?, -- gold ribbon, ink words (desk "NEEDS 6: WASTED" / "CHAIN 3/6"; phone "WASTED" / "3/6")
	on: string?, -- ink pill at the top left, white edge ("ON LION")
}

local RumbleCards = {}

local SUIT = { attack = "ATTACK", defense = "DEFENCE", utility = "UTILITY" } :: { [string]: string }
local COLOUR = {
	attack = C.bad,
	defense = C.info,
	utility = C.good,
	sweep = C.accent,
	double = C.gold,
	drain = N.main,
} :: { [string]: Color3 }
local ICON = {
	attack = "paw",
	defense = "shield",
	utility = "boon_focus",
	sweep = "boon_roar",
	double = "boon_twin",
	drain = "boon_mend",
} :: { [string]: string }
local SHORT = { sweep = "SWP", double = "DBL", drain = "DRN" } :: { [string]: string }
local BASE, BASE_PHONE = 104, 74
local ROUND = UDim.new(0.5, 0)

-- A move card is suit "move" with its kind in `move`; everything else is keyed by its suit.
local function kind(c: Card): string
	return c.move or c.suit
end

function RumbleCards.size(c: Card, compact: boolean?): Vector2
	local base = if compact then BASE_PHONE else BASE
	local w = if c.move then base else math.round(base * (1 + 0.12 * (c.stars - 1)))
	return Vector2.new(w, math.round(1.4 * w))
end

function RumbleCards.colour(c: Card): Color3
	return COLOUR[kind(c)] or C.muted
end

function RumbleCards.text(parent: Instance, s: string, size: number, colour: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.Text = s
	l.TextColor3 = colour or C.ink
	l.TextScaled = true -- this turns TextWrapped on; TextWrapped = false after it would turn TextScaled off
	l.ZIndex = 2
	local fit = Instance.new("UITextSizeConstraint")
	fit.MinTextSize, fit.MaxTextSize = Style.MIN_TEXT, math.max(Style.MIN_TEXT, math.floor(size))
	fit.Parent = l
	l.Parent = parent
	return l
end

-- White words with a thick ink edge, the concepts' lettering on a strong colour.
local function inked(l: TextLabel, thick: number?)
	local s = Instance.new("UIStroke")
	s.Color, s.Thickness, s.ApplyStrokeMode = C.ink, thick or 1.5, Enum.ApplyStrokeMode.Contextual
	s.Parent = l
end

local function box(parent: Instance, colour: Color3, radius: UDim, z: number): Frame
	local f = Style.frame(parent, UDim2.new(), colour)
	f.ZIndex = z
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = f
	return f
end

local function place(g: GuiObject, x: number, y: number, w: number, h: number)
	g.Position, g.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
end

-- A row of icons and words, as wide as they are, centred on its height.
local function strip(parent: Instance, gap: number, z: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency, f.ZIndex, f.AutomaticSize = 1, z, Enum.AutomaticSize.X
	local l = Style.list(f, gap, true)
	l.VerticalAlignment = CENTRE_Y
	f.Parent = parent
	return f
end

-- Nunito words as wide as they are (in a strip).
local function word(parent: Instance, s: string, size: number, colour: Color3, z: number, order: number): TextLabel
	local l = Style.small(parent, s, size, colour, UDim2.fromOffset(0, size + 2))
	l.AutomaticSize, l.TextWrapped, l.ZIndex, l.LayoutOrder = Enum.AutomaticSize.X, false, z, order
	return l
end

-- The face every card shares: the shadow, the colour fading to ink at the foot, the gold rim inside an ink edge.
local function shell(parent: Instance, c: Card, o: Options): (Frame, number, number, number, Color3)
	local colour = RumbleCards.colour(c)
	local size = RumbleCards.size(c, o.compact)
	local w, h = size.X, size.Y
	local k = w / 110
	local card = Instance.new("Frame")
	card.Name, card.BackgroundTransparency, card.Size = "Card", 1, UDim2.fromOffset(w, h)
	Style.lip(card, math.round(12 * k))
	local face = box(card, WHITE, UDim.new(0, 12 * k), 0)
	face.Name, face.Size = "Face", UDim2.fromScale(1, 1)
	Style.stroke(face, C.ink, 2)
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, colour:Lerp(WHITE, 0.1)),
		ColorSequenceKeypoint.new(0.55, colour),
		ColorSequenceKeypoint.new(1, colour:Lerp(C.ink, 0.53)),
	})
	shade.Rotation = 90 -- keypoint 0 at the top
	shade.Parent = face
	local t = math.max(2, 3 * k) -- a UIStroke draws outside its frame: the rim frame sits t inside the edge
	local rim = box(card, WHITE, UDim.new(0, 12 * k - t), 1)
	rim.Name, rim.BackgroundTransparency = "Rim", 1
	rim.Position, rim.Size = UDim2.fromOffset(t, t), UDim2.new(1, -2 * t, 1, -2 * t)
	Style.stroke(rim, C.gold, t)
	card.Parent = parent
	return card, w, h, k, colour
end

-- The cost gem on the top-right corner: a white diamond with the number.
local function gem(card: Frame, w: number, k: number, cost: number)
	local g = math.max(26 * k, 20)
	local cx, cy = w - 22 * k + g / 2, -6 * k + g / 2
	local d = box(card, WHITE, UDim.new(0, 3), 6)
	d.Name, d.AnchorPoint, d.Rotation = "Gem", Vector2.new(0.5, 0.5), 45
	d.Position, d.Size = UDim2.fromOffset(cx, cy), UDim2.fromOffset(g * 0.72, g * 0.72)
	Style.stroke(d, C.ink, 2)
	local n = Style.text(card, tostring(cost), math.max(12, 14 * k), C.ink, UDim2.fromOffset(g, g))
	n.AnchorPoint, n.Position, n.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromOffset(cx, cy), 7
	n.TextXAlignment, n.TextWrapped = Enum.TextXAlignment.Center, false
end

-- The foot pill: words and icons on the left (the chain), the stamina icon and the cost on the right.
local function foot(card: Frame, w: number, h: number, k: number): (Frame, Frame)
	local fh = math.max(17 * k, 16)
	local f = box(card, C.ink, ROUND, 3)
	f.Name, f.BackgroundTransparency = "Foot", 0.15
	place(f, 6 * k, h - 5 * k - fh, w - 12 * k, fh)
	local left, right = strip(f, 2, 4), strip(f, 2, 4)
	left.AnchorPoint, left.Position, left.Size = Vector2.new(0, 0.5), UDim2.new(0, 5, 0.5, 0), UDim2.fromOffset(0, 14)
	right.AnchorPoint, right.Position, right.Size =
		Vector2.new(1, 0.5), UDim2.new(1, -5, 0.5, 0), UDim2.fromOffset(0, 14)
	return left, right
end

local function stamina(right: Frame, cost: number)
	local i = RumbleArt.icon(right, "stamina", 12)
	i.ZIndex, i.LayoutOrder = 4, 1
	word(right, tostring(cost), 12, C.sand, 4, 2)
end

-- A ribbon across the card's picture, growing down to fit its words: why it is off, or a warning.
local function ribbon(card: Frame, w: number, h: number, k: number, fill: Color3, words: string, ink: Color3, z: number)
	local r = box(card, fill, UDim.new(0, 6), z)
	r.Name, r.AutomaticSize = "Ribbon", Enum.AutomaticSize.Y
	place(r, 5 * k, 26 * k + 0.12 * h, w - 10 * k, 30 * k)
	Style.stroke(r, C.ink, 2)
	local l = Style.list(r, 0)
	l.HorizontalAlignment, l.VerticalAlignment = CENTRE_X, CENTRE_Y
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 3), UDim.new(0, 3)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 2), UDim.new(0, 2)
	pad.Parent = r
	local t = Style.small(r, string.upper(words), 12, ink)
	t.TextXAlignment, t.ZIndex, t.LineHeight = Enum.TextXAlignment.Center, z + 1, 0.95
end

-- The states on top of a card: off (veil and why), warn, on another animal, chosen, for sale.
local function states(card: Frame, w: number, h: number, k: number, o: Options)
	if o.off then
		local veil = box(card, C.ink, UDim.new(0, 12 * k), 8)
		veil.Name, veil.Size, veil.BackgroundTransparency = "Off", UDim2.fromScale(1, 1), 0.55
		ribbon(card, w, h, k, C.bad, o.off, WHITE, 9)
		card:SetAttribute("Kind", "off")
	elseif o.warn then
		ribbon(card, w, h, k, C.gold, o.warn, C.ink, 9)
	end
	if o.sell then
		local r = box(card, C.gold, UDim.new(0, 6), 11)
		r.Name = "Sell"
		place(r, -4 * k, h - 52 * k, w + 8 * k, 28 * k)
		Style.stroke(r, C.ink, 2)
		local row = strip(r, 3, 12)
		row.AnchorPoint, row.Position, row.Size =
			Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(0, 28 * k)
		local size = math.max(12, 15 * k)
		local l = Style.text(row, `SELL +{o.sell}`, size, C.ink, UDim2.fromOffset(0, size + 4))
		l.AutomaticSize, l.TextWrapped, l.ZIndex, l.LayoutOrder = Enum.AutomaticSize.X, false, 12, 1
		local i = RumbleArt.icon(row, "stamina", size)
		i.ZIndex, i.LayoutOrder = 12, 2
	end
	if o.on then
		local pill = Style.small(card, o.on, 12, C.sand, UDim2.fromOffset(0, math.max(18 * k, 16)))
		pill.Name, pill.Position, pill.ZIndex = "On", UDim2.fromOffset(-4 * k, -8 * k), 13
		pill.AutomaticSize, pill.TextWrapped = Enum.AutomaticSize.X, false
		pill.TextXAlignment, pill.BackgroundColor3, pill.BackgroundTransparency = Enum.TextXAlignment.Center, C.ink, 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = ROUND
		corner.Parent = pill
		Style.stroke(pill, WHITE, 2)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
		pad.Parent = pill
	end
	if o.chosen then
		local tick = RumbleArt.tick(card, math.round(30 * k))
		tick.Name, tick.AnchorPoint, tick.Position, tick.ZIndex =
			"Chosen", Vector2.new(0.5, 0.5), UDim2.fromOffset(5 * k, 5 * k), 14
	end
end

-- The suit's sunburst and the animal's portrait (or the suit's icon) in a window.
local function picture(window: Frame, colour: Color3, art: string?, icon: string)
	local rays = Instance.new("ImageLabel") -- the concepts' sunburst behind the animal
	rays.BackgroundTransparency, rays.Image = 1, Style.image("hatch_burst")
	rays.ImageColor3, rays.ImageTransparency = colour:Lerp(WHITE, 0.45), 0.35
	rays.AnchorPoint, rays.Position, rays.Size =
		Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.55), UDim2.fromScale(1.7, 1.7)
	rays.SizeConstraint, rays.ZIndex = Enum.SizeConstraint.RelativeXX, 2
	rays.Parent = window
	if art then
		local view = Portrait.new(window, art, { size = UDim2.fromScale(1, 1), zoom = 0.85 })
		view.BackgroundTransparency, view.ZIndex = 1, 3
	else
		local i = Style.icon(window, icon, 40)
		i.AnchorPoint, i.Position, i.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.6, 0.6)
		i.SizeConstraint, i.ZIndex = Enum.SizeConstraint.RelativeYY, 3
	end
end

local function powerCard(parent: Instance, c: Card, o: Options): Frame
	local card, w, h, k, colour = shell(parent, c, o)
	local stars = strip(card, 1, 5)
	stars.AutomaticSize, stars.Name = Enum.AutomaticSize.None, "Stars"
	place(stars, 0, 6 * k, w, 18 * k);
	(stars:FindFirstChildOfClass("UIListLayout") :: UIListLayout).HorizontalAlignment = CENTRE_X
	for n = 1, c.stars do
		local s = RumbleArt.icon(stars, "star", 15 * k)
		s.ZIndex, s.LayoutOrder = 5, n
	end
	gem(card, w, k, RumbleRules.cost(c))

	local aw, ah = math.round(0.82 * w), math.round((if o.compact then 0.58 else 0.4) * h)
	local window = box(card, colour:Lerp(C.ink, 0.5), UDim.new(0, 8 * k), 2)
	window.Name, window.ClipsDescendants = "Art", true
	place(window, (w - aw) / 2, 26 * k, aw, ah)
	Style.stroke(window, C.ink, 2)
	picture(window, colour, o.art, ICON[c.suit] or "paw")

	local left, right = foot(card, w, h, k)
	local chain = RumbleRules.CHAIN[c.stars] or 0
	if o.compact then -- no room for the word on a phone: the chain's icon
		local i = Style.icon(left, "boon_chain", 12)
		i.ZIndex, i.LayoutOrder = 4, 1
		word(left, tostring(chain), 12, C.sand, 4, 2)
	else
		word(left, `CHAIN {chain}`, 12, C.sand, 4, 1)
		-- the title on a cream ribbon inside the card, two lines when it needs them; the suit under it
		local ry, rw, rh = 26 * k + ah - 6 * k, 0.92 * w, 0.24 * w
		local band = box(card, C.sand, UDim.new(0, 6), 4)
		band.Name = "Title"
		place(band, (w - rw) / 2, ry, rw, rh)
		Style.stroke(band, C.ink, 2)
		local title = RumbleCards.text(
			band,
			o.title and string.upper(o.title) or `{SUIT[c.suit]} {string.rep("★", c.stars)}`,
			13 * k,
			C.ink
		)
		title.Position, title.Size, title.ZIndex, title.LineHeight =
			UDim2.fromOffset(3, 0), UDim2.new(1, -6, 1, 0), 5, 0.85
		local footTop = h - 5 * k - math.max(17 * k, 16)
		local suit = Style.small(card, SUIT[c.suit] or string.upper(c.suit), 12, WHITE, UDim2.fromOffset(w, 16))
		suit.Position = UDim2.fromOffset(0, (ry + rh + footTop) / 2 - 8)
		suit.TextXAlignment, suit.TextWrapped, suit.ZIndex = Enum.TextXAlignment.Center, false, 4
		inked(suit)
	end
	stamina(right, RumbleRules.cost(c))
	states(card, w, h, k, o)
	return card
end

local function moveCard(parent: Instance, c: Card, o: Options): Frame
	local card, w, h, k, colour = shell(parent, c, o)
	local move = RumbleRules.MOVE_CARDS[kind(c)] or { name = kind(c), cost = 0, extra = 1, about = "" }
	local name = RumbleCards.text(card, string.upper(move.name), 15 * k, WHITE)
	place(name, 6 * k, 6 * k, w - 34 * k, 18 * k)
	name.TextXAlignment, name.ZIndex = Enum.TextXAlignment.Left, 5
	inked(name, 2)
	gem(card, w, k, RumbleRules.cost(c))

	local footTop = h - 5 * k - math.max(17 * k, 16)
	-- the move's icon in a round window; on a phone (no small print) as big as the card allows
	local d = if o.compact then math.min(w - 16 * k, footTop - 28 * k - 6) else 48 * k
	local window = box(card, colour:Lerp(C.ink, 0.45), ROUND, 2)
	window.Name = "Art"
	place(window, (w - d) / 2, 28 * k, d, d)
	Style.stroke(window, C.ink, 2)
	local i = Style.icon(window, ICON[kind(c)] or "paw", 40)
	i.AnchorPoint, i.Position, i.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.86, 0.86)
	i.ZIndex = 3

	if not o.compact then -- three lines of small print do not fit a phone's card
		local top = 28 * k + d + 4 * k
		local about = RumbleCards.text(card, move.about, 12, WHITE)
		about.FontFace = SMALL
		place(about, 5 * k, top, w - 10 * k, footTop - top - 2)
		about.TextStrokeColor3, about.TextStrokeTransparency, about.ZIndex = C.ink, 0.2, 4
	end
	local left, right = foot(card, w, h, k)
	word(left, `+{move.extra}`, 12, C.sand, 4, 1)
	local chain = Style.icon(left, "boon_chain", 12)
	chain.ZIndex, chain.LayoutOrder = 4, 2
	stamina(right, RumbleRules.cost(c))
	states(card, w, h, k, o)
	return card
end

function RumbleCards.face(parent: Instance, c: Card, o: Options?): Frame
	local opts = o or {}
	return if c.move then moveCard(parent, c, opts) else powerCard(parent, c, opts)
end

function RumbleCards.mini(parent: Instance, c: Card): Frame
	local f = box(parent, RumbleCards.colour(c), UDim.new(0, 5), 1)
	f.Name, f.Size = "Mini", UDim2.fromOffset(30, 40)
	Style.stroke(f, C.ink, 2)
	local move = c.move
	local l = Style.text(f, if move then SHORT[move] or "MOV" else string.rep("★\n", c.stars - 1) .. "★", 12, WHITE)
	l.Size, l.AutomaticSize, l.ZIndex = UDim2.fromScale(1, 1), Enum.AutomaticSize.None, 2
	l.TextXAlignment, l.TextWrapped, l.LineHeight = Enum.TextXAlignment.Center, false, 0.85
	l.TextColor3 = if move then WHITE else N.gold
	inked(l)
	return f
end

return RumbleCards
