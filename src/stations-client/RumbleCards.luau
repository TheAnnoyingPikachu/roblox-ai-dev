--!strict
-- Rumble Turns' cards (STATION-258, decision 0163; the concept sheet s_cards): a power card in its suit's colour with
-- a gold rim, its cost gem, its stars, its animal's 3D portrait in the art window (painted art would need uploads), its
-- film's title on a cream ribbon and the chain it needs; a move card (Sweep, Double, Drain) in its own colour with its
-- icon and its extra presses; a mini card for a plan row. Display only: HudRumble decides what is playable.
--
-- API (sizes in design units; `compact` is a phone):
--   RumbleCards.size(c, compact?): Vector2   ★ 110x154, ★★ 126x176, ★★★ 142x198, a move card 96x134, x0.7 on a phone:
--                                            the bigger the card, the longer the chain
--   RumbleCards.colour(c): Color3            attack berry, defence sky, utility leaf; Sweep sun, Double gold, Drain purple
--   RumbleCards.face(parent, c, o?): Frame   the card at size(c, o.compact), AnchorPoint and Position left to the caller.
--       o.art     an asset name for the portrait (the first living team animal of the suit); nil shows the suit's icon
--       o.title   the film's title ("SUNFALL"); nil shows "★★ POWER"
--       o.off     why it cannot be played: greyed with a berry ribbon, and the frame's "Kind" attribute is "off"
--       o.chosen  a gold check;  o.sell  a "+n STAM" ribbon (sell mode)
--     Everything inside is laid out in fractions, so resizing the frame re-lays it. Its "Face" child holds the ink
--     UIStroke that HudRumble's cursor turns white; nothing rotates (the art is a ViewportFrame).
--   RumbleCards.mini(parent, c): Frame       30x40: the colour and its stars, or SWP / DBL / DRN
--   RumbleCards.text(parent, s, size, colour?): TextLabel   FredokaOne that shrinks to fit its box (up to `size`),
--                                            wrapping when the box has room for lines, never under Style.MIN_TEXT; the
--                                            three Rumble menu modules share it. Never set its TextWrapped to false:
--                                            Roblox then turns TextScaled off and the text drops to 8

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RumbleRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RumbleRules"))
local Style = require(script.Parent:WaitForChild("Style"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local RumbleArt = require(script.Parent:WaitForChild("RumbleArt"))

local C, N = Style.C, Style.N
local WHITE = Color3.new(1, 1, 1)
local SMALL = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.ExtraBold)

type Card = RumbleRules.Card
export type Options = { art: string?, title: string?, off: string?, chosen: boolean?, sell: number?, compact: boolean? }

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
local SIZE = { Vector2.new(110, 154), Vector2.new(126, 176), Vector2.new(142, 198) }
local MOVE = Vector2.new(96, 134)
local PHONE = 0.7

-- A move card is suit "move" with its kind in `move`; everything else is keyed by its suit.
local function kind(c: Card): string
	return c.move or c.suit
end

function RumbleCards.size(c: Card, compact: boolean?): Vector2
	local s = if c.move then MOVE else SIZE[c.stars] or SIZE[1]
	return if compact then Vector2.new(math.floor(s.X * PHONE), math.floor(s.Y * PHONE)) else s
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

-- `gui` at (x, y) with size (w, h) in the base card's units, as fractions so the card can be any size.
local function at(gui: GuiObject, base: Vector2, x: number, y: number, w: number, h: number)
	gui.Position = UDim2.fromScale(x / base.X, y / base.Y)
	gui.Size = UDim2.fromScale(w / base.X, h / base.Y)
end

local function box(parent: Instance, colour: Color3, radius: UDim, z: number): Frame
	local f = Style.frame(parent, UDim2.new(), colour)
	f.ZIndex = z
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = f
	return f
end

local ROUND = UDim.new(0.5, 0)

-- `n` small squares in a row filling `parent`'s height: a card's presses.
local function squares(parent: Instance, n: number, colour: Color3)
	local row = Instance.new("Frame")
	row.BackgroundTransparency, row.Size, row.ZIndex = 1, UDim2.fromScale(1, 1), 2
	local list = Style.list(row, 2, true)
	list.HorizontalAlignment, list.VerticalAlignment = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	for _ = 1, n do
		local sq = box(row, colour, UDim.new(0, 2), 3)
		sq.Size, sq.SizeConstraint = UDim2.fromScale(0.55, 0.55), Enum.SizeConstraint.RelativeYY
	end
	row.Parent = parent
end

-- The state on top of a card: greyed with why, the gold check, the sale ribbon.
local function states(card: Frame, o: Options, grow: number)
	if o.off then
		local veil = box(card, C.ink, UDim.new(0, 12), 8)
		veil.Name, veil.Size, veil.BackgroundTransparency = "Off", UDim2.fromScale(1, 1), 0.45
		-- room for the longest reason at Style.MIN_TEXT: two lines on a desk, three on a phone (higher, over the art,
		-- clear of the phone's two-line title)
		local ribbon = box(card, C.bad, UDim.new(0, 4), 9)
		ribbon.AnchorPoint, ribbon.Position, ribbon.Size =
			Vector2.new(0.5, 0.5),
			UDim2.fromScale(0.5, if o.compact then 0.4 else 0.46),
			UDim2.new(1, 8, 0.15, if o.compact then 24 else 4)
		Style.stroke(ribbon, C.ink, 2)
		local why = RumbleCards.text(ribbon, string.upper(o.off), 13 * grow, WHITE)
		-- inset off the ends, which the fan's next card covers
		why.Position, why.Size, why.ZIndex = UDim2.fromScale(0.1, 0), UDim2.fromScale(0.8, 1), 10
		inked(why)
		card:SetAttribute("Kind", "off")
	end
	if o.sell then
		local ribbon = box(card, C.good, UDim.new(0, 4), 9)
		ribbon.Name, ribbon.AnchorPoint = "Sell", Vector2.new(0.5, 0.5)
		ribbon.Position, ribbon.Size = UDim2.fromScale(0.5, 0.62), UDim2.new(1, 8, 0.14, 0)
		Style.stroke(ribbon, C.ink, 2)
		local words = RumbleCards.text(ribbon, `+{o.sell} STAM`, 15 * grow, WHITE)
		words.Size, words.ZIndex = UDim2.fromScale(1, 1), 10
		inked(words)
	end
	if o.chosen then
		local tick = RumbleArt.tick(card, 22) -- on the art's top-right corner: the banner, gem and title stay readable
		tick.Name, tick.AnchorPoint = "Chosen", Vector2.new(1, 0)
		tick.Position, tick.Size = UDim2.new(1, -6, 0.32, 0), UDim2.fromScale(0.22, 0.22)
		tick.SizeConstraint, tick.ZIndex = Enum.SizeConstraint.RelativeXX, 9 -- a fifth of the card's width, at any size
	end
end

-- The face every card shares: the shadow, the colour fading to ink at the bottom, the ink edge.
local function shell(parent: Instance, c: Card, o: Options): (Frame, Frame, Color3)
	local colour = RumbleCards.colour(c)
	local size = RumbleCards.size(c, o.compact)
	local card = Instance.new("Frame")
	card.Name, card.BackgroundTransparency = "Card", 1
	card.Size = UDim2.fromOffset(size.X, size.Y)
	Style.lip(card, 12)
	local face = box(card, WHITE, UDim.new(0, 12), 0)
	face.Name, face.Size = "Face", UDim2.fromScale(1, 1)
	Style.stroke(face, C.ink, 3)
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new(colour:Lerp(WHITE, 0.12), colour:Lerp(C.ink, 0.35))
	shade.Rotation = 90 -- keypoint 0 at the top
	shade.Parent = face
	card.Parent = parent
	return card, face, colour
end

local function gem(card: Frame, base: Vector2, x: number, y: number, d: number, cost: number, grow: number)
	local g = box(card, C.info, ROUND, 6)
	g.Name = "Gem"
	at(g, base, x - d / 2, y - d / 2, d, d)
	local ring = Style.stroke(g, WHITE, 2)
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local n = RumbleCards.text(g, tostring(cost), 18 * grow, WHITE)
	n.Size, n.ZIndex = UDim2.fromScale(1, 1), 7
	inked(n)
end

local function powerCard(parent: Instance, c: Card, o: Options): Frame
	local card, _, colour = shell(parent, c, o)
	local base = Vector2.new(126, 176) -- the ★★ card; the others are the same shape
	local grow = (SIZE[c.stars] or SIZE[1]).X / base.X
	local rim = box(card, WHITE, UDim.new(0, 9), 1)
	rim.BackgroundTransparency, rim.Position, rim.Size = 1, UDim2.fromOffset(5, 5), UDim2.new(1, -10, 1, -10)
	Style.stroke(rim, C.gold, 3)

	local banner = box(card, colour:Lerp(C.ink, 0.3), UDim.new(0, 6), 3)
	at(banner, base, 9, 8, 84, 22)
	Style.stroke(banner, C.gold, 2)
	local suit = RumbleCards.text(banner, SUIT[c.suit] or string.upper(c.suit), 18 * grow, WHITE)
	suit.Size, suit.ZIndex = UDim2.fromScale(1, 1), 4
	inked(suit)
	gem(card, base, 110, 17, 30, RumbleRules.cost(c), grow)

	local stars = RumbleCards.text(card, string.rep("★", c.stars), 30 * grow, N.gold)
	at(stars, base, 8, 28, 110, 30) -- over the art's top edge, as big as the concepts' stars
	stars.ZIndex = 5
	inked(stars, 2)

	local window = box(card, colour:Lerp(C.ink, 0.5), UDim.new(0, 8), 2)
	window.Name, window.ClipsDescendants = "Art", true
	at(window, base, 12.5, 54, 101, 74)
	Style.stroke(window, C.ink, 2)
	local rays = Instance.new("ImageLabel") -- the concepts' sunburst behind the animal
	rays.BackgroundTransparency, rays.Image = 1, Style.image("hatch_burst")
	rays.ImageColor3, rays.ImageTransparency = colour:Lerp(WHITE, 0.45), 0.35
	rays.AnchorPoint, rays.Position, rays.Size =
		Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.55), UDim2.fromScale(1.7, 1.7)
	rays.SizeConstraint, rays.ZIndex = Enum.SizeConstraint.RelativeXX, 2
	rays.Parent = window
	if o.art then
		local view = Portrait.new(window, o.art, { size = UDim2.fromScale(1, 1), zoom = 0.85 })
		view.BackgroundTransparency, view.ZIndex = 1, 3
	else
		local icon = Style.icon(window, ICON[c.suit] or "paw", 40)
		icon.AnchorPoint, icon.Position, icon.Size =
			Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.6, 0.6)
		icon.SizeConstraint, icon.ZIndex = Enum.SizeConstraint.RelativeYY, 3
	end

	local ribbon = box(card, C.sand, UDim.new(0, 6), 4)
	ribbon.Name = "Title"
	if o.compact then -- two lines up over the art's foot: at Style.MIN_TEXT a long title does not fit one on a phone
		at(ribbon, base, 6, 104, 114, 44)
	else
		at(ribbon, base, 6, 124, 114, 24)
	end
	Style.stroke(ribbon, C.ink, 2)
	local title = RumbleCards.text(
		ribbon,
		string.upper(o.title or `{string.rep("★", c.stars)} POWER`),
		(if o.compact then 14 else 20) * grow,
		C.ink
	)
	title.Size, title.ZIndex = UDim2.new(1, -6, 1, 0), 5
	title.Position = UDim2.fromOffset(3, 0)

	local chain = RumbleRules.CHAIN[c.stars] or 0
	local foot = box(card, C.ink, ROUND, 3)
	foot.Name = "Chain"
	at(foot, base, 14, 152, 98, 18)
	if o.compact then -- no room for the word on a phone: the presses alone
		squares(foot, c.stars + 1, WHITE)
	else
		local word = RumbleCards.text(foot, `CHAIN {chain}`, 12 * grow, WHITE)
		word.Position, word.Size = UDim2.fromScale(0.06, 0), UDim2.fromScale(0.52, 1)
		local right = Instance.new("Frame")
		right.BackgroundTransparency, right.Position, right.Size = 1, UDim2.fromScale(0.58, 0), UDim2.fromScale(0.38, 1)
		right.Parent = foot
		squares(right, c.stars + 1, WHITE)
	end
	states(card, o, grow)
	return card
