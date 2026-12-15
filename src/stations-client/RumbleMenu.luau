--!strict
-- Rumble Turns' planning menu (STATION-258, 263 and 268, decisions 0163 and 0164; SHANNON 2026-12-07's HUD v2 boards:
-- "the your team menu the attack through cards bar and the attack sequence chain at the bottom", compact and
-- vertical). Three panels along the bottom, left of the score gauge, all the while a turn is planned:
--   YOUR TEAM: the team's stamina as one gauge (what the plan spends dark; whatever the cursor is on that costs
--     or gives stamina shows on it first: the cells it would spend flash, the ones it would bring back glow, with the
--     change in a chip), then a tall card an animal in team order (its portrait, name, health, its plan, an order
--     badge, its item's and card's chips; the selected one raised and ringed, a fallen one "DOWN"; a tap selects).
--   The side panel: ‹ the selected animal's name › and ATTACK, ITEMS, GUARD, CARDS (the open one gold).
--   The box: YOUR CHAIN on HOME (a row an animal: its move's presses, its card, whom it hits and for how much; the
--     turn's total damage in the header; at its foot the QTE chain, every press of the turn in play order with the
--     score it predicts, and GO), or the open submenu in its place under its title and BACK (DONE once every animal
--     is planned): the 2x2 attack block (SHANNON's play-by-play tiles), the item tiles, GUARD's tile, or the hand
--     (each card in its own place; the one pointed at lifts out, nothing else moves) with the right column. A
--     one-foe move or an item for an ally raises the box into a pick-a-target pop-up: a box a foe (or ally), the one
--     pointed at lifted and ringed while HudRumble lights its model; a click (a second tap on a phone) picks.
-- The keys hint sits over YOUR TEAM. Everything is in board px inside one scaled frame. Gold means chosen; the cursor
-- is a white and ink ring. It only builds, restyles and moves: HudRumble decides every option and what it does.
--
-- API:
--   RumbleMenu.new(layer, on): Menu    on.nav(k) a key; on.point(id) the cursor onto option `id` (no sound)
--   menu.root          the scaled frame (k design units a board px); HudRumble sets Visible = planning
--   menu.over          the full-size Frame of the won/lost panel (design units)
--   menu.draw(v?, opt) builds or restyles the view and registers each option through opt(reg), in this order: the
--                      team cards ("team:<slot>"), the side panel ("tab:<key>"), ‹ ("prev"), › ("next"), then the
--                      box: the content's options, v.side, and BACK ("home") in a submenu, GO ("go") on HOME. Guis
--                      persist by id, so a reg's gui is the same Instance across draws; a click runs on.point(id),
--                      then the latest draw's fn of that id. nil hides it all but the won panel (the UNLEASH screen).
--   menu.point(id?, gui?)  the cursor ring into `gui`; a card's id lifts it out of the hand, a foe's or ally's lifts
--                      its box; the stamina bar shows the change that option's `stam` would make
--   menu.panel(v?, opt)    the won/lost panel: title, line, chip, then its options (offer cards, next / again, leave)
--                      registered with their own ids ("offer:<cardId>", "panel:next", ...); nil hides it
--   menu.compact(phone, k, W, H, room)   the layout: the phone's or the desk's, k board px a design unit, the root
--                      W x H, and `room` design units from the left edge to the gauge's column; returns the band the
--                      menu takes along the bottom (design units, a raised pop-up's too)
--   menu.settle()      ends every running layout tween at its goal, so a key's RumbleMenu.near measures the final
--                      layout
--   RumbleMenu.near(list, from, k, marks)   the option a direction key lands on: along a row ("fan", "foes",
--                      "allies") by order, else the nearest rect that way (sideways distance weighed 3 times), entering a
--                      row on its remembered member
--   RumbleMenu.time(reach)   the presses RumbleRules.reach counts and about how many seconds they take (a fired
--                      card's film on top): the QTE chain's numbers
--
-- Option kinds: team; move, item, noitem, guard (tiles); foe, ally (the pop-up's boxes); card (the hand); small (the
-- right column); offer, next, again, leave (the won panel). `off` greys an option (its fn says why: a click still runs
-- it; a team card's "DOWN" is no option at all), `chosen` turns it gold with a tick that pops (a team card: raised and
-- ringed).

local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Style = require(script.Parent:WaitForChild("Style"))
local RumbleCards = require(script.Parent:WaitForChild("RumbleCards"))
local RumbleArt = require(script.Parent:WaitForChild("RumbleArt"))
local RumbleFx = require(script.Parent:WaitForChild("RumbleFx"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RumbleRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RumbleRules"))

local C = Style.C
local WHITE = Color3.new(1, 1, 1)
local CREAM = Color3.fromRGB(242, 234, 219) -- an unplanned plan box, an unplanned order badge
local TRACK = Color3.fromRGB(230, 220, 203) -- a health bar's track, an empty stamina cell
local SPENT = Color3.fromRGB(246, 211, 211) -- a stamina cell the plan spends
local PLANNED = Color3.fromRGB(201, 237, 191) -- a planned animal's plan box
local CHOOSING = Color3.fromRGB(255, 224, 163) -- the selected animal's plan box before its attack
local BAR_WORDS = Color3.fromRGB(216, 199, 168) -- words on the QTE chain's ink bar
local DULL = Color3.fromRGB(140, 122, 96) -- an empty chain's dashes, a greyed GO
local CENTRE_X, CENTRE_Y = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
local QUICK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local RISE = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local PULSE = TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local BLINK = TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local DRAIN = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out) -- health going, to be seen
-- How long a press of each kind takes in a turn, and a fired card's film on top (the QTE chain's "about n s")
local SECONDS = { tap = 1.2, dir = 1.2, stop = 1.4, combo = 1.9, mash = 2.3 } :: { [string]: number }
local FILM = 0.8
local SIDE = { "moves", "items", "guard", "cards" } -- the side panel, top to bottom (ATTACK opens "moves")
local DIRS = {
	left = Vector2.new(-1, 0),
	right = Vector2.new(1, 0),
	up = Vector2.new(0, -1),
	down = Vector2.new(0, 1),
} :: { [string]: Vector2 }

export type Option = {
	id: string, -- stable across draws (HudRumble's ids: "move:3", "card:12", "team:2"...)
	kind: string, -- "team" | "move" | "item" | "noitem" | "guard" | "foe" | "ally" | "card" | "small" | won panel's
	word: string?, -- the Guard tile's big word: its class's ("PARRY", "REST")
	text: string,
	fn: () -> (),
	sub: string?, -- item about, "No item"'s words, a pop-up box's line, a small option's second line
	tag: string?, -- an item's "×1 left"; a foe's "CARD"
	colour: Color3?, -- a move's suit colour
	boxes: number?, -- a move's weight
	extra: number?, -- a move card's extra presses on this move
	press: string?, -- "tap" | "stop" | "combo" | "mash"
	hits: string?, -- "one" | "all" | "heal"
	pill: string?, -- a move's "ONE FOE" / "→ SHADOW ARCHER"; an item's "→ LION" (in place of `tag`)
	stat: string?, -- "1350 dmg" / "312 each" / "+450 hp"
	cost: number?, -- a move's stamina
	note: string?, -- what else a move does: "You take +50%"
	icon: string?, -- a RumbleArt.ICON key (item tiles, small options)
	side: number?,
	slot: number?,
	hp: { number }?,
	rank: string?,
	art: string?,
	coat: string?,
	card: any?,
	title: string?,
	sell: number?,
	warn: string?,
	on: string?,
	line: string?, -- a card's right-column line
	off: string?,
	chosen: boolean?,
	gui: GuiObject?,
	stam: number?, -- the change to the team's stamina if chosen: the bar shows it while the option is pointed at
	threat: number?, -- a team card: what the foes' next hits take off it with nothing dodged
	plan: string?, -- a team card's plan box: its attack ("Maul", "Guard"); nil: none yet
	aim: string?, -- its second line ("→ Archer", "every foe")
	item: string?, -- a team card's item (an icon key)
	carded: boolean?, -- a team card carries a card
	dmg: number?, -- a foe box: what the hit takes off it (a heal's amount on an ally box)
	before: number?, -- a foe box: what the acts planned before this one take off it first (QA sweep, PLAY-13)
}
export type Tab = {
	key: string,
	text: string,
	icon: string,
	sub: string?,
	open: boolean,
	done: boolean,
	off: boolean?,
	stam: number?,
	fn: () -> (),
}
export type Go = { ready: boolean, left: number, why: string?, fn: () -> () }
-- A row of YOUR CHAIN: an animal's part of the turn (or RUMBLE!'s, n 0).
export type ChainRow = {
	n: number,
	name: string,
	colour: Color3, -- its suit's
	what: string?, -- "Maul", "Guard"; nil: no attack yet
	none: string?, -- a row with no presses: what stands where they would
	aim: string?, -- "→ Archer", "every foe", "→ Lion"
	amount: number?, -- its damage (or healing) if every press is Perfect
	heal: boolean?,
	presses: { string }, -- its move's press kinds
	extra: number?, -- of `presses`, the last ones a move card adds (gold-edged)
	card: string?, -- its power card: "fires" | "wasted" | "comes back"
	combo: boolean?, -- its card fires with another of the same stars: the combo's icon in place of the card's (RUM-11)
}
-- A press of the QTE chain, in play order: its suit's colour, gold-edged for a card's or a move card's extra, faded
-- for a card that will not fire.
export type Cell = { colour: Color3, gold: boolean, faded: boolean }
export type Chain = {
	rows: { ChainRow },
	cells: { Cell },
	presses: number,
	seconds: number,
	score: number?, -- the meter's predicted gain (nil: the rules refuse the plan)
	colour: Color3, -- the meter's next rank's
	damage: number,
	heal: number,
}
export type Stamina = { left: number, cap: number, spent: number }
export type MenuView = {
	name: string, -- the selected animal's (the side panel)
	head: string, -- the box's title in a submenu
	hint: string?, -- beside it (desk)
	content: string, -- "home" | "moves" | "items" | "guard" | "cards" | "sell" | "foe" | "ally"
	tabs: { Tab },
	team: { Option },
	stam: Stamina,
	title: string?, -- the pop-up's line under its title
	options: { Option },
	side: { Option }?,
	prev: (() -> ())?,
	next: (() -> ())?,
	home: () -> (), -- a submenu's BACK
	done: boolean, -- every standing animal planned: BACK reads DONE in gold
	go: Go,
	chain: Chain?,
}
-- `more`: lines under `line` (a campaign battle's: what a level banked, a region's settlement).
export type Panel = {
	title: string,
	line: string,
	more: { string }?,
	chip: string?,
	chipColour: Color3?,
	options: { Option },
}
export type Reg = {
	id: string,
	gui: GuiObject,
	fn: () -> (),
	side: number?,
	slot: number?,
	row: string?,
	wrap: boolean?,
	box: GuiObject?,
}
export type Opt = (r: Reg) -> ()
export type Menu = {
	root: Frame,
	over: Frame,
	draw: (v: MenuView?, opt: Opt) -> (),
	point: (id: string?, gui: GuiObject?) -> (),
	panel: (v: Panel?, opt: Opt) -> (),
	compact: (phone: boolean, k: number, W: number, H: number, room: number) -> number,
	settle: () -> (),
}

local RumbleMenu = {}

local function calm(): boolean
	return GuiService.ReducedMotionEnabled
end

local function textW(s: string, size: number): number
	return TextService:GetTextSize(s, size, Enum.Font.FredokaOne, Vector2.new(4000, 100)).X
end

local function frame(parent: Instance?, name: string, z: number?): Frame
	local f = Instance.new("Frame")
	f.Name, f.BackgroundTransparency, f.BorderSizePixel, f.ZIndex = name, 1, 0, z or 1
	f.Parent = parent
	return f
end

-- A row of icons and words as wide as they are (AutomaticSize X), centred on its height.
local function strip(parent: Instance, gap: number, h: number, z: number?): Frame
	local f = frame(parent, "Strip", z)
	f.AutomaticSize, f.Size = Enum.AutomaticSize.X, UDim2.fromOffset(0, h)
	Style.list(f, gap, true).VerticalAlignment = CENTRE_Y
	return f
end

-- One line of words as wide as they are: Fredoka, or Nunito ExtraBold.
local function label(parent: Instance, text: string, size: number, colour: Color3, nunito: boolean?): TextLabel
	local fixed = UDim2.fromOffset(0, size + 4)
	local l = if nunito
		then Style.small(parent, text, size, colour, fixed)
		else Style.text(parent, text, size, colour, fixed)
	l.AutomaticSize, l.TextWrapped, l.ZIndex = Enum.AutomaticSize.X, false, 2
	return l
end

-- One line in a fixed box, cut short with "…".
local function line(parent: Instance, size: number, colour: Color3, nunito: boolean?): TextLabel
	local l = if nunito
		then Style.small(parent, "", size, colour, UDim2.new())
		else Style.text(parent, "", size, colour, UDim2.new())
	l.TextWrapped, l.TextTruncate, l.ZIndex = false, Enum.TextTruncate.AtEnd, 2
	return l
end

local function round(gui: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = gui
end

-- A pill as wide as its words: a chip on a box ("KNOCKS IT OUT", "CARD"), a stamina change.
local function chip(parent: Instance, size: number, fill: Color3, ink: Color3): TextLabel
	local c = label(parent, "", size, ink, true)
	c.BackgroundColor3, c.BackgroundTransparency, c.ZIndex = fill, 0, 3
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = c
	Style.stroke(c, C.ink, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
	pad.Parent = c
	return c
end

-- An icon in a list whose key can change between draws (rebuilt only when it does).
local function iconSlot(parent: Instance, size: number, order: number, z: number): (key: string?) -> ImageLabel?
	local img: ImageLabel? = nil
	local was = ""
	return function(key: string?): ImageLabel?
		local want = key or ""
		if want ~= was then
			if img then
				(img :: ImageLabel):Destroy()
			end
			img = nil
			if want ~= "" then
				local made = if RumbleArt.ICON[want]
					then RumbleArt.icon(parent, want, size)
					else Style.icon(parent, want, size)
				made.LayoutOrder, made.ZIndex = order, z
				img = made
			end
			was = want
		end
		return img
	end
end

-- An icon greyed with its option (RumbleArt.off fades only the art): the picture, and its tile while that shows.
local function dim(i: ImageLabel, t: number)
	i.ImageTransparency = t
	local edge = i:FindFirstChildOfClass("UIStroke")
	if edge and edge.Enabled then
		i.BackgroundTransparency, edge.Transparency = t, t
	end
end

-- A press box with its kind's icon: an edge (ink, or gold for a card's) round a white fill.
local function pressBox(parent: Instance, size: number, kind: string, rim: Color3, order: number, faded: boolean?)
	local r = math.max(3, size // 4)
	local edge = Style.frame(parent, UDim2.fromOffset(size, size), rim)
	edge.LayoutOrder, edge.ZIndex, edge.BackgroundTransparency = order, 2, if faded then 0.5 else 0
	round(edge, r)
	local f = Style.frame(edge, UDim2.new(1, -4, 1, -4), WHITE)
	f.Position, f.ZIndex, f.BackgroundTransparency = UDim2.fromOffset(2, 2), 2, if faded then 0.5 else 0
	round(f, math.max(1, r - 2))
	local ic = RumbleArt.icon(f, kind, math.max(6, size - 8))
	ic.AnchorPoint, ic.Position, ic.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 3
	if faded then
		dim(ic, 0.5)
	end
end

function RumbleMenu.near(list: { Reg }, from: number, k: string, marks: { [string]: string }): number?
	local o = list[from]
	if o == nil then
		return if #list > 0 then 1 else nil
	end
	local function shown(r: Reg): boolean
		local g = r.box or r.gui
		return g.Visible and g.AbsoluteSize.X > 0
	end
	-- 1. left/right inside a row steps by list order; a wrapping row wraps; a row's end falls through to 2
	if o.row and (k == "left" or k == "right") then
		local m, at = {}, 0
		for i, r in list do
			if r.row == o.row then
				table.insert(m, i)
				if i == from then
					at = #m
				end
			end
		end
		local q = at + (if k == "left" then -1 else 1)
		if m[q] then
			return m[q]
		end
		if o.wrap then
			return m[if q < 1 then #m else 1]
		end
	end
	-- 2. the nearest option that way: a 45° cone first, anything that way if the cone is empty
	local dir: Vector2? = DIRS[k]
	if dir == nil then
		return nil
	end
	local c0 = o.gui.AbsolutePosition + o.gui.AbsoluteSize / 2
	local best, bs, any, as = nil, math.huge, nil, math.huge
	for i, r in list do
		if i ~= from and not (o.row ~= nil and r.row == o.row) and shown(r) then
			local g = r.box or r.gui
			local a, z = g.AbsolutePosition, g.AbsolutePosition + g.AbsoluteSize
			local d = Vector2.new(math.clamp(c0.X, a.X, z.X), math.clamp(c0.Y, a.Y, z.Y)) - c0 -- to its nearest point
			local along, across = d:Dot(dir), math.abs(d.X * dir.Y - d.Y * dir.X)
			if along > 4 then
				local s = along + 3 * across
				if across <= along then
					if s < bs then
						best, bs = i, s
					end
				elseif s < as then
					any, as = i, s
				end
			end
		end
	end
	local n = best or any
	-- 3. entering a row lands on its remembered member
	if n and list[n].row and marks[list[n].row :: string] then
		local row = list[n].row
		for i, r in list do
			if r.row == row and r.id == marks[row :: string] then
				return i
			end
		end
	end
	return n
end

function RumbleMenu.time(reach: any): (number, number)
	local secs, counted = 0, 0
	for _, u in reach.units do
		for _, kind in u.move do
			secs += SECONDS[kind] or SECONDS.tap
			counted += 1
		end
		if not u.wasted and #u.power > 0 then
			for _, kind in u.power do
				secs += SECONDS[kind] or SECONDS.tap
				counted += 1
			end
			secs += FILM
		end
	end
	secs += math.max(0, reach.presses - counted) * SECONDS.mash -- RUMBLE!'s mash, which is no animal's
	return reach.presses, secs
end

type Tile = { gui: GuiObject, kind: string, paint: (o: Option) -> () }
type Member = {
	b: TextButton,
	key: string,
	name: TextLabel,
	fill: Frame,
	loss: Frame,
	threat: TextLabel,
	hp: TextLabel,
	box: Frame,
	plan: TextLabel,
	aim: TextLabel,
	badge: TextLabel,
	tick: Frame,
	itemChip: Frame,
	itemIcon: (key: string?) -> ImageLabel?,
	cardChip: Frame,
	ring: Frame,
	down: TextLabel,
}
type Hand = { holder: Frame, scale: UIScale, face: Frame?, key: string, x: number }
type TabParts = { b: TextButton, icon: ImageLabel, word: TextLabel, sub: TextLabel, tick: Frame }
type SmallOpt = { b: TextButton, word: TextLabel, sub: TextLabel, icon: (key: string?) -> ImageLabel? }
type Move = { tween: Tween, goals: { [string]: any } }
-- The layout, in board px: `s` the scale of the desk's numbers (a phone's are smaller), the panels' row (its top,
-- height, edge and gaps), each panel's x and width, and the box's inside (pad, content top, its size).
type Lay = {
	s: number,
	top: number,
	ph: number,
	gap: number,
	teamX: number,
	teamW: number,
	sideX: number,
	sideW: number,
	boxX: number,
	boxW: number,
	pad: number,
	cy: number,
	cw: number,
	ch: number,
	lift: number,
	backW: number,
	backH: number,
}

function RumbleMenu.new(layer: Frame, on: { nav: (k: string) -> (), point: (id: string) -> () }): Menu
	local small = false
	local kScale, H, room = 1, 720, 1130
	local G: Lay = {
		s = 1,
		top = 468,
		ph = 236,
		gap = 12,
		teamX = 14,
		teamW = 440,
		sideX = 466,
		sideW = 172,
		boxX = 650,
		boxW = 480,
		pad = 12,
		cy = 46,
		cw = 456,
		ch = 178,
		lift = 34,
		backW = 76,
		backH = 32,
	}
	local stale = false -- the layout changed under the built guis: rebuild them at the next draw
	local view: MenuView? = nil
	local current: { [string]: () -> () } = {} -- the latest draw's fn of each id (persisted guis call through it)
	local deltas: { [string]: number? } = {} -- the latest draw's stamina change of each id
	local tiles: { [string]: Tile } = {}
	local tilesKey = ""
	local hand: { [string]: Hand } = {}
	local handOrder: { string } = {}
	local cardOpts: { [string]: Option } = {}
	local smalls: { [string]: SmallOpt } = {}
	local members: { [string]: Member } = {}
	local chosen: { [string]: boolean } = {} -- the name .. id: what the last draw of that animal showed
	local focus: string? = nil -- the hand's lifted card
	local handX0, handStep = 0, 1 -- the hand's first card's x and the step between cards (board px)
	local picked: string? = nil -- the pop-up's lifted box
	local moving: { [Instance]: Move } = {}
	local blinks: { Tween } = {}

	local function P(v: number): number
		return math.round(v * G.s)
	end
	local function FS(v: number): number
		return math.max(Style.MIN_TEXT, math.round(v * G.s))
	end

	-- A layout tween that settle() can end at its goal; with reduced motion it lands at once.
	local function move(inst: Instance, info: TweenInfo, goals: { [string]: any })
		local was = moving[inst]
		if was then
			was.tween:Cancel()
			for key, value in was.goals do
				if goals[key] == nil then
					(inst :: any)[key] = value
				end
			end
			moving[inst] = nil
		end
		if calm() then
			for key, value in goals do
				(inst :: any)[key] = value
			end
			return
		end
		local t = TweenService:Create(inst, info, goals)
		local m = { tween = t, goals = goals }
		moving[inst] = m
		t.Completed:Connect(function()
			if moving[inst] == m then
				moving[inst] = nil
			end
		end)
		t:Play()
	end
	local function settle()
		for inst, m in moving do
			m.tween:Cancel()
			for key, value in m.goals do
				(inst :: any)[key] = value
			end
		end
		table.clear(moving)
	end

	local function click(id: string): () -> ()
		return function()
			on.point(id)
			local f = current[id]
			if f then
				f()
			end
		end
	end

	-- the scaled frame: board px inside, k design units a px
	local root = frame(layer, "RumbleMenu")
	root.Size = UDim2.fromScale(1, 1)
	local rootScale = Instance.new("UIScale")
	rootScale.Parent = root

	-- the cursor: white 3 just outside the gui, ink 2 outside that (a UIStroke draws outside its frame)
	local ring = frame(nil, "Cursor", 10)
	ring.Position, ring.Size = UDim2.fromOffset(-3, -3), UDim2.new(1, 6, 1, 6)
	ring:GetPropertyChangedSignal("Position"):Connect(function()
		-- a pressed Style.button sinks its children 4 and lifts them on release, which never comes if the click
		-- destroyed it or the ring moved on: the ring keeps to the edge
		ring.Position = UDim2.fromOffset(-3, -3)
	end)
	local ringCorner = Style.round(ring, 15)
	Style.stroke(ring, C.ink, 2)
	local white = frame(ring, "White", 10)
	white.Position, white.Size = UDim2.fromOffset(3, 3), UDim2.new(1, -6, 1, -6)
	local whiteCorner = Style.round(white, 12)
	local whiteStroke = Style.stroke(white, WHITE, 3)
	local ringPulse = TweenService:Create(whiteStroke, PULSE, { Transparency = 0.35 })
	local function unring(gui: Instance)
		if ring.Parent and (ring.Parent == gui or ring:IsDescendantOf(gui)) then
			ring.Parent = nil
		end
	end

	-- the keys hint, over YOUR TEAM (a desk's)
	local hint = Style.small(root, "", 12, C.sand, UDim2.fromOffset(200, 24))
	hint.Name, hint.BackgroundColor3, hint.BackgroundTransparency, hint.ZIndex = "Keys", C.ink, 0.22, 1
	hint.TextXAlignment, hint.TextWrapped, hint.Visible = Enum.TextXAlignment.Center, false, false
	Style.round(hint, 12)

	-- YOUR TEAM: its header and stamina bar, then a card an animal
	local team = RumbleArt.panel(root, UDim2.new())
	team.Name, team.Visible = "Team", false
	local teamHead = label(team, "YOUR TEAM", 18, C.ink)
	local stam = strip(team, 5, 24, 2)
	stam.AnchorPoint = Vector2.new(1, 0)
	stam.BackgroundColor3 = CREAM -- (a phone's stands on the scene, not on the team's panel)
	Style.round(stam, 11)
	local stamPad = Instance.new("UIPadding")
	stamPad.Parent = stam
	local bolt = RumbleArt.icon(stam, "stamina", 22)
	bolt.LayoutOrder, bolt.ZIndex = 1, 2
	local gauge = Style.frame(stam, UDim2.new(), TRACK)
	-- (named as the cells before it were: the intro's lesson finds the stamina bar by "Cells")
	gauge.Name, gauge.LayoutOrder, gauge.ZIndex, gauge.ClipsDescendants = "Cells", 2, 2, true
	Style.round(gauge, 6)
	Style.stroke(gauge, C.ink, 2)
	local function segment(name: string, colour: Color3, z: number): Frame
		local f = Style.frame(gauge, UDim2.fromScale(0, 1), colour)
		f.Name, f.ZIndex = name, z
		return f
	end
	local spentSeg = segment("Spent", SPENT, 3)
	local fullSeg = segment("Full", C.gold, 4)
	local previewSeg = segment("Preview", C.bad, 5)
	local stamNum = line(gauge, 15, C.ink)
	stamNum.Size, stamNum.TextXAlignment, stamNum.ZIndex = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center, 6
	Style.stroke(stamNum, WHITE, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	local stamChip = chip(stam, 12, C.bad, WHITE)
	stamChip.LayoutOrder = 4
	local teamCards = frame(team, "Cards", 1)

	-- the side panel: ‹ name › and ATTACK, ITEMS, GUARD, CARDS
	local sidePanel = RumbleArt.panel(root, UDim2.new())
	sidePanel.Name, sidePanel.Visible = "Side", false
	local prevBtn = RumbleArt.chevron(sidePanel, "left", UDim2.new(), click("prev"))
	local nextBtn = RumbleArt.chevron(sidePanel, "right", UDim2.new(), click("next"))
	prevBtn.ZIndex, nextBtn.ZIndex = 3, 3
	local whoName = line(sidePanel, 16, C.ink)
	whoName.TextXAlignment = Enum.TextXAlignment.Center
	-- a long name between the chevrons shrinks to fit (a phone's ELEPHANT) rather than cut off
	local function fitName()
		local full, fit = textW(whoName.Text, FS(16)), whoName.Size.X.Offset
		whoName.TextSize = if full > fit and fit > 0 then math.max(9, math.floor(FS(16) * fit / full)) else FS(16)
	end
	local tabs: { [string]: TabParts } = {}
	local sideKeys: { string } = table.clone(SIDE) -- the side bar's buttons in the view (lay sizes them)
	for _, key in SIDE do
		local b = RumbleArt.button(sidePanel, "", click("tab:" .. key), "tab", UDim2.new())
		b.Name, b.ZIndex = `Side_{key}`, 2
		local icon: ImageLabel = if key == "guard" then Style.icon(b, "shield", 26) else RumbleArt.icon(b, key, 26)
		icon.AnchorPoint, icon.ZIndex = Vector2.new(0, 0.5), 2
		local word = line(b, 15, C.ink)
		local sub = line(b, 12, C.muted, true)
		local tick = RumbleArt.tick(b, 20)
		tick.Name, tick.AnchorPoint, tick.ZIndex, tick.Visible = "Tick", Vector2.new(0.5, 0.5), 3, false
		tabs[key] = { b = b, icon = icon, word = word, sub = sub, tick = tick }
	end

	-- the box: YOUR CHAIN, or a submenu in its place (anchored at its bottom, so a pop-up grows upward)
	local holder = frame(root, "Box", 2)
	holder.AnchorPoint, holder.Visible = Vector2.new(0, 1), false
	RumbleArt.piece(holder, "panel")
	local popEdge = frame(holder, "PopEdge", 0) -- the pop-up's gold rim
	popEdge.Position, popEdge.Size, popEdge.Visible = UDim2.fromOffset(-5, -5), UDim2.new(1, 10, 1, 10), false
	Style.round(popEdge, 24)
	Style.stroke(popEdge, C.gold, 4)
	local boxTitle = line(holder, 19, C.ink)
	local boxHint = line(holder, 12, C.muted, true)
	boxHint.TextXAlignment = Enum.TextXAlignment.Right
	local sums = strip(holder, 4, 22, 2) -- HOME: the turn's damage and healing
	sums.AnchorPoint = Vector2.new(1, 0)
	local sumIcon = RumbleArt.icon(sums, "damage", 18)
	sumIcon.LayoutOrder, sumIcon.ZIndex = 1, 2
	local sumDmg = label(sums, "", 14, C.ink)
	sumDmg.LayoutOrder = 2
	local healIcon = RumbleArt.icon(sums, "heal", 18)
	healIcon.LayoutOrder, healIcon.ZIndex = 3, 2
	local sumHeal = label(sums, "", 14, C.ink)
	sumHeal.LayoutOrder = 4
	local homeBtn = RumbleArt.button(holder, "BACK", click("home"), "tab", UDim2.new())
	homeBtn.Name, homeBtn.ZIndex = "Back", 3
	local popLine = line(holder, 12, C.muted, true)
	local content = frame(holder, "Content", 4)
	local tilesFrame = frame(content, "Tiles", 1)
	tilesFrame.Size = UDim2.fromScale(1, 1)
	local pickFrame = frame(content, "Pick", 1)
	pickFrame.Size, pickFrame.Visible = UDim2.fromScale(1, 1), false
	local cardsFrame = frame(content, "Cards", 1)
	cardsFrame.Size, cardsFrame.Visible = UDim2.fromScale(1, 1), false
	local handFrame = frame(cardsFrame, "Hand", 1)
	-- A mouse over the hand points at the card whose own strip it is in (where it shows past the next card's
	-- edge), never at one under another: overlapping cards fire MouseEnter only on the way in. (Each card's Hit
	-- calls it too, in case a button over the frame keeps the frame's own MouseMoved.)
	local function hoverHand(x: number)
		if Style.touch() or #handOrder == 0 then
			return
		end
		local scale = handFrame.AbsoluteSize.X / math.max(1, handFrame.Size.X.Offset)
		local at = (x - handFrame.AbsolutePosition.X) / math.max(0.01, scale)
		local id = handOrder[math.clamp(math.floor((at - handX0) / handStep) + 1, 1, #handOrder)]
		if id ~= focus then
			on.point(id)
		end
	end
	handFrame.MouseMoved:Connect(hoverHand)
	local right = frame(cardsFrame, "Right", 1)
	local info = frame(right, "Info", 1)
	Style.list(info, 2)
	local infoName = line(info, 15, C.ink)
	infoName.LayoutOrder = 1
	local infoStats = strip(info, 3, 16, 2)
	infoStats.LayoutOrder = 2
	local infoLine = Style.small(info, "", 12, C.ink)
	infoLine.LayoutOrder, infoLine.ZIndex, infoLine.TextYAlignment = 3, 2, Enum.TextYAlignment.Top

	-- YOUR CHAIN (HOME): a row an animal, then the QTE chain's bar and GO
	local chainFrame = frame(content, "Chain", 1)
	chainFrame.Size, chainFrame.Visible = UDim2.fromScale(1, 1), false
	local rowsFrame = frame(chainFrame, "Rows", 1)
	Style.list(rowsFrame, 5)
	local bar = Style.frame(chainFrame, UDim2.new(), C.ink)
	bar.Name, bar.ZIndex = "QteChain", 2
	local barCorner = Style.round(bar, 13)
	local barShine = Instance.new("UIGradient")
	barShine.Rotation, barShine.Parent = 90, bar
	barShine.Color = ColorSequence.new(Color3.fromRGB(92, 64, 44), WHITE)
	local barTop = strip(bar, 6, 16, 3)
	local barWord = label(barTop, "PRESSES", 12, C.gold, true) -- ("QTE CHAIN" until the QA sweep, PLAY-6)
	barWord.LayoutOrder = 1
	local barTime = label(barTop, "", 12, BAR_WORDS, true)
	barTime.LayoutOrder = 2
	local barCells = frame(bar, "Cells", 3)
	barCells.ClipsDescendants = true
	local barCellList = Style.list(barCells, 2, true)
	barCellList.VerticalAlignment = CENTRE_Y
	local barCellPad = Instance.new("UIPadding")
	barCellPad.Parent = barCells
	local scoreWord = line(bar, 12, BAR_WORDS, true)
	scoreWord.Text, scoreWord.TextXAlignment = "SCORE", Enum.TextXAlignment.Right
	local scoreRow = strip(bar, 3, 26, 3)
	scoreRow.AnchorPoint = Vector2.new(1, 0)
	local scoreIcon = RumbleArt.icon(scoreRow, "best", 18)
	scoreIcon.LayoutOrder, scoreIcon.ZIndex = 1, 3
	local scoreN = label(scoreRow, "+0", 22, C.gold)
	scoreN.LayoutOrder, scoreN.ZIndex = 2, 3
	Style.stroke(scoreN, C.ink, 2.5).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	local goHolder = frame(chainFrame, "GoHolder", 3)
	local goGlow = Instance.new("ImageLabel")
	goGlow.Name, goGlow.BackgroundTransparency, goGlow.Image = "Glow", 1, RumbleFx.TEX.glow
	goGlow.ImageColor3, goGlow.ImageTransparency, goGlow.ZIndex = C.gold, 0.3, 0
	goGlow.AnchorPoint, goGlow.Position, goGlow.Size =
		Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1.7, 2.4)
	goGlow.Parent = goHolder
	TweenService:Create(goGlow, PULSE, { ImageTransparency = 0.65 }):Play()
	local goBtn = RumbleArt.button(goHolder, "", click("go"), "tabon", UDim2.fromScale(1, 1))
	goBtn.Name, goBtn.ZIndex = "Go", 1
	local goWord = line(goBtn, 26, WHITE)
	goWord.TextXAlignment, goWord.ZIndex = Enum.TextXAlignment.Center, 3
	local goEdge = Style.stroke(goWord, C.ink, 3)
	goEdge.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	local goSub = RumbleCards.text(goBtn, "", 12, DULL)
	goSub.ZIndex = 3
	local wasReady = false

	-- the won/lost panel (design units, over everything)
	local over = frame(layer, "RumbleOver", 10)
	over.Size, over.Visible = UDim2.fromScale(1, 1), false
	local box = RumbleArt.panel(over, UDim2.fromOffset(640, 380))
	box.AnchorPoint, box.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local head = frame(box, "Head", 2)
	Style.list(head, 12, true).HorizontalAlignment = CENTRE_X;
	(head:FindFirstChildOfClass("UIListLayout") :: UIListLayout).VerticalAlignment = CENTRE_Y
	local title = Style.text(head, "", 34, C.ink, UDim2.fromOffset(0, 44))
	title.AutomaticSize, title.TextWrapped, title.LayoutOrder, title.ZIndex = Enum.AutomaticSize.X, false, 1, 2
	local grade = Style.chip(head, "", C.gold)
	grade.LayoutOrder, grade.ZIndex = 2, 2
	local panelLine = Style.text(box, "", 18, C.muted, UDim2.new())
	panelLine.TextXAlignment, panelLine.ZIndex = Enum.TextXAlignment.Center, 2
	local panelMore = Style.text(box, "", 16, C.ink, UDim2.new())
	panelMore.TextXAlignment, panelMore.ZIndex = Enum.TextXAlignment.Center, 2
	local moreLines = 0
	local offers = frame(box, "Offers", 2)
	local offerList = Style.list(offers, 12, true)
	offerList.HorizontalAlignment, offerList.VerticalAlignment = CENTRE_X, Enum.VerticalAlignment.Bottom
	local buttons = frame(box, "Buttons", 2)
	local buttonList = Style.list(buttons, 14, true)
	buttonList.HorizontalAlignment, buttonList.VerticalAlignment = CENTRE_X, CENTRE_Y
	local panelBuilt: { Instance } = {}
	local panelFits: { () -> () } = {}
	local panelHasCards = false
	local panelBoons = false -- a heal and a full pool are offered beside NEXT LEVEL: four buttons in the row

	-- The stamina bar with `delta` shown on it (the option under the cursor's change; 0 none).
	local function paintStam(delta: number)
		for _, t in blinks do
			t:Cancel()
		end
		table.clear(blinks)
		local v = view
		if v == nil then
			return
		end
		local st = v.stam
		local cap, left, spent = st.cap, st.left, st.spent
		delta = math.clamp(delta, -left, math.max(0, cap - left))
		local function share(n: number): number
			return math.clamp(n / math.max(1, cap), 0, 1)
		end
		-- one gauge, as wide for a pool of 80 as for 8: gold what is left, dashed-dark what the plan spends, and what
		-- the cursor is on would spend (red) or bring back (green) flashing
		local full = share(left + math.min(0, delta))
		gauge.Size = UDim2.fromOffset(P(if small then 120 else 150), P(22))
		fullSeg.BackgroundColor3 = C.gold
		move(fullSeg, QUICK, { Size = UDim2.fromScale(full, 1) })
		spentSeg.Position = UDim2.fromScale(share(left + math.max(0, delta)), 0)
		spentSeg.Size = UDim2.fromScale(share(spent), 1)
		previewSeg.Visible, previewSeg.BackgroundTransparency = delta ~= 0, 0
		previewSeg.Position = UDim2.fromScale(full, 0)
		previewSeg.Size = UDim2.fromScale(share(math.abs(delta)), 1)
		previewSeg.BackgroundColor3 = if delta < 0 then C.bad else C.good
		if delta ~= 0 and not calm() then
			local t = TweenService:Create(previewSeg, BLINK, { BackgroundTransparency = 0.6 })
			t:Play()
			table.insert(blinks, t)
		end
		stamNum.Text = `{math.max(0, left + delta)} / {cap}`
		stamChip.Visible = delta ~= 0
		stamChip.Text = if delta < 0 then `−{-delta}` else `+{delta}`
		stamChip.BackgroundColor3 = if delta < 0 then C.bad else C.good
		-- the title gives way to the bar when both do not fit (a phone)
		local barW = P(22)
			+ gauge.Size.X.Offset
			+ 2 * 5
			+ (if stamChip.Visible then textW(stamChip.Text, stamChip.TextSize) + 20 else 0)
		teamHead.Visible = G.pad + textW(teamHead.Text, teamHead.TextSize) + 8 + barW <= G.teamW - G.pad
	end

	-- what is laid from the content's height `h`: the hand on the left, the right column (the lifted card, the
	-- small options)
	local function layContent(h: number)
		content.Size = UDim2.fromOffset(G.cw, h)
		local rw = if small then 116 else 134
		local oh = if small then 46 else 36
		handFrame.Size = UDim2.fromOffset(G.cw - rw - P(10), h)
		right.Position, right.Size = UDim2.fromOffset(G.cw - rw, 0), UDim2.fromOffset(rw, h)
		info.Size = UDim2.fromOffset(rw, h - 2 * oh - 12)
		infoLine.Size = UDim2.new(1, 0, 0, math.max(0, h - 2 * oh - 12 - FS(15) - 26))
	end

	-- How far the box grows upward for what it shows: the pick-a-target pop-up, and a phone's menus (its HOME box
	-- is only the chain's bar and GO).
	local function raise(what: string): number
		if what == "foe" or what == "ally" then
			return G.lift
		elseif not small or what == "home" then
			return 0
		end
		return if what == "cards" or what == "sell" then 104 else 44
	end

	-- Everything that follows the layout (not the view): the panels' places and sizes and their fixed parts.
	local function lay()
		local Fh = H / kScale
		G.s = if small then 0.85 else 1
		local e = if small then 6 else 14
		G.gap = if small then 6 else 12
		G.ph = if small then 120 else 236 -- (a phone's box is short, and grows only for what needs it: raise)
		G.top = Fh - (if small then 6 else 16) - G.ph
		G.pad = P(12)
		G.lift = if small then 60 else 34
		G.backW, G.backH = 76, if small then 44 else 32
		G.cy = if small then 48 else 46
		G.teamX, G.teamW, G.sideW = e, if small then 116 else P(440), if small then 199 else 172
		local gR = room / kScale - G.gap
		local function place()
			-- (a phone's team is a column up the left side, over the side panel; a desk's sits left of it)
			G.sideX = if small then G.teamX else G.teamX + G.teamW + G.gap
			G.boxX = G.sideX + G.sideW + G.gap
			G.boxW = math.min(gR - G.boxX, P(600))
		end
		place()
		local least = P(440)
		if G.boxW < least and not small then -- YOUR TEAM gives way first
			G.teamW = math.max(P(330), G.teamW - (least - G.boxW))
			place()
		end
		G.cw, G.ch = G.boxW - 2 * G.pad, G.ph - G.cy - G.pad

		local pad = G.pad
		team.Position, team.Size = UDim2.fromOffset(G.teamX, G.top), UDim2.fromOffset(G.teamW, G.ph)
		teamHead.TextSize, teamHead.Size = FS(18), UDim2.fromOffset(0, FS(18) + 4)
		teamHead.Position = UDim2.fromOffset(pad, P(10))
		stam.Position, stam.Size = UDim2.new(1, -pad, 0, P(8)), UDim2.fromOffset(0, P(26))
		bolt.Size = UDim2.fromOffset(P(22), P(22))
		stamNum.TextSize = FS(15)
		stamChip.TextSize, stamChip.Size = FS(12), UDim2.fromOffset(0, FS(12) + 4)
		teamCards.Position = UDim2.fromOffset(pad, P(44))
		teamCards.Size = UDim2.fromOffset(G.teamW - 2 * pad, G.ph - P(44) - P(10))
		RumbleArt.surface(team, not small)
		teamHead.Visible = not small
		stam.AnchorPoint = Vector2.new(if small then 0 else 1, 0)
		stam.BackgroundTransparency = if small then 0 else 1
		stamPad.PaddingLeft, stamPad.PaddingRight =
			UDim.new(0, if small then 6 else 0), UDim.new(0, if small then 6 else 0)
		if small then
			team.Position, team.Size = UDim2.fromOffset(G.teamX, 4), UDim2.fromOffset(G.teamW, G.top - 8)
			teamCards.Position, teamCards.Size = UDim2.new(), UDim2.fromOffset(G.teamW, G.top - 8 - 28)
		end

		sidePanel.Position, sidePanel.Size = UDim2.fromOffset(G.sideX, G.top), UDim2.fromOffset(G.sideW, G.ph)
		local cb = if small then 24 else 30
		local sp = if small then 5 else 10
		prevBtn.Size, prevBtn.Position = UDim2.fromOffset(cb, cb), UDim2.fromOffset(sp, P(8))
		nextBtn.Size, nextBtn.Position = UDim2.fromOffset(cb, cb), UDim2.fromOffset(G.sideW - sp - cb, P(8))
		whoName.Position, whoName.Size =
			UDim2.fromOffset(sp + cb + 2, P(8)), UDim2.fromOffset(G.sideW - 2 * (sp + cb + 2), cb)
		fitName()
		-- (a phone has no room for ‹ name ›: a tap on a team chip picks the animal, and a pad's bumpers still do)
		prevBtn.Visible, nextBtn.Visible, whoName.Visible = not small, not small, not small
		local top = if small then 5 else P(8) + cb + 8
		local n = math.max(1, #sideKeys) -- the side bar's buttons share its height (a locked battle has no ITEMS)
		local cols, sg = if small then 2 else 1, if small then 5 else 7
		local rows = math.ceil(n / cols)
		local bw = (G.sideW - 2 * sp - (cols - 1) * sg) // cols
		local bh = math.floor((G.ph - top - (if small then 5 else 12) - (rows - 1) * sg) / rows)
		for _, key in SIDE do
			local t = tabs[key]
			local i = table.find(sideKeys, key)
			local at = (i or 1) - 1
			local wide = cols == 2 and at == n - 1 and n % 2 == 1 -- (an odd last one takes its row)
			t.b.Visible = i ~= nil
			t.b.Size = UDim2.fromOffset(if wide then G.sideW - 2 * sp else bw, bh)
			t.b.Position = UDim2.fromOffset(sp + (at % cols) * (bw + sg), top + (at // cols) * (bh + sg))
			local is = if small then 22 else 26
			t.icon.Size, t.icon.Position = UDim2.fromOffset(is, is), UDim2.new(0, if small then 5 else 7, 0.5, -2)
			local x = (if small then 5 else 7) + is + (if small then 4 else 6)
			t.word.TextSize = FS(15)
			t.word.Position, t.word.Size = UDim2.fromOffset(x, 0), UDim2.new(1, -x - 4, 0, FS(15) + 4)
			t.sub.TextSize = FS(11)
			t.sub.Position, t.sub.Size = UDim2.fromOffset(x, 0), UDim2.new(1, -x - 4, 0, FS(11) + 2)
			local ts = if small then 16 else 20
			t.tick.Size, t.tick.Position = UDim2.fromOffset(ts, ts), UDim2.new(1, -4, 0, 3)
		end

		holder.Position = UDim2.fromOffset(G.boxX, G.top + G.ph)
		holder.Size = UDim2.fromOffset(G.boxW, G.ph)
		boxTitle.TextSize = FS(19)
		boxTitle.Position = UDim2.fromOffset(pad, P(9))
		boxHint.TextSize = FS(12)
		sums.Position = UDim2.new(1, -pad, 0, P(8))
		sumIcon.Size, healIcon.Size = UDim2.fromOffset(P(18), P(18)), UDim2.fromOffset(P(18), P(18))
		sumDmg.TextSize, sumHeal.TextSize = FS(14), FS(14)
		sumDmg.Size, sumHeal.Size = UDim2.fromOffset(0, FS(14) + 4), UDim2.fromOffset(0, FS(14) + 4)
		homeBtn.Size = UDim2.fromOffset(G.backW, G.backH)
		homeBtn.Position = UDim2.fromOffset(G.boxW - pad - G.backW, P(6))
		homeBtn.TextSize = if small then 14 else 16
		popLine.TextSize = FS(12)
		content.Position = UDim2.fromOffset(pad, G.cy)

		infoName.TextSize, infoName.Size = FS(15), UDim2.new(1, 0, 0, FS(15) + 4)
		infoLine.TextSize = FS(12)
		layContent(G.ch)

		-- YOUR CHAIN: the rows above the bar; GO on the bar's right
		local barH = if small then 56 else 46
		local goW = if small then 130 else 122
		rowsFrame.Visible = not small -- (a phone's team chips say each plan already)
		rowsFrame.Size = UDim2.fromOffset(G.cw, G.ch - barH - P(8))
		bar.Position, bar.Size = UDim2.fromOffset(0, G.ch - barH), UDim2.fromOffset(G.cw - goW - P(10), barH)
		barCorner.CornerRadius = UDim.new(0, P(13))
		goHolder.Position, goHolder.Size = UDim2.fromOffset(G.cw - goW, G.ch - barH), UDim2.fromOffset(goW, barH)
		goWord.TextSize = FS(26)
		goSub.TextSize = 12

		team.Visible, sidePanel.Visible, holder.Visible = false, false, false
	end

	-- The keys hint (desk, not on touch) over YOUR TEAM.
	local function placeHint(words: string?)
		local show = view ~= nil and not small and not Style.touch()
		hint.Visible = show
		if not show then
			return
		end
		local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		hint.Text = words
			or (
				if pad
					then "D-pad move · A picks · B back · LB / RB: the next animal"
					else "Arrows move · Enter picks · Backspace back · Q / E: the next animal"
			)
		hint.Size = UDim2.fromOffset(G.teamW, 24)
		hint.Position = UDim2.fromOffset(G.teamX, G.top - 8 - 24)
	end

	-- A tick pops when its option turns chosen (false or nil to true), keyed by the animal so returning re-pops none.
	local function tickFor(t: GuiObject, key: string, now: boolean)
		local was = chosen[key]
		chosen[key] = now
		t.Visible = now
		if now and not was and not calm() then
			RumbleFx.slam(t, 1.6, 0.2)
		end
	end

	local function forgetTiles()
		unring(tilesFrame)
		unring(pickFrame)
		for _, t in tiles do
			t.gui:Destroy()
		end
		table.clear(tiles)
		tilesKey = ""
	end
	local function forgetHand()
		for id, c in hand do
			unring(c.holder)
			moving[c.holder], moving[c.scale] = nil, nil
			c.holder:Destroy()
			hand[id] = nil
		end
		handOrder = {}
	end
	local function forgetSmalls()
		for id, s in smalls do
			unring(s.b)
			s.b:Destroy()
			smalls[id] = nil
		end
	end
	local function forgetMembers()
		for id, m in members do
			unring(m.b)
			moving[m.b] = nil
			m.b:Destroy()
			members[id] = nil
		end
	end

	-- The tick of a tile: AnchorPoint 0.5, so it pops about its centre.
	local function tileTick(b: GuiObject, size: number): Frame
		local t = RumbleArt.tick(b, size)
		t.Name, t.AnchorPoint, t.Position, t.ZIndex, t.Visible =
			"Tick", Vector2.new(0.5, 0.5), UDim2.new(1, -4, 0, 4), 4, false
		return t
	end

	local tileCols = 2 -- a phone's: how many tiles stand in its one row (drawTiles)
	local function tileSize(): (number, number)
		local gap = P(10)
		if small then
			return (G.cw - (tileCols - 1) * gap) // tileCols, content.Size.Y.Offset
		end
		return (G.cw - gap) // 2, (G.ch - gap) // 2
	end

	-- A move (the play-by-play's tile): its name and what it hits on the first line, a box a press with its kind's
	-- icon (a move card's extras gold-edged), then what it does.
	local function moveTile(o: Option): Tile
		local w, h = tileSize()
		local b = RumbleArt.button(tilesFrame, "", click(o.id), "slot", UDim2.fromOffset(w, h))
		b.Name = o.id
		local x = P(12)
		-- (every place on the button is set here, once: a press moves its children and a click's redraw must not)
		local name = line(b, FS(17), C.ink)
		name.Position = UDim2.fromOffset(x, P(7))
		local aim = Style.frame(b, UDim2.fromOffset(0, P(22)), CREAM)
		aim.AutomaticSize, aim.AnchorPoint, aim.ZIndex = Enum.AutomaticSize.X, Vector2.new(1, 0), 2
		aim.Position = UDim2.new(1, -P(10), 0, P(7))
		if small then -- (the bottom corner, so the name has the whole line: "Savage Rush" was cut off)
			aim.AnchorPoint, aim.Position = Vector2.new(1, 1), UDim2.new(1, -P(6), 1, -P(8))
		end
		local aimCorner = Instance.new("UICorner")
		aimCorner.CornerRadius, aimCorner.Parent = UDim.new(0.5, 0), aim
		Style.stroke(aim, C.ink, 2)
		local aimPad = Instance.new("UIPadding")
		aimPad.PaddingLeft, aimPad.PaddingRight, aimPad.Parent = UDim.new(0, 3), UDim.new(0, 7), aim
		Style.list(aim, 3, true).VerticalAlignment = CENTRE_Y
		local aimIcon = iconSlot(aim, P(16), 1, 3)
		local aimText = label(aim, "", FS(11), C.ink, true)
		aimText.LayoutOrder, aimText.ZIndex = 2, 3
		local press = strip(b, P(3), P(20), 2)
		press.Position = UDim2.fromOffset(x, P(33))
		local times = label(b, "", 12, C.muted, true)
		times.AnchorPoint, times.Position = Vector2.new(1, 0), UDim2.new(1, -P(10), 0, P(33))
		local stat = strip(b, P(4), P(18), 2)
		stat.Position = UDim2.fromOffset(x, h - P(10) - P(18))
		-- the stamina it takes, before what it does
		local costIcon = iconSlot(stat, P(16), -2, 2)
		local costText = label(stat, "", FS(14), C.ink, true)
		costText.LayoutOrder = -1
		local note = label(b, "", FS(11), C.muted, true) -- (a phone's: its own line over the foot)
		note.Position = UDim2.fromOffset(x, P(55))
		local statIcon = iconSlot(stat, P(16), 1, 2)
		local statText = label(stat, "", FS(13), C.ink, true)
		statText.LayoutOrder = 2
		local tick = tileTick(b, P(26))
		local key = ""
		local function paint(p: Option)
			local gold = p.chosen == true
			RumbleArt.set(b, if gold then "tabon" else "slot")
			aimIcon(p.hits or "one")
			aimText.Text = p.pill or ""
			-- a narrow tile (a phone) keeps the name whole: the pill goes to its icon alone
			-- (a phone's badge is by itself at the foot: its words stay out, the icon says it)
			local roomForPill = if small then 0 else w - x - P(10) - textW(p.text, FS(17)) - 6
			if textW(aimText.Text, FS(11)) + P(16) + 14 > roomForPill then
				aimText.Text = ""
			end
			aimText.Visible = aimText.Text ~= ""
			aim.BackgroundColor3 = if gold then WHITE else CREAM
			local n, extra = p.boxes or 1, p.extra or 0
			local k = `{n}+{extra}+{p.press}`
			if k ~= key then
				key = k
				Style.clear(press)
				for i = 1, n + extra do
					pressBox(press, P(20), p.press or "tap", if i > n then C.gold else C.ink, i)
				end
			end
			-- beside the boxes on a desk: what else the move does, else its press
			local beside = if not small then p.note else nil
			times.Text = beside or `{string.upper(p.press or "tap")} ×{n + extra}`
			times.Visible = not small and x + (n + extra) * (P(20) + P(3)) + textW(times.Text, 12) + 16 < w
			note.Text, note.Visible = p.note or "", small or (beside ~= nil and not times.Visible)
			costIcon(if (p.cost or 0) > 0 then "stamina" else nil)
			costText.Text = if (p.cost or 0) > 0 then `{p.cost}  ` else "FREE  "
			RumbleArt.off(b, p.off ~= nil, 0.55)
			name.TextTransparency = if p.off then 0.45 else 0
			costText.TextColor3 = if p.off then C.bad else C.ink
			statIcon(if p.hits == "heal" then "heal" else "damage")
			statText.Text = p.stat or ""
			-- the name stops short of the aim pill (its measured words)
			local pillW = if small
				then -P(6)
				else (if aimText.Visible then textW(aimText.Text, FS(11)) else 0) + P(16) + 14
			name.Text = p.text
			name.Size = UDim2.fromOffset(math.max(20, w - x - P(10) - pillW - 6), FS(17) + 4)
			tickFor(tick, (view and view.name or "") .. p.id, gold)
		end
		return { gui = b, kind = "move", paint = paint }
	end

	-- An item: its icon, name, uses (or "→ LION" once chosen with an ally) and what it does; greyed with why.
	local function itemTile(o: Option): Tile
		local w, h = tileSize()
		local b = RumbleArt.button(tilesFrame, "", click(o.id), "slot", UDim2.fromOffset(w, h))
		b.Name = o.id
		local is = P(44)
		local iconAt = frame(b, "IconAt", 2)
		iconAt.Position, iconAt.Size = UDim2.fromOffset(P(10), (h - is) // 2), UDim2.fromOffset(is, is)
		local icon = iconSlot(iconAt, is, 0, 2)
		local x = P(10) + is + P(8)
		local name = line(b, FS(16), C.ink)
		name.Position = UDim2.fromOffset(x, P(8))
		local uses = chip(b, 12, C.ink, C.sand)
		uses.AnchorPoint, uses.Position = Vector2.new(1, 0), UDim2.new(1, -P(10), 0, P(8))
		local about = Style.small(b, "", 12, C.muted, UDim2.fromOffset(w - x - P(8), h - P(36)))
		about.Position, about.ZIndex, about.TextYAlignment, about.LineHeight =
			UDim2.fromOffset(x, P(30)), 2, Enum.TextYAlignment.Top, 0.9
		local tick = tileTick(b, P(26))
		local function paint(p: Option)
			local gold = p.chosen == true and p.off == nil
			RumbleArt.set(b, if gold then "tabon" else "slot")
			RumbleArt.off(b, p.off ~= nil, 0.5)
			local img = icon(p.icon)
			if img then
				img.Size = UDim2.fromOffset(is, is)
				dim(img, if p.off then 0.5 else 0)
			end
			local words = p.pill or p.tag or ""
			uses.Visible, uses.Text = words ~= "" and not small, words
			uses.BackgroundColor3, uses.TextColor3 = if p.pill then WHITE else C.ink, if p.pill then C.ink else C.sand
			local usesW = if uses.Visible then textW(words, 12) + 20 else 0
			name.Text, name.TextTransparency = p.text, if p.off then 0.45 else 0
			name.Size = UDim2.fromOffset(math.max(20, w - x - P(10) - usesW - 4), FS(16) + 4)
			about.Text = p.off or p.sub or ""
			about.TextColor3 = if p.off then C.bad else C.muted
			about.Font = if p.off then Enum.Font.FredokaOne else Enum.Font.Nunito
			tickFor(tick, (view and view.name or "") .. p.id, gold)
		end
		return { gui = b, kind = "item", paint = paint }
	end

	-- "No item": the wide tile under the items; never gold.
	local function noItemTile(o: Option): Tile
		local tw, h = tileSize()
		local w = if small then tw else G.cw
		local b = RumbleArt.button(tilesFrame, "", click(o.id), "slot", UDim2.fromOffset(w, h))
		b.Name = o.id
		local name = line(b, FS(16), C.ink)
		name.Position, name.Size = UDim2.fromOffset(P(14), P(8)), UDim2.fromOffset(w - P(28), FS(16) + 4)
		local about = line(b, 12, C.muted, true)
		about.Position, about.Size = UDim2.fromOffset(P(14), P(8) + FS(16) + 6), UDim2.fromOffset(w - P(28), 16)
		local function paint(p: Option)
			name.Text, about.Text = p.text, p.sub or ""
		end
		return { gui = b, kind = "noitem", paint = paint }
	end

	-- GUARD's tile: the whole box, the shield and what Guard does; gold while the animal guards.
	local function guardTile(o: Option): Tile
		local tall = content.Size.Y.Offset
		local b = RumbleArt.button(tilesFrame, "", click(o.id), "slot", UDim2.fromOffset(G.cw, tall))
		b.Name = o.id
		local is = math.min(P(100), tall - 16)
		local shield = Style.icon(b, "shield", is) -- (a Titan's Roar: the war horn)
		shield.AnchorPoint, shield.Position, shield.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, P(14), 0.5, 0), 2
		local x = P(14) + is + P(14)
		local col = frame(b, "Words", 2)
		col.Position, col.Size = UDim2.fromOffset(x, 0), UDim2.new(1, -x - P(10), 1, 0)
		Style.list(col, P(4)).VerticalAlignment = CENTRE_Y
		local big = label(col, "", FS(30), C.ink)
		big.LayoutOrder = 1
		local what = Style.small(col, "", FS(15), C.ink, UDim2.new(1, 0, 0, FS(15) + 4))
		what.LayoutOrder, what.TextWrapped, what.ZIndex = 2, false, 2
		local back = strip(col, 4, FS(15) + 4, 2)
		back.LayoutOrder = 3
		local plus = label(back, "", FS(15), C.ink, true)
		plus.LayoutOrder = 1
		local backBolt = RumbleArt.icon(back, "stamina", FS(16))
		backBolt.LayoutOrder, backBolt.ZIndex = 2, 2
		local backWords = label(back, "stamina back", FS(15), C.ink, true)
		backWords.LayoutOrder = 3
		local about = Style.small(col, "", 12, C.muted, UDim2.new(1, 0, 0, 32))
		about.LayoutOrder, about.ZIndex, about.TextYAlignment = 4, 2, Enum.TextYAlignment.Top
		about.Visible = not small
		local tick = tileTick(b, P(28))
		local function paint(p: Option)
			local gold = p.chosen == true
			RumbleArt.set(b, if gold then "tabon" else "slot")
			shield.Image = if p.icon == "horn" then RumbleArt.ICON.horn else Style.ICONS.shield
			big.Text, what.Text = p.word or "GUARD", p.text
			back.Visible = p.tag ~= nil
			plus.Text = p.tag or ""
			backWords.Text = if p.icon == "horn" then "stamina" else "stamina back" -- (a Roar pays)
			about.Text = p.sub or ""
			tickFor(tick, (view and view.name or "") .. p.id, gold)
		end
		return { gui = b, kind = "guard", paint = paint }
	end

	-- A box of the pick-a-target pop-up: the foe's (or ally's) name and next move, its health with the part this hit
	-- takes flashing, the hit, and whether it knocks it out. Pointed at, it lifts (point()); a click on the pointed
	-- one picks, and a tap on another only points (a phone's first tap).
	local function pickBox(o: Option, w: number, h: number): Tile
		local b = Instance.new("TextButton")
		b.Name, b.Text, b.AutoButtonColor, b.BackgroundTransparency = o.id, "", false, 1
		b.Size, b.ZIndex = UDim2.fromOffset(w, h), 2
		RumbleArt.piece(b, "slot")
		b.Parent = pickFrame
		local x = P(9)
		local name = line(b, FS(16), C.ink)
		name.Position, name.Size = UDim2.fromOffset(x, P(7)), UDim2.fromOffset(w - 2 * x - P(14), FS(16) + 4)
		local rank = chip(b, 12, C.gold, C.ink)
		rank.AnchorPoint, rank.Position = Vector2.new(1, 0), UDim2.new(1, -x + 4, 0, -P(9))
		local sub = Style.small(b, "", 12, C.muted, UDim2.fromOffset(w - 2 * x, if small then 16 else 30))
		sub.Position, sub.ZIndex, sub.TextYAlignment, sub.LineHeight =
			UDim2.fromOffset(x, P(7) + FS(16) + 4), 2, Enum.TextYAlignment.Top, 0.9
		sub.TextTruncate = Enum.TextTruncate.AtEnd
		-- health after the plan: what is left in its colour, what the plan changes in gold, what is gone dark
		local ty = h - P(10) - P(22) - P(6) - 14 - P(4) - P(14)
		local track = Style.frame(b, UDim2.fromOffset(w - 2 * x, P(14)), C.ink)
		track.Position, track.ZIndex, track.ClipsDescendants = UDim2.fromOffset(x, ty), 2, true
		round(track, P(6))
		Style.stroke(track, C.ink, 2)
		local fill = Style.frame(track, UDim2.fromScale(0, 1), C.bad)
		fill.ZIndex = 3
		local loss = Style.frame(track, UDim2.fromScale(0, 1), Style.N.gold)
		loss.ZIndex = 3
		local nums = line(b, 12, C.ink, true)
		nums.Position, nums.Size = UDim2.fromOffset(x, ty + P(14) + 2), UDim2.fromOffset(w - 2 * x, 14)
		local hit = strip(b, 4, P(22), 2)
		hit.Position = UDim2.fromOffset(x, h - P(10) - P(22))
		local hitChip = Style.frame(hit, UDim2.fromOffset(0, P(22)), CHOOSING)
		hitChip.AutomaticSize, hitChip.LayoutOrder, hitChip.ZIndex = Enum.AutomaticSize.X, 1, 2
		local hitCorner = Instance.new("UICorner")
		hitCorner.CornerRadius, hitCorner.Parent = UDim.new(0.5, 0), hitChip
		Style.stroke(hitChip, C.ink, 2)
		local hitPad = Instance.new("UIPadding")
		hitPad.PaddingLeft, hitPad.PaddingRight, hitPad.Parent = UDim.new(0, 3), UDim.new(0, 8), hitChip
		Style.list(hitChip, 3, true).VerticalAlignment = CENTRE_Y
		local hitIcon = iconSlot(hitChip, P(18), 1, 3)
		local hitN = label(hitChip, "", FS(14), C.ink)
		hitN.LayoutOrder, hitN.ZIndex = 2, 3
		local ko = chip(hit, 12, C.good, WHITE)
		ko.LayoutOrder = 2
		local leaves = label(hit, "", 13, C.ink, true)
		leaves.LayoutOrder = 3
		local tick = tileTick(b, P(28))
		local flash: Tween? = nil
		b.Activated:Connect(function()
			-- (a touch picks at once: the box says all there is to know; QA sweep, card 44)
			if o.id ~= picked and not Style.touch() then
				Style.sound("hover")
				on.point(o.id)
				return
			end
			Style.sound("press")
			on.point(o.id)
			local f = current[o.id]
			if f then
				f()
			end
		end)
		local function paint(q: Option)
			o = q
			name.Text = q.text
			rank.Visible, rank.Text = q.rank ~= nil or q.tag ~= nil, q.rank or q.tag or ""
			rank.BackgroundColor3 = if q.rank == "BOSS" or q.tag then C.bad else C.gold
			rank.TextColor3 = if q.rank == "BOSS" or q.tag then WHITE else C.ink
			sub.Text = q.sub or ""
			local hp = q.hp or { 0, 1 }
			local heal = q.kind == "ally"
			local d = q.dmg or 0
			local left = hp[1] - (q.before or 0) -- (PLAY-13: `d` is already cut to this)
			local now = math.clamp(hp[1] / math.max(1, hp[2]), 0, 1)
			local after = math.clamp((left + (if heal then d else -d)) / math.max(1, hp[2]), 0, 1)
			fill.BackgroundColor3 = if heal then C.good else C.bad
			fill.Size = UDim2.fromScale(if heal then now else after, 1)
			loss.Position = UDim2.fromScale(math.min(now, after), 0)
			loss.Size = UDim2.fromScale(math.abs(now - after), 1)
			if flash == nil and not calm() then
				flash = TweenService:Create(loss, BLINK, { BackgroundTransparency = 0.35 });
				(flash :: Tween):Play()
			end
			nums.Text = `{hp[1]} / {hp[2]}`
			hit.Visible = d > 0
			hitIcon(if heal then "heal" else "damage")
			hitN.Text = if heal then `+{d}` else `{d} dmg`
			local out = not heal and d >= left
			ko.Visible, ko.Text = out, "KNOCKS IT OUT"
			leaves.Visible = not out and not small
			leaves.Text = if heal then `to {math.min(hp[2], hp[1] + d)}` else `leaves it {math.max(0, left - d)}`
			tickFor(tick, (view and view.name or "") .. q.id, q.chosen == true)
		end
		return { gui = b, kind = o.kind, paint = paint }
	end

	-- A team card: its portrait, name, health, plan box (its attack and whom it hits), the order badge, its item's
	-- and card's chips, the tick once planned; a ring for the selected one, "DOWN" over a fallen one.
	local function memberCard(o: Option, w: number, h: number): Member
		local b = RumbleArt.button(teamCards, "", click(o.id), "slot", UDim2.fromOffset(w, h))
		b.Name = o.id
		-- (every place on the button is set here, once: a press moves its children and a click's redraw must not)
		-- (a phone's is a chip: the portrait on the left, the words beside it)
		local ps = if small then h - 8 else math.min(P(58), w - P(26))
		local col, colW = 0, w
		if small then
			col, colW = ps + 4, w - ps - 6
		end
		local y = P(6)
		if o.art then
			local pic = Portrait.new(b, o.art, {
				size = UDim2.fromOffset(ps, ps),
				background = C.cardHi,
				zoom = 0.9,
				coat = o.coat,
			})
			pic.Position, pic.ZIndex = UDim2.fromOffset(if small then 4 else (w - ps) // 2, if small then 4 else y), 2
			Style.stroke(pic, C.ink, 2)
		end
		y = if small then 2 else y + ps + P(4)
		local name = line(b, FS(15), C.ink)
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.Position, name.Size = UDim2.fromOffset(col + 3, y), UDim2.fromOffset(colW - 6, FS(15) + 3)
		y += FS(15) + P(5)
		local track = Style.frame(b, UDim2.fromOffset(colW - 2 * P(7), P(10)), TRACK)
		track.Position, track.ZIndex, track.ClipsDescendants = UDim2.fromOffset(col + P(7), y), 2, true
		round(track, P(5))
		Style.stroke(track, C.ink, 2)
		local fill = Style.frame(track, UDim2.fromScale(1, 1), C.good)
		fill.ZIndex = 2
		y += P(10) + 2
		-- the share the foes are about to take, in red at the bar's end; its figure over the portrait (decision 0188)
		local loss = Style.frame(track, UDim2.new(), C.bad)
		loss.Name, loss.ZIndex = "Incoming", 3
		local threat = label(b, "", math.max(12, FS(13)), WHITE)
		threat.Name, threat.ZIndex = "Threat", 6
		threat.AnchorPoint = Vector2.new(0.5, 1)
		threat.Position = if small
			then UDim2.fromOffset(4 + ps // 2, h - 3)
			else UDim2.fromOffset(w // 2, P(6) + ps + 2)
		threat.BackgroundColor3, threat.BackgroundTransparency = C.bad, 0
		Style.round(threat, 99)
		Style.stroke(threat, C.ink, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		local threatPad = Instance.new("UIPadding")
		threatPad.PaddingLeft, threatPad.PaddingRight = UDim.new(0, 4), UDim.new(0, 4)
		threatPad.Parent = threat
		local hp = line(b, 12, C.muted, true)
		hp.TextXAlignment = Enum.TextXAlignment.Center
		hp.Position, hp.Size, hp.Visible = UDim2.fromOffset(2, y), UDim2.fromOffset(w - 4, 14), not small
		y += if small then 2 else 16
		local planH = math.max(if small then 15 else 30, h - y - P(5))
		local planBox = Style.frame(b, UDim2.fromOffset(colW - 2 * P(5), planH), CREAM)
		planBox.Position, planBox.ZIndex = UDim2.fromOffset(col + P(5), y), 2
		round(planBox, P(9))
		Style.stroke(planBox, C.ink, 2)
		local words = frame(planBox, "Words", 2)
		words.Size = UDim2.fromScale(1, 1)
		Style.list(words, 1).VerticalAlignment = CENTRE_Y
		local plan = line(words, FS(13), C.ink)
		plan.TextXAlignment, plan.LayoutOrder = Enum.TextXAlignment.Center, 1
		plan.Size = UDim2.new(1, -4, 0, FS(13) + 3)
		local aim = line(words, 12, C.muted, true)
		aim.TextXAlignment, aim.LayoutOrder = Enum.TextXAlignment.Center, 2
		aim.Size = UDim2.new(1, -4, 0, 14)
		local badge = Style.text(b, "", FS(13), C.ink, UDim2.fromOffset(P(24), P(24)))
		badge.Name, badge.Position, badge.ZIndex = "Order", UDim2.fromOffset(-P(8), -P(8)), 5
		badge.TextXAlignment, badge.BackgroundTransparency = Enum.TextXAlignment.Center, 0
		Style.round(badge, 99)
		Style.stroke(badge, C.ink, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		local function chipAt(n: number): Frame
			local c = Style.frame(b, UDim2.fromOffset(P(22), P(22)), WHITE)
			c.Name, c.ZIndex = "Chip", 4
			c.Position = UDim2.fromOffset(w - P(18), P(4) + (n - 1) * P(24))
			Style.round(c, 99)
			Style.stroke(c, C.ink, 2)
			return c
		end
		local itemChip, cardChip = chipAt(1), chipAt(2)
		local itemIcon = iconSlot(itemChip, P(16), 0, 5)
		local cardIcon = RumbleArt.icon(cardChip, "cards", P(16))
		cardIcon.AnchorPoint, cardIcon.Position, cardIcon.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 5
		local tick = RumbleArt.tick(b, P(24))
		tick.Name, tick.AnchorPoint, tick.ZIndex, tick.Visible = "Tick", Vector2.new(0.5, 0.5), 6, false
		tick.Position = UDim2.fromOffset(w - P(8), y + P(2)) -- (the plan box's corner: clear of the next card's badge)
		local gold = frame(b, "Ring", 4)
		gold.Position, gold.Size = UDim2.fromOffset(-5, -5), UDim2.new(1, 10, 1, 10)
		Style.round(gold, 16)
		Style.stroke(gold, C.gold, 4)
		local down = label(b, "DOWN", FS(16), WHITE)
		down.AnchorPoint, down.Position, down.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.45), 6
		down.BackgroundColor3, down.BackgroundTransparency = C.bad, 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = down
		Style.stroke(down, C.ink, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		local downPad = Instance.new("UIPadding")
		downPad.PaddingLeft, downPad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
		downPad.Parent = down
		return {
			b = b,
			key = "",
			name = name,
			fill = fill,
			loss = loss,
			threat = threat,
			hp = hp,
			box = planBox,
			plan = plan,
			aim = aim,
			badge = badge,
			tick = tick,
			itemChip = itemChip,
			itemIcon = itemIcon,
			cardChip = cardChip,
			ring = gold,
			down = down,
		}
	end

	local function paintMember(m: Member, o: Option, order: number)
		local fallen = o.off ~= nil
		local sel = o.chosen == true and not fallen
		RumbleArt.off(m.b, fallen, 0.5) -- (a tap on a fallen card is denied: it is no option)
		RumbleArt.set(m.b, if sel then "tabon" else "slot")
		m.name.Text, m.name.TextTransparency = o.text, if fallen then 0.4 else 0
		local hp = o.hp or { 0, 1 }
		local f = math.clamp(hp[1] / math.max(1, hp[2]), 0, 1)
		m.fill.BackgroundColor3 = if f > 0.5 then C.good else C.gold
		move(m.fill, DRAIN, { Size = UDim2.fromScale(f, 1) })
		m.hp.Text = `{hp[1]} / {hp[2]}`
		local hit = if fallen then 0 else o.threat or 0
		local after = math.clamp((hp[1] - hit) / math.max(1, hp[2]), 0, 1)
		m.loss.Position, m.loss.Size = UDim2.fromScale(after, 0), UDim2.fromScale(f - after, 1)
		m.threat.Visible = hit > 0
		m.threat.Text = if hit >= hp[1] then `−{math.floor(hit)} KO` else `−{math.floor(hit)}`
		local planned = o.plan ~= nil
		m.box.Visible = not fallen
		m.box.BackgroundColor3 = if planned then PLANNED elseif sel then CHOOSING else CREAM
		-- (a phone's card is about 40 px across inside: one short word, and no second line)
		local word = o.plan or (if sel then "Choosing…" else "No attack yet")
		m.plan.Text = if small
			then (if o.plan then string.match(o.plan, "^%S+") or o.plan elseif sel then "…" else "—")
			else word
		m.plan.TextColor3 = if planned or sel then C.ink else C.bad
		m.aim.Text, m.aim.Visible = o.aim or "", o.aim ~= nil and not small
		m.badge.Text = tostring(order)
		m.badge.BackgroundColor3 = if planned or sel then C.gold else CREAM
		m.itemChip.Visible = o.item ~= nil and not fallen
		m.itemIcon(o.item)
		m.cardChip.Visible = o.carded == true and not fallen
		m.cardChip.Position = UDim2.fromOffset(m.itemChip.Position.X.Offset, if o.item then P(28) else P(4))
		tickFor(m.tick, "team" .. o.id, planned and not fallen)
		m.ring.Visible, m.down.Visible = sel, fallen
	end

	-- The hand: a card a place, side by side (overlapping only when it must) and never moved; the one pointed at
	-- lifts and grows a little over its neighbours, which stay where they are.
	local function layHand(instant: { [string]: boolean }?)
		local n = #handOrder
		if n == 0 then
			return
		end
		local fw, fh = handFrame.Size.X.Offset, handFrame.Size.Y.Offset
		local lift = P(14)
		local tallest, widest = 0, 0
		for _, id in handOrder do
			local s = hand[id].holder.Size
			tallest, widest = math.max(tallest, s.Y.Offset), math.max(widest, s.X.Offset)
		end
		local k = math.min(1, (fh - lift - 6) / math.max(1, tallest)) -- the hand's scale: it fits under the title
		local last = hand[handOrder[n]].holder.Size.X.Offset * k
		local step = math.min(widest * k + P(6), (fw - last - 4) / math.max(1, n - 1))
		local x0 = math.max(0, (fw - (step * (n - 1) + last)) / 2)
		handX0, handStep = x0, math.max(1, step)
		for i, id in handOrder do
			local c = hand[id]
			local up = id == focus
			c.holder.ZIndex = if up then 40 else 10 + i
			c.holder.Position = UDim2.fromOffset(x0 + (i - 1) * step, fh - 2) -- (anchored at its bottom left)
			local s = k * (if up then 1.08 else 1)
			local at = UDim2.fromOffset(x0 + (i - 1) * step, fh - 2 - (if up then lift else 0))
			if instant and instant[id] then
				c.holder.Position, c.scale.Scale = at, s
			else
				move(c.holder, QUICK, { Position = at })
				move(c.scale, QUICK, { Scale = s })
			end
		end
	end

	-- The right column: what the lifted card is and does (or sell mode's words).
	local function showInfo()
		local v = view
		if v == nil then
			return
		end
		Style.clear(infoStats)
		local o = if focus then cardOpts[focus :: string] else nil
		if v.content == "sell" then
			infoName.Text, infoName.TextColor3 = "SELL MODE", C.bad
			infoLine.Text = if small then "Pick one to sell." else "Pick a card to sell for stamina: one a turn."
			return
		end
		infoName.TextColor3 = C.ink
		infoName.Text = if o then string.upper(o.title or o.text) else ""
		infoLine.Text = if o then o.line or "" else ""
		local c = if o then o.card else nil
		infoStats.Visible = c ~= nil
		if c then
			for i = 1, if c.move then 0 else c.stars do
				local s = RumbleArt.icon(infoStats, "star", 14)
				s.LayoutOrder, s.ZIndex = i, 2
			end
			local b = RumbleArt.icon(infoStats, "stamina", 14)
			b.LayoutOrder, b.ZIndex = 10, 2
			local cost = label(infoStats, `{RumbleRules.cost(c)} stamina`, 12, C.ink, true)
			cost.LayoutOrder = 11
		end
	end

	-- A card of the hand: a holder (its UIScale for the lift, never a Style.button: its squash would fight it) with a
	-- clear Hit over the face. A mouse points by hovering (HudRumble's hook), so a click chooses; a tap points first.
	local function handCard(o: Option): Hand
		local h = frame(handFrame, o.id, 1)
		h.AnchorPoint = Vector2.new(0, 1)
		local s = Instance.new("UIScale")
		s.Name, s.Parent = "Focus", h
		local hit = Instance.new("TextButton")
		hit.Name, hit.BackgroundTransparency, hit.Text, hit.AutoButtonColor = "Hit", 1, "", false
		hit.Size, hit.ZIndex = UDim2.fromScale(1, 1), 30
		hit.Parent = h
		hit.MouseMoved:Connect(hoverHand)
		local id = o.id
		hit.Activated:Connect(function()
			if id ~= focus then
				Style.sound("hover")
				on.point(id)
				return
			end
			Style.sound(if h:GetAttribute("Kind") == "off" then "denied" else "press")
			on.point(id)
			local f = current[id]
			if f then
				f()
			end
		end)
		return { holder = h, scale = s, face = nil, key = "", x = 0 }
	end

	-- A card's face is rebuilt only when its own look changes: each rebuild makes a new Portrait.
	local function paintCard(c: Hand, o: Option)
		local key = table.concat({
			tostring(o.art),
			tostring(o.title),
			tostring(o.off),
			tostring(o.warn),
			tostring(o.on),
			tostring(o.chosen),
			tostring(o.sell),
			tostring(small),
		}, "|")
		if key ~= c.key then
			local old = c.face
			if old then
				old:Destroy()
			end
			local face = RumbleCards.face(c.holder, o.card :: any, {
				art = o.art,
				title = o.title,
				off = o.off,
				warn = o.warn,
				on = o.on,
				chosen = o.chosen,
				sell = o.sell,
				compact = small,
			})
			face.ZIndex = 1
			c.face, c.key = face, key
			local size = RumbleCards.size(o.card :: any, small)
			c.holder.Size = UDim2.fromOffset(size.X, size.Y)
		end
		c.holder:SetAttribute("Kind", if o.off then "off" else nil)
		local tk = (view and view.name or "") .. o.id
		local was = chosen[tk]
		chosen[tk] = o.chosen == true
		local face = c.face
		if o.chosen and not was and face and not calm() then
			local t = face:FindFirstChild("Chosen")
			if t and t:IsA("GuiObject") then
				RumbleFx.slam(t, 1.6, 0.2)
			end
		end
	end

	-- A small option in the right column: its icon and words (a second line on a desk), gold when chosen.
	local function smallOpt(o: Option): SmallOpt
		local b = RumbleArt.button(right, "", click(o.id), "tab", UDim2.new())
		b.Name, b.ZIndex = o.id, 1
		local word = line(b, 14, C.ink)
		local sub = line(b, 12, C.muted, true)
		return { b = b, word = word, sub = sub, icon = iconSlot(b, 20, 0, 2) }
	end
	local function paintSmall(s: SmallOpt, o: Option, at: number)
		local bh = if small then 46 else 36
		local w = right.Size.X.Offset
		s.b.Size = UDim2.fromOffset(w, bh)
		s.b.Position = UDim2.fromOffset(0, right.Size.Y.Offset - (2 - at + 1) * (bh + 6) + 6)
		RumbleArt.set(s.b, if o.chosen then "tabon" else "tab")
		RumbleArt.off(s.b, o.off ~= nil, 0.55)
		local img = s.icon(o.icon)
		local x = 8
		if img then
			img.Size, img.AnchorPoint, img.Position =
				UDim2.fromOffset(20, 20), Vector2.new(0, 0.5), UDim2.new(0, 6, 0.5, -2)
			dim(img, if o.off then 0.55 else 0)
			x = 30
		end
		local two = not small and o.sub ~= nil
		s.word.Text, s.word.TextSize = o.text, if small then 12 else 14
		s.word.Position = UDim2.fromOffset(x, if two then 2 else (bh - 20) // 2)
		s.word.Size = UDim2.new(1, -x - 4, 0, 18)
		s.word.TextColor3 = if o.off then C.muted else C.ink
		s.sub.Visible, s.sub.Text = two, o.sub or ""
		s.sub.Position, s.sub.Size = UDim2.fromOffset(x, 18), UDim2.new(1, -x - 4, 0, 14)
		s.sub.TextColor3 = if o.chosen then C.ink else C.muted
	end

	local function paintTab(t: Tab, name: string)
		local p = tabs[t.key]
		if p == nil then
			return
		end
		RumbleArt.set(p.b, if t.open then "tabon" else "tab")
		RumbleArt.off(p.b, t.off == true, 0.55)
		p.word.Text, p.word.TextColor3 = t.text, if t.off then C.muted else C.ink
		if t.key == "guard" then -- a Titan's is its Roar
			p.icon.Image = if t.icon == "horn" then RumbleArt.ICON.horn else Style.ICONS.shield
		end
		dim(p.icon, if t.off then 0.55 else 0)
		local bh = p.b.Size.Y.Offset
		local two = t.sub ~= nil
		local wh, sh = p.word.Size.Y.Offset, p.sub.Size.Y.Offset
		local y0 = (bh - 3 - (if two then wh + sh - 2 else wh)) // 2
		p.word.Position = UDim2.fromOffset(p.word.Position.X.Offset, y0)
		p.sub.Position = UDim2.fromOffset(p.sub.Position.X.Offset, y0 + wh - 2)
		p.sub.Text, p.sub.Visible = t.sub or "", two
		p.sub.TextColor3 = if t.open then C.ink else C.muted
		tickFor(p.tick, name .. "tab:" .. t.key, t.done)
	end

	-- GO on the QTE chain's right: gold and glowing once the plan is whole, else grey with what is left or why.
	local function paintGo(go: Go)
		local now = go.ready and go.why == nil
		RumbleArt.set(goBtn, if now then "tabon" else "tab")
		RumbleArt.off(goBtn, not now, 0.35)
		goGlow.Visible = now
		goWord.Text = if now then "GO!" else "GO"
		goWord.TextColor3, goEdge.Enabled = if now then WHITE else DULL, now
		goWord.TextSize = if now then FS(26) else FS(19)
		local gh = goHolder.Size.Y.Offset
		goSub.Visible = not now
		goSub.Text = go.why or `{go.left} to plan`
		goSub.TextColor3 = if go.why then C.bad else DULL
		if now then
			goWord.Position, goWord.Size = UDim2.fromOffset(0, 0), UDim2.new(1, 0, 1, -3)
		else
			goWord.Position, goWord.Size = UDim2.fromOffset(0, 2), UDim2.new(1, 0, 0, gh // 2)
			goSub.Position, goSub.Size = UDim2.fromOffset(4, gh // 2), UDim2.new(1, -8, 0, gh // 2 - 4)
		end
		if now and not wasReady and not calm() then
			RumbleFx.slam(goHolder, 1.15, 0.2)
		end
		wasReady = now
	end

	-- YOUR CHAIN: a row an animal (and RUMBLE!'s), then the QTE chain's bar: every press in play order, how many
	-- and how long, the score it predicts; the turn's damage and healing in the box's header.
	local function drawChain(ch: Chain?)
		Style.clear(rowsFrame)
		Style.clear(barCells)
		if ch == nil then
			return
		end
		local n = #ch.rows
		local gap = P(5)
		local rh = math.clamp(math.floor((rowsFrame.Size.Y.Offset - (n - 1) * gap) / math.max(1, n)), 18, P(28))
		local nameW = if small then 82 else 128
		for i, r in ch.rows do
			local f = Style.frame(rowsFrame, UDim2.new(1, 0, 0, rh), WHITE)
			f.Name, f.LayoutOrder, f.ZIndex = "Row", i, 2
			round(f, P(10))
			local edge = Style.stroke(f, C.ink, 2)
			local planned = r.what ~= nil
			f.BackgroundTransparency, edge.Transparency = if planned then 0 else 0.4, if planned then 0 else 0.5
			local d = math.min(rh - 6, P(20))
			if r.n == 0 then
				local ic = RumbleArt.icon(f, "rumble", d)
				ic.AnchorPoint, ic.Position, ic.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, P(6), 0.5, 0), 3
			else
				local dot = Style.text(f, tostring(r.n), math.max(12, d - 8), C.ink, UDim2.fromOffset(d, d))
				dot.AnchorPoint, dot.Position, dot.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, P(6), 0.5, 0), 3
				dot.TextXAlignment, dot.BackgroundTransparency = Enum.TextXAlignment.Center, 0
				dot.BackgroundColor3 = if planned then C.gold else CREAM
				Style.round(dot, 99)
				Style.stroke(dot, C.ink, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			end
			local tint = r.colour:Lerp(C.ink, 0.25):ToHex()
			local nm = line(f, FS(14), C.ink)
			nm.RichText = true
			nm.Text = `<font color="#{tint}">{r.name}</font>` .. (if r.what then ` · {r.what}` else "")
			nm.AnchorPoint, nm.ZIndex = Vector2.new(0, 0.5), 3
			nm.Position, nm.Size = UDim2.new(0, P(6) + d + P(6), 0.5, 0), UDim2.fromOffset(nameW, FS(14) + 4)
			-- a long move (the Elephant's Earthshaker) shrinks to fit, as fitName's, not cut to "…" (QA sweep, PLAY-7)
			local full = textW(r.name .. (if r.what then ` · {r.what}` else ""), nm.TextSize)
			if full > nameW then
				nm.TextSize = math.max(9, math.floor(nm.TextSize * nameW / full))
			end
			local x = P(6) + d + P(6) + nameW + P(4)
			if not planned then
				local none = label(f, "no attack yet", 12, C.muted, true)
				none.AnchorPoint, none.Position, none.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, x, 0.5, 0), 3
				continue
			end
			local boxes = strip(f, 2, rh, 3)
			boxes.AnchorPoint, boxes.Position = Vector2.new(0, 0.5), UDim2.new(0, x, 0.5, 0)
			local bs = math.max(10, math.min(rh - 8, P(18)))
			local extra = r.extra or 0
			for b, kind in r.presses do
				pressBox(boxes, bs, kind, if b > #r.presses - extra then C.gold else C.ink, b)
			end
			if r.card then
				local ic = RumbleArt.icon(boxes, if r.combo then "combostars" else "cards", bs + 2)
				ic.LayoutOrder, ic.ZIndex = 99, 3
				if r.card ~= "fires" then
					dim(ic, 0.5)
				end
			end
			if #r.presses == 0 and r.none then
				local none = label(boxes, r.none, 12, C.muted, true)
				none.LayoutOrder = 1
			end
			local rightRow = strip(f, P(4), rh, 3)
			rightRow.AnchorPoint, rightRow.Position = Vector2.new(1, 0.5), UDim2.new(1, -P(7), 0.5, 0)
			if r.aim and not small then
				local a = label(rightRow, r.aim, 12, C.muted, true)
				a.LayoutOrder = 1
			end
			if r.amount and r.amount > 0 then
				local ic = RumbleArt.icon(rightRow, if r.heal then "heal" else "damage", P(17))
				ic.LayoutOrder, ic.ZIndex = 2, 3
				local t =
					label(rightRow, (if r.heal then "+" else "") .. tostring(math.floor(r.amount + 0.5)), FS(14), C.ink)
				t.LayoutOrder = 3
			end
		end
		-- the header's sums
		local dmg, heal = math.floor(ch.damage + 0.5), math.floor(ch.heal + 0.5)
		sums.Visible = dmg > 0 or heal > 0
		sumIcon.Visible, sumDmg.Visible, sumDmg.Text = dmg > 0, dmg > 0, `{dmg} damage`
		healIcon.Visible, sumHeal.Visible, sumHeal.Text = heal > 0, heal > 0, `+{heal}`
		-- the bar: its words, a cell a press (shrinking to fit; six dashes while the chain is empty), the score
		local bw, bh = bar.Size.X.Offset, bar.Size.Y.Offset
		local sw = if small then 58 else 84
		local inner = bw - 2 * P(9) - sw - P(8)
		local m = #ch.cells
		local secs = math.floor(ch.seconds + 0.5)
		barTop.Position = UDim2.fromOffset(P(9), P(5))
		barWord.TextSize, barTime.TextSize = 12, 12
		barWord.Visible = not small or m == 0
		barTime.Text = if m > 0
			then `{ch.presses} {if ch.presses == 1 then "press" else "presses"} · {if small then "" else "about "}{secs} s`
			else "plan an attack to start it"
		local sz, g = P(15), P(2)
		while m > 0 and m * (sz + g) > inner and sz > 6 do
			sz -= 1
		end
		-- (2 px more each side: the cells' strokes draw outside them, and the clip would cut their tops off)
		barCells.Position = UDim2.fromOffset(P(9) - 2, bh - P(6) - math.max(sz, P(15)) - 2)
		barCells.Size = UDim2.fromOffset(inner + 4, math.max(sz, P(15)) + 4)
		barCellPad.PaddingLeft = UDim.new(0, 2)
		barCellList.Padding = UDim.new(0, g)
		if m == 0 then
			for k = 1, 6 do
				local e = Style.frame(barCells, UDim2.fromOffset(sz, sz), C.ink)
				e.LayoutOrder, e.BackgroundTransparency, e.ZIndex = k, 1, 3
				round(e, math.max(2, sz // 4))
				Style.stroke(e, DULL, 2)
			end
		end
		for k, c in ch.cells do
			local e = Style.frame(barCells, UDim2.fromOffset(sz, sz), c.colour:Lerp(WHITE, 0.55))
			e.LayoutOrder, e.ZIndex = k, 3
			e.BackgroundTransparency = if c.faded then 0.55 else 0
			round(e, math.max(2, sz // 4))
			Style.stroke(e, if c.gold then C.gold else WHITE, if sz > 9 then 2 else 1)
		end
		scoreWord.Position, scoreWord.Size = UDim2.new(1, -P(9) - sw, 0, P(3)), UDim2.fromOffset(sw, 14)
		scoreWord.Visible = not small
		scoreRow.Position = UDim2.new(1, -P(9), 0, if small then (bh - 26) // 2 else P(16))
		scoreIcon.Size = UDim2.fromOffset(P(18), P(18))
		scoreN.TextSize = FS(22)
		scoreN.Size = UDim2.fromOffset(0, FS(22) + 4)
		local score = ch.score
		scoreN.Text = if score and m > 0 then `+{math.floor(score + 0.5)}` else "+0"
		scoreN.TextColor3 = if score and m > 0 then ch.colour else DULL
	end

	-- The tiles of the moves, items and Guard contents, by id, in their places.
	local function drawTiles(v: MenuView, regs: { Reg })
		local count, items = 0, 0
		for _, o in v.options do
			if o.kind == "move" then
				count += 1
			elseif o.kind == "item" then
				items += 1
			end
		end
		local cols = math.max(1, count)
		if v.content == "items" then
			cols = math.max(2, items) + 1 -- the items (or their empty slots) and "No item"
		end
		if small and cols ~= tileCols then
			forgetTiles()
		end
		tileCols = cols
		local tw, th = tileSize()
		local gap = P(10)
		local listed: { [string]: boolean } = {}
		local moveAt, itemAt = 0, 0
		local build = { move = moveTile, item = itemTile, noitem = noItemTile, guard = guardTile } :: {
			[string]: (o: Option) -> Tile,
		}
		for _, o in v.options do
			local make = build[o.kind]
			if make == nil then
				continue
			end
			local t = tiles[o.id]
			if t == nil or t.kind ~= o.kind then
				if t then
					unring(t.gui)
					t.gui:Destroy()
				end
				t = make(o)
				tiles[o.id] = t
			end
			local tile = t :: Tile
			tile.paint(o)
			listed[o.id] = true
			if o.kind == "move" then
				moveAt += 1
				local col, row = (moveAt - 1) % 2, (moveAt - 1) // 2
				if small then
					col, row = moveAt - 1, 0
				end
				tile.gui.Position = UDim2.fromOffset(col * (tw + gap), row * (th + gap))
			elseif o.kind == "item" then
				itemAt += 1
				tile.gui.Position = UDim2.fromOffset((itemAt - 1) * (tw + gap), 0)
			elseif o.kind == "noitem" then
				tile.gui.Position = if small
					then UDim2.fromOffset((tileCols - 1) * (tw + gap), 0)
					else UDim2.fromOffset(0, th + gap)
			else
				tile.gui.Position = UDim2.fromOffset(0, 0)
			end
			table.insert(regs, { id = o.id, gui = tile.gui, fn = o.fn, side = o.side, slot = o.slot })
		end
		if v.content == "items" then -- a battle with fewer than two items: a bare slot in each empty place
			for s = itemAt + 1, 2 do
				local id = `~empty{s}`
				if tiles[id] == nil then
					local f = RumbleArt.slot(tilesFrame, UDim2.fromOffset(tw, th))
					f.Name, f.Position = id, UDim2.fromOffset((s - 1) * (tw + gap), 0)
					tiles[id] = { gui = f, kind = "empty", paint = function(_o: Option) end }
				end
				listed[id] = true
			end
		end
		for id, t in tiles do
			if not listed[id] then
				unring(t.gui)
				t.gui:Destroy()
				tiles[id] = nil
			end
		end
	end

	-- The pop-up's boxes, side by side, the pointed one lifted.
	local function liftBoxes()
		for id, t in tiles do
			if t.kind == "foe" or t.kind == "ally" then
				local up = id == picked
				local x = t.gui.Position.X.Offset
				move(t.gui, QUICK, { Position = UDim2.fromOffset(x, P(8) + (if up then 0 else P(8))) })
				t.gui.ZIndex = if up then 3 else 2
			end
		end
	end

	local function drawPick(v: MenuView, regs: { Reg })
		local list: { Option } = {}
		for _, o in v.options do
			if o.kind == "foe" or o.kind == "ally" then
				table.insert(list, o)
			end
		end
		local n = math.max(1, #list)
		local gap = P(10)
		local top = P(8) -- under the pop-up's line (the content grows down by G.lift with the raised box)
		local w = math.floor((G.cw - (n - 1) * gap) / n)
		local h = G.ch + G.lift - top - P(8)
		local listed: { [string]: boolean } = {}
		local row = if v.content == "ally" then "allies" else "foes"
		for i, o in list do
			local t = tiles[o.id]
			if t == nil then
				t = pickBox(o, w, h)
				tiles[o.id] = t
			end
			local tile = t :: Tile
			tile.paint(o)
			listed[o.id] = true
			local up = o.id == picked
			tile.gui.Position = UDim2.fromOffset((i - 1) * (w + gap), top + (if up then 0 else P(8)))
			table.insert(
				regs,
				{ id = o.id, gui = tile.gui, fn = o.fn, side = o.side, slot = o.slot, row = row, wrap = true } :: Reg
			)
		end
		for id, t in tiles do
			if not listed[id] then
				unring(t.gui)
				t.gui:Destroy()
				tiles[id] = nil
			end
		end
		if picked == nil or not listed[picked :: string] then
			picked = if list[1] then list[1].id else nil
		end
	end

	local function drawCards(v: MenuView, regs: { Reg }, sideRegs: { Reg })
		local listed: { [string]: boolean } = {}
		handOrder = {}
		table.clear(cardOpts)
		local fresh: { [string]: boolean } = {}
		local start: string? = nil
		for _, o in v.options do
			if o.kind ~= "card" or o.card == nil then
				continue
			end
			listed[o.id] = true
			table.insert(handOrder, o.id)
			cardOpts[o.id] = o
			if o.chosen and start == nil then
				start = o.id
			end
		end
		for id, c in hand do
			if not listed[id] then
				unring(c.holder)
				moving[c.holder], moving[c.scale] = nil, nil
				c.holder:Destroy()
				hand[id] = nil
			end
		end
		for _, id in handOrder do
			local c = hand[id]
			if c == nil then
				c = handCard(cardOpts[id])
				hand[id] = c
				fresh[id] = true
			end
			paintCard(c :: Hand, cardOpts[id])
			table.insert(
				regs,
				{ id = id, gui = (c :: Hand).holder, fn = cardOpts[id].fn, row = "fan", wrap = false, box = handFrame } :: Reg
			)
		end
		-- the lifted card stays while listed, else the chosen one, else the first that can be played
		if focus == nil or not listed[focus :: string] then
			focus = start
			if focus == nil then
				for _, id in handOrder do
					if cardOpts[id].off == nil then
						focus = id
						break
					end
				end
			end
			focus = focus or handOrder[1]
		end
		layHand(fresh)
		-- the small options, bottom-aligned
		local sideList: { Option } = v.side or {}
		local keep: { [string]: boolean } = {}
		for j, o in sideList do
			local s = smalls[o.id] or smallOpt(o)
			smalls[o.id] = s
			keep[o.id] = true
			paintSmall(s, o, 2 - #sideList + j)
			table.insert(sideRegs, { id = o.id, gui = s.b, fn = o.fn } :: Reg)
		end
		for id, s in smalls do
			if not keep[id] then
				unring(s.b)
				s.b:Destroy()
				smalls[id] = nil
			end
		end
		showInfo()
	end

	-- YOUR TEAM: the stamina bar and the cards (kept by id; a new one only for a new animal or layout).
	local function drawTeam(v: MenuView, regs: { Reg })
		local n, gap = math.max(1, #v.team), P(8)
		local fw, fh = teamCards.Size.X.Offset, teamCards.Size.Y.Offset
		local w = math.floor((fw - (n - 1) * gap) / n)
		local h = fh - P(6)
		if small then
			w, h, gap = fw, math.min(52, (fh - (n - 1) * 4) // n), 4
			stam.Position = UDim2.fromOffset(0, n * (h + gap) + 2)
		end
		local listed: { [string]: boolean } = {}
		for i, o in v.team do
			local key = `{o.art}|{small}|{w}|{h}`
			local m = members[o.id]
			if m == nil or m.key ~= key then
				if m then
					unring(m.b)
					moving[m.b] = nil
					m.b:Destroy()
				end
				local made = memberCard(o, w, h)
				made.key = key
				members[o.id], m = made, made
			end
			local card = m :: Member
			-- the selected one steps out of line: up on a desk, to the right on a phone
			local at = if small
				then UDim2.fromOffset(if o.chosen then 6 else 0, (i - 1) * (h + gap))
				else UDim2.fromOffset((i - 1) * (w + gap), if o.chosen then 0 else P(6))
			if if small then card.b.Position.Y.Offset == at.Y.Offset else card.b.Position.X.Offset == at.X.Offset then
				if card.b.Position ~= at then
					move(card.b, QUICK, { Position = at })
				end
			else
				card.b.Position = at
			end
			paintMember(card, o, i)
			listed[o.id] = true
			if o.off == nil then
				table.insert(regs, { id = o.id, gui = card.b :: GuiObject, fn = o.fn })
			end
		end
		for id, m in members do
			if not listed[id] then
				unring(m.b)
				moving[m.b] = nil
				m.b:Destroy()
				members[id] = nil
			end
		end
	end

	-- The box: YOUR CHAIN on HOME, else the submenu's title, hint, BACK (DONE) and content; a picker raises it into
	-- the pop-up.
	local function drawBox(v: MenuView, regs: { Reg }, sideRegs: { Reg })
		local home = v.content == "home"
		local pop = v.content == "foe" or v.content == "ally"
		local hgt = G.ph + raise(v.content)
		layContent(G.ch + (if small then raise(v.content) else 0))
		if holder.Size.Y.Offset ~= hgt then
			if hgt > G.ph and not calm() then
				holder.Size = UDim2.fromOffset(G.boxW, G.ph)
				move(holder, RISE, { Size = UDim2.fromOffset(G.boxW, hgt) })
			else
				moving[holder] = nil
				holder.Size = UDim2.fromOffset(G.boxW, hgt)
			end
		end
		popEdge.Visible = pop
		boxTitle.Text = if home then "YOUR CHAIN" else v.head
		boxTitle.TextSize = if home then FS(18) else FS(19)
		local hintW = if v.hint and not small and not home then textW(v.hint, 12) + 12 else 0
		boxHint.Visible, boxHint.Text = hintW > 0, v.hint or ""
		local rightW = if home then (if sums.Visible then sums.AbsoluteSize.X / kScale + 8 else 0) else G.backW + 8
		boxTitle.Size = UDim2.fromOffset(G.boxW - 2 * G.pad - rightW - hintW, FS(19) + 4)
		boxHint.Position = UDim2.new(1, -G.pad - G.backW - 8 - hintW, 0, P(12))
		boxHint.Size = UDim2.fromOffset(hintW, 16)
		homeBtn.Visible, sums.Visible = not home, home
		homeBtn.Text = if v.done then "DONE" else "BACK"
		RumbleArt.set(homeBtn, if v.done then "tabon" else "tab")
		popLine.Visible, popLine.Text = pop, v.title or ""
		popLine.Position = UDim2.fromOffset(G.pad, P(9) + FS(19) + 3)
		popLine.Size = UDim2.fromOffset(G.cw, 16)

		local key = v.name .. "|" .. v.content
		if key ~= tilesKey then
			forgetTiles()
			tilesKey = key
		end
		local cards = v.content == "cards" or v.content == "sell"
		chainFrame.Visible, tilesFrame.Visible = home, not home and not pop and not cards
		pickFrame.Visible, cardsFrame.Visible = pop, cards
		if home then
			drawChain(v.chain)
			paintGo(v.go)
			boxTitle.Size = UDim2.fromOffset(
				G.boxW - 2 * G.pad - (if sums.Visible then textW(sumDmg.Text .. sumHeal.Text, FS(14)) + 60 else 0),
				FS(19) + 4
			)
		elseif pop then
			drawPick(v, regs)
		elseif cards then
			drawCards(v, regs, sideRegs)
		else
			drawTiles(v, regs)
		end
	end

	local function draw(v: MenuView?, opt: Opt)
		view = v
		if v == nil then
			holder.Visible, team.Visible, sidePanel.Visible, hint.Visible = false, false, false, false
			unring(root)
			return
		end
		local keys = {}
		for _, t in v.tabs do
			table.insert(keys, t.key)
		end
		if table.concat(keys, " ") ~= table.concat(sideKeys, " ") then -- the side bar's buttons changed: lay them again
			sideKeys = keys
			lay()
		end
		if not holder.Visible and not calm() then -- the panels spring in as a turn's planning opens
			RumbleFx.slam(team, 0.9, 0.3)
			RumbleFx.slam(sidePanel, 0.86, 0.34)
			RumbleFx.slam(holder, 0.92, 0.3)
		end
		holder.Visible, team.Visible, sidePanel.Visible = true, true, true
		table.clear(current)
		table.clear(deltas)
		for _, list in { v.options, v.side or {}, v.team } do
			for _, o in list do
				if o.kind ~= "team" or o.off == nil then -- (a fallen animal's card is no option)
					current[o.id] = o.fn
				end
				deltas[o.id] = o.stam
			end
		end
		for _, t in v.tabs do
			current["tab:" .. t.key] = t.fn
			deltas["tab:" .. t.key] = t.stam
		end
		if v.prev then
			current.prev = v.prev
		end
		if v.next then
			current.next = v.next
		end
		current.home, current.go = v.home, v.go.fn
		if stale then
			forgetTiles()
			forgetHand()
			forgetSmalls()
			forgetMembers()
			stale = false
		end
		RumbleArt.off(prevBtn, v.prev == nil, 0.55)
		RumbleArt.off(nextBtn, v.next == nil, 0.55)
		whoName.Text = string.upper(v.name)
		fitName()
		placeHint(
			if v.content == "foe"
				then "Point at a box and its foe lights up · click to pick · Backspace back"
				elseif v.content == "cards" then "Point at a card to lift it · click to play it · Backspace back"
				else nil
		)
		paintStam(0)

		local regs: { Reg } = {}
		local sideRegs: { Reg } = {}
		drawTeam(v, regs)
		for _, t in v.tabs do
			paintTab(t, v.name)
			local p = tabs[t.key]
			if p then
				table.insert(regs, { id = "tab:" .. t.key, gui = p.b :: GuiObject, fn = t.fn })
			end
		end
		local boxRegs: { Reg } = {}
		drawBox(v, boxRegs, sideRegs)
		for _, r in regs do
			opt(r)
		end
		if v.prev then
			opt({ id = "prev", gui = prevBtn, fn = v.prev })
		end
		if v.next then
			opt({ id = "next", gui = nextBtn, fn = v.next })
		end
		for _, r in boxRegs do
			opt(r)
		end
		for _, r in sideRegs do
			opt(r)
		end
		if v.content == "home" then
			opt({ id = "go", gui = goBtn, fn = v.go.fn })
		else
			opt({ id = "home", gui = homeBtn, fn = v.home })
		end
	end

	local function point(id: string?, gui: GuiObject?)
		paintStam(if id then deltas[id :: string] or 0 else 0)
		if gui == nil then
			ring.Parent = nil
			return
		end
		local c = if id then hand[id :: string] else nil
		local r = UDim.new(0, 12)
		if c and gui == c.holder then
			r = UDim.new(0, 15 * c.holder.Size.X.Offset / 110)
		elseif gui == prevBtn or gui == nextBtn then
			r = UDim.new(0, 10)
		end
		whiteCorner.CornerRadius = r
		ringCorner.CornerRadius = UDim.new(0, r.Offset + 3)
		ring.Parent = gui
		ring.Visible = not Style.touch()
		if calm() then
			ringPulse:Cancel()
			whiteStroke.Transparency = 0
		elseif ringPulse.PlaybackState ~= Enum.PlaybackState.Playing then
			ringPulse:Play()
		end
		if c and focus ~= id then
			focus = id
			layHand()
			showInfo()
		elseif
			id
			and tiles[id :: string]
			and (tiles[id :: string].kind == "foe" or tiles[id :: string].kind == "ally")
		then
			if picked ~= id then
				picked = id
				liftBoxes()
			end
		end
	end

	local function layPanel()
		local w = if panelBoons then (if small then 580 else 680) else (if small then 560 else 640)
		local h = if panelHasCards then (if small then 310 else 390) else (if small then 200 else 240)
		-- `more` lines push the cards down; a panel with no cards has room for two before it grows
		local lh = if small then 20 else 24
		local extra = moreLines * lh
		local grow = if panelHasCards then extra else math.max(0, extra - 2 * lh)
		box.Size = UDim2.fromOffset(w, h + grow)
		panelMore.Visible, panelMore.TextSize = moreLines > 0, if small then 14 else 16
		panelMore.Position = UDim2.fromOffset(20, if small then 72 else 88)
		panelMore.Size = UDim2.new(1, -40, 0, extra)
		head.Position, head.Size = UDim2.fromOffset(0, 12), UDim2.new(1, 0, 0, if small then 34 else 46)
		title.TextSize = if small then 26 else 34
		title.Size = UDim2.fromOffset(0, if small then 32 else 44)
		panelLine.Position = UDim2.fromOffset(20, if small then 48 else 62)
		panelLine.Size, panelLine.TextSize = UDim2.new(1, -40, 0, 22), if small then 15 else 18
		offers.Visible = panelHasCards
		offers.Position = UDim2.fromOffset(12, (if small then 74 else 92) + grow)
		offers.Size = UDim2.new(1, -24, 0, if small then 160 else 222)
		buttons.AnchorPoint, buttons.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -14)
		buttons.Size = UDim2.new(1, -24, 0, 52)
		for _, fit in panelFits do
			fit()
		end
	end

	local function panel(v: Panel?, opt: Opt)
		unring(over)
		for _, g in panelBuilt do
			g:Destroy()
		end
		table.clear(panelBuilt)
		table.clear(panelFits)
		panelHasCards, panelBoons = false, false
		if v == nil then
			over.Visible = false
			return
		end
		over.Visible = true
		title.Text, panelLine.Text = v.title, v.line
		moreLines, panelMore.Text = if v.more then #v.more else 0, table.concat(v.more or {}, "\n")
		grade.Visible, grade.Text = v.chip ~= nil, v.chip or ""
		grade.BackgroundColor3 = v.chipColour or C.gold
		for k, o in v.options do
			local gui: GuiObject
			local id, fn = o.id, o.fn
			if o.gui then
				gui = o.gui :: GuiObject
			elseif o.kind == "offer" and o.card then
				panelHasCards = true
				local card = o.card
				local slot = frame(offers, `Offer{k}`, 2)
				slot.LayoutOrder = k
				table.insert(panelBuilt, slot)
				local g = RumbleCards.face(slot, card, {
					art = o.art,
					title = o.title,
					off = o.off,
					chosen = o.chosen,
					compact = small,
				})
				g.AnchorPoint = Vector2.new(0.5, 1)
				local hit = Instance.new("TextButton")
				hit.Name, hit.BackgroundTransparency, hit.Text, hit.Size, hit.ZIndex =
					"Hit", 1, "", UDim2.fromScale(1, 1), 20
				hit.Parent = g
				hit.Activated:Connect(function()
					Style.sound("press")
					on.point(id)
					task.spawn(fn)
				end)
				local chosenCard = o.chosen
				table.insert(panelFits, function()
					local size = RumbleCards.size(card, small)
					local lift = if chosenCard then 20 else 0
					slot.Size = UDim2.fromOffset(size.X, size.Y + 20)
					g.Size, g.Position = UDim2.fromOffset(size.X, size.Y), UDim2.new(0.5, 0, 1, -lift)
				end)
				gui = g
			else
				-- (a boon not chosen wears the plain tab)
				local art = if o.kind == "leave" or (o.kind == "boon" and not o.chosen) then "tab" else "tabon"
				local b = RumbleArt.button(buttons, o.text, function()
					on.point(id)
					fn()
				end, art, UDim2.fromOffset(200, 52), o.off ~= nil)
				b.LayoutOrder = k
				table.insert(panelBuilt, b)
				local kind = o.kind
				panelBoons = panelBoons or kind == "boon"
				table.insert(panelFits, function()
					local wide = if kind == "leave" then 150 else (if small then 170 else 210)
					if panelBoons then
						wide = if kind == "leave"
							then (if small then 100 else 120)
							elseif kind == "boon" then (if small then 130 else 150)
							else (if small then 150 else 180)
					end
					b.Size = UDim2.fromOffset(wide, if small then 44 else 52)
					b.TextSize = if kind == "boon" then (if small then 15 else 17) else (if small then 17 else 20)
				end)
				gui = b
			end
			opt({ id = id, gui = gui, fn = fn, side = o.side, slot = o.slot })
		end
		layPanel()
	end

	local function compact(phone: boolean, k: number, _w: number, h: number, r: number): number
		local was, wasW, wasH = small, G.boxW, G.ph
		small, kScale, H, room = phone, k, h, r
		root.Size, rootScale.Scale = UDim2.fromScale(1 / k, 1 / k), k
		local shown = holder.Visible
		lay()
		if phone ~= was or G.boxW ~= wasW or G.ph ~= wasH then -- the guis take the new sizes at the next draw
			stale = true
		end
		holder.Visible, team.Visible, sidePanel.Visible = shown, shown, shown
		layPanel()
		return (H / k - G.top + G.lift) * k
	end

	lay()
	layPanel()
	return {
		root = root,
		over = over,
		draw = draw,
		point = point,
		panel = panel,
		compact = compact,
		settle = settle,
	}
end

return RumbleMenu