end

local function moveCard(parent: Instance, c: Card, o: Options): Frame
	local card, _, colour = shell(parent, c, o)
	local move = RumbleRules.MOVE_CARDS[kind(c)] or { name = kind(c), cost = 0, extra = 1, about = "" }
	local base = MOVE
	local rim = box(card, WHITE, UDim.new(0, 8), 1)
	rim.BackgroundTransparency, rim.Position, rim.Size = 1, UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -8)
	Style.stroke(rim, WHITE, 2).Transparency = 0.35

	local name = RumbleCards.text(card, string.upper(move.name), 15, WHITE)
	at(name, base, 6, 6, 62, 18)
	inked(name, 2)
	gem(card, base, 81, 15, 24, RumbleRules.cost(c), 0.85)

	local window = box(card, colour:Lerp(C.ink, 0.45), ROUND, 2)
	window.Name = "Art"
	at(window, base, 25, 26, 46, 46)
	Style.stroke(window, C.ink, 2)
	local icon = Style.icon(window, ICON[kind(c)] or "paw", 40)
	icon.AnchorPoint, icon.Position, icon.Size =
		Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.86, 0.86)
	icon.ZIndex = 3

	if not o.compact then -- three lines of small print do not fit a phone's card
		local about = RumbleCards.text(card, move.about, 12, WHITE)
		about.FontFace = SMALL
		at(about, base, 5, 74, 86, 40)
		about.TextStrokeColor3, about.TextStrokeTransparency = C.ink, 0.2
	end
	local foot = box(card, C.ink, ROUND, 3)
	foot.Name = "Extra"
	at(foot, base, 8, 115, 80, 14)
	if o.compact then
		squares(foot, move.extra, colour:Lerp(WHITE, 0.3))
	else
		local word = RumbleCards.text(foot, "EXTRA", 12, WHITE)
		word.Position, word.Size = UDim2.fromScale(0.06, 0), UDim2.fromScale(0.5, 1)
		local right = Instance.new("Frame")
		right.BackgroundTransparency, right.Position, right.Size = 1, UDim2.fromScale(0.56, 0), UDim2.fromScale(0.4, 1)
		right.Parent = foot
		squares(right, move.extra, colour:Lerp(WHITE, 0.3))
	end
	states(card, o, 1)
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
