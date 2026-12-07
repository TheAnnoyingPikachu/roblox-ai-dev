--!strict
-- Rumble Turns' planning menu (STATION-258 and 263, decisions 0163 and 0164; SHANNON 2026-12-07: "a general menu
-- that youre going to start and end each turn on"). HOME, where every turn starts and every submenu's Back returns:
-- YOUR TEAM bottom left (the team's stamina pool, then a card an animal in team order: its portrait, name, health,
-- its attack, item and card; the selected one raised with a gold ring, a fallen one greyed "DOWN"; a tap selects),
-- and the command panel on its right (concept PBP1's side bar down its left: ATTACK, ITEMS, GUARD gold while on,
-- CARDS; then the selected animal's name between ‹ and ›, and the GO cluster: chips, "n presses · about s", the GO
-- coin, CHANGE PLAN; or the faded coin and what is left, or why the rules refuse the plan over CHANGE PLAN). A
-- submenu is the command box at the bottom (the team and command panels hide): its header tab names the animal and
-- the submenu with a dot per standing animal, a big ‹ and › beside it switch the animal, its content is the 2x2
-- block of moves, the item tiles, a foe or ally picker, or the card fan with its right column and small options (NO
-- CARD, SELL A CARD / UNSELL, sell mode's BACK), and under it BACK (gold DONE once every animal is planned). The keys
-- hint sits over the team panel (top left in a submenu). Everything is in board px inside one scaled frame. Gold
-- means chosen; the cursor is a white and ink ring. It only builds, restyles and moves: HudRumble decides every
-- option and what it does.
--
-- API:
--   RumbleMenu.new(layer, on): Menu    on.nav(k) a key; on.point(id) the cursor onto option `id` (no sound)
--   menu.root          the scaled frame (k design units a board px); HudRumble sets Visible = planning
--   menu.over          the full-size Frame of the won/lost panel (design units)
--   menu.draw(v?, opt) builds or restyles the view and registers each option through opt(reg), in this order: HOME's
--                      standing team cards ("team:<slot>"), the side bar ("tab:<key>"), ‹ ("prev"), › ("next"), GO
--                      ("go"), CHANGE PLAN ("change", when ready); a submenu's content options, v.side, ‹, › and
--                      BACK ("home"). Guis persist by id (a tile while the animal and content stay, a fan card while
--                      it is listed, a team card while its animal does), so a reg's gui is the same Instance across
--                      draws; a click runs on.point(id), then the latest draw's fn of that id. nil hides it all but
--                      the won panel (the UNLEASH screen).
--   menu.point(id?, gui?)  the cursor ring into `gui`; a card's id raises it in the fan, a foe's or ally's turns the
--                      picker's page
--   menu.panel(v?, opt)    the won/lost panel: title, line, chip, then its options (offer cards, next / again, leave)
--                      registered with their own ids ("offer:<cardId>", "panel:next", ...); nil hides it
--   menu.compact(phone, k, W, H)   the layout: the phone's or the desk's, k board px a design unit, the root W x H
--   menu.settle()      ends every running layout tween (fan, box height, slide, coin rise, a team card's raise) at
--                      its goal, so a key's RumbleMenu.near measures the final layout
--   RumbleMenu.near(list, from, k, marks)   the option a direction key lands on: along a row ("fan", "foes",
--                      "allies") by order, else the nearest rect that way (sideways distance weighed 3 times), entering a
--                      row on its remembered member
--   RumbleMenu.time(reach)   the presses RumbleRules.reach counts and about how many seconds they take (a fired
--                      card's film on top): the GO line's numbers and YOUR CHAIN's
--
-- Option kinds: team (HOME's cards); move, item, noitem (tiles); foe, ally (the picker's pages); card (the fan);
-- small (the right column); offer, next, again, leave (the won panel). `off` greys an option (its fn says why: a
-- click still runs it; a team card's "DOWN" is no option at all), `chosen` turns it gold with a tick that pops (a
-- team card: raised and ringed).

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RumbleRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RumbleRules"))
local Style = require(script.Parent:WaitForChild("Style"))
local RumbleCards = require(script.Parent:WaitForChild("RumbleCards"))
local RumbleArt = require(script.Parent:WaitForChild("RumbleArt"))
local RumbleFx = require(script.Parent:WaitForChild("RumbleFx"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))

local C, N = Style.C, Style.N
local WHITE = Color3.new(1, 1, 1)
local DOT_OFF = Color3.fromRGB(233, 214, 174)
local GREY = Color3.fromRGB(180, 180, 180) -- the board's grayscale GO coin
local CENTRE_X, CENTRE_Y = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
local QUICK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SLIDE = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local RISE = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local PULSE = TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
-- How long a press of each kind takes in a turn, and a fired card's film on top (the GO line's "about n s")
local SECONDS = { tap = 1.2, dir = 1.2, stop = 1.4, combo = 1.9, mash = 2.3 } :: { [string]: number }
local FILM = 0.8
local SIDE = { "moves", "items", "guard", "cards" } -- HOME's side bar, top to bottom (ATTACK opens "moves")
local DIRS = {
	left = Vector2.new(-1, 0),
	right = Vector2.new(1, 0),
	up = Vector2.new(0, -1),
	down = Vector2.new(0, 1),
} :: { [string]: Vector2 }

-- A line of a team card: its icon (a RumbleArt.ICON or Style icon key), words, and a stamina change ("−4", "+1").
export type Line = { icon: string?, text: string, colour: Color3?, faint: boolean?, cost: string? }
export type Option = {
	id: string, -- stable across draws (HudRumble's ids: "move:3", "card:12", "team:2"...)
	kind: string, -- "team" | "move" | "item" | "noitem" | "foe" | "ally" | "card" | "small" | won panel's
	text: string,
	fn: () -> (),
	sub: string?, -- item about, "No item"'s words, plaque line, small option's second line
	tag: string?, -- item "×1 left"; plaque "CARD"
	colour: Color3?, -- a move's suit colour
	boxes: number?, -- a move's weight
	extra: number?, -- a move card's extra presses on this move
	press: string?, -- "tap" | "stop" | "combo" | "mash"
	hits: string?, -- "one" | "all" | "heal"
	pill: string?, -- a move's "ONE FOE" / "→ SHADOW ARCHER"; an item's "→ LION" (in place of `tag`)
	stat: string?, -- "86 dmg" / "43 each" / "+97 hp"
	icon: string?, -- a RumbleArt.ICON key (item tiles, small options)
	side: number?,
	slot: number?,
	hp: { number }?,
	rank: string?,
	art: string?,
	rainbow: boolean?,
	card: any?,
	title: string?,
	sell: number?,
	warn: string?,
	on: string?,
	line: string?, -- a card's right-column line
	lines: { Line }?, -- a team card's: its attack, item and card
	off: string?,
	chosen: boolean?,
	gui: GuiObject?,
}
export type Tab = {
	key: string,
	text: string,
	icon: string,
	sub: string?,
	open: boolean,
	done: boolean,
	off: boolean?,
	fn: () -> (),
}
export type Go = {
	ready: boolean,
	left: number,
	why: string?,
	reach: any?,
	chips: { string },
	fn: () -> (),
	change: () -> (),
}
export type MenuView = {
	head: string, -- a submenu's header tab ("SUN LION · ATTACK"); on HOME the selected animal's name
	dots: { { planned: boolean, current: boolean } },
	content: string, -- "home" | "moves" | "items" | "cards" | "sell" | "foe" | "ally"
	tabs: { Tab }, -- HOME's side bar, by key: moves (ATTACK), items, guard, cards
	team: { Option }, -- HOME's team cards, in team order
	stamina: string, -- the team panel's "6 / 10"
	title: string?,
	options: { Option },
	side: { Option }?,
	prev: (() -> ())?,
	next: (() -> ())?,
	home: () -> (), -- a submenu's BACK
	done: boolean, -- every standing animal planned: BACK reads DONE in gold
	go: Go,
	slide: number,
}
export type Panel = { title: string, line: string, chip: string?, options: { Option } }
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
	compact: (phone: boolean, k: number, W: number, H: number) -> (),
	settle: () -> (),
}

-- The numbers (board px), desk and phone (the phone's are the board's x0.74, with 44 for anything tapped): the box
-- (`tabH` its BACK row, `chev` the big ‹ › beside it), then HOME's two panels (`panelH` tall; `cmdW` the command
-- panel at most, `barW` its side bar of `sideH` buttons).
type Lay = {
	tabH: number,
	backW: number,
	pad: number,
	head: number,
	gap: number,
	short: number,
	tall: number,
	headW: number,
	headH: number,
	headUp: number,
	headText: number,
	dot: number,
	dotGap: number,
	headGap: number,
	chev: number,
	cx: number,
	tileGap: number,
	panelH: number,
	edge: number,
	cmdW: number,
	barW: number,
	sideH: number,
	sideGap: number,
}
local DESK: Lay = {
	tabH = 48,
	backW = 180,
	pad = 14,
	head = 26,
	gap = 12,
	short = 164,
	tall = 226,
	headW = 340,
	headH = 44,
	headUp = 20,
	headText = 19,
	dot = 14,
	dotGap = 9,
	headGap = 14,
	chev = 60,
	cx = 18,
	tileGap = 12,
	panelH = 270,
	edge = 16,
	cmdW = 440,
	barW = 150,
	sideH = 48,
	sideGap = 8,
}
local PHONE: Lay = {
	tabH = 44,
	backW = 150,
	pad = 10,
	head = 19,
	gap = 9,
	short = 116,
	tall = 170,
	headW = 252,
	headH = 33,
	headUp = 15,
	headText = 14,
	dot = 10,
	dotGap = 7,
	headGap = 10,
	chev = 44,
	cx = 13,
	tileGap = 8,
	panelH = 212,
	edge = 6,
	cmdW = 300,
	barW = 100,
	sideH = 44,
	sideGap = 4,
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

local function centred(parent: Instance, gap: number, horizontal: boolean?): UIListLayout
	local l = Style.list(parent, gap, horizontal)
	l.HorizontalAlignment, l.VerticalAlignment = CENTRE_X, CENTRE_Y
	return l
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

-- A rounded pill as wide as its icon and words (a move's hit pill, an item's uses): words cut short past `most`.
local function pill(parent: Instance, h: number, most: number, z: number): (Frame, TextLabel)
	local f = Instance.new("Frame")
	f.Name, f.BorderSizePixel, f.ZIndex = "Pill", 0, z
	f.AutomaticSize, f.Size, f.AnchorPoint = Enum.AutomaticSize.X, UDim2.fromOffset(0, h), Vector2.new(1, 0)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = f
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 7), UDim.new(0, 8)
	pad.Parent = f
	Style.list(f, 3, true).VerticalAlignment = CENTRE_Y
	local l = label(f, "", 12, C.sand, true)
	l.LayoutOrder, l.ZIndex, l.TextTruncate = 2, z, Enum.TextTruncate.AtEnd
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(math.max(20, most), h)
	cap.Parent = l
	f.Parent = parent
	return f, l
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
		local shown = img
		if shown then
			shown.Size = UDim2.fromOffset(size, size)
		end
		return shown
	end
end

-- An icon greyed with its option (RumbleArt.off fades only the art): the picture, and its fallback while that shows.
local function dim(i: ImageLabel, t: number)
	i.ImageTransparency = t
	local edge = i:FindFirstChildOfClass("UIStroke")
	if edge and edge.Enabled then
		i.BackgroundTransparency, edge.Transparency = t, t
	end
end

-- A press box: an edge (ink, or gold for a card's extra) round its fill, and the board's shade along its bottom.
local function pressBox(parent: Instance, size: number, fill: Color3, rim: Color3, order: number)
	local r = math.max(3, size / 4)
	local edge = Style.frame(parent, UDim2.fromOffset(size, size), rim)
	edge.LayoutOrder, edge.ZIndex = order, 1
	Style.round(edge, r)
	local f = Style.frame(edge, UDim2.new(1, -4, 1, -4), fill)
	f.Position, f.ClipsDescendants, f.ZIndex = UDim2.fromOffset(2, 2), true, 1
	Style.round(f, math.max(1, r - 2))
	local shade = Style.frame(f, UDim2.new(1, 0, 0, 3), C.ink)
	shade.AnchorPoint, shade.Position, shade.BackgroundTransparency = Vector2.new(0, 1), UDim2.fromScale(0, 1), 0.82
end

local function isSignedNumber(s: string?): boolean
	return s ~= nil and (string.match(s, "^[%+%-]%d+$") ~= nil or string.match(s, "^−%d+$") ~= nil)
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
	-- 1. left/right inside a row steps by list order; a wrapping row wraps; a fan end falls through to 2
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
type LineParts = {
	row: Frame,
	icon: (key: string?) -> ImageLabel?,
	text: TextLabel,
	cap: UISizeConstraint,
	cost: TextLabel,
	bolt: ImageLabel,
}
type Member = {
	b: TextButton,
	key: string,
	name: TextLabel,
	fill: Frame,
	hp: TextLabel,
	lines: { LineParts },
	ring: Frame,
	down: TextLabel,
}
type FanCard = { holder: Frame, scale: UIScale, face: Frame?, key: string }
type TabParts = {
	b: TextButton,
	row: Frame,
	icon: ImageLabel,
	word: TextLabel,
	sub: TextLabel,
	tick: Frame,
}
type SmallOpt = {
	b: TextButton,
	top: Frame,
	word: TextLabel,
	low: Frame,
	sub: TextLabel,
	subIcon: ImageLabel,
	icon: (key: string?) -> ImageLabel?,
}
type Dot = { slot: Frame, inner: Frame, white: Frame, ink: Frame }
type Move = { tween: Tween, goals: { [string]: any } }

function RumbleMenu.new(layer: Frame, on: { nav: (k: string) -> (), point: (id: string) -> () }): Menu
	local small = false
	local kScale, W, H = 1, 1280, 720
	local bw = 720 -- the box's width
	local colW = 164 -- the GO column's (the command panel right of its side bar)
	local stale = false -- the layout changed under the built guis: rebuild them at the next draw
	local view: MenuView? = nil
	local current: { [string]: () -> () } = {} -- the latest draw's fn of each id (persisted guis call through it)
	local tiles: { [string]: Tile } = {}
	local tilesKey = ""
	local cards: { [string]: FanCard } = {}
	local cardOrder: { string } = {}
	local cardOpts: { [string]: Option } = {}
	local smalls: { [string]: SmallOpt } = {}
	local members: { [string]: Member } = {} -- HOME's team cards by id
	local chosen: { [string]: boolean } = {} -- head .. id: what the last draw of that animal showed
	local planned: { [number]: boolean } = {} -- a header dot's last state, by its place among the standing
	local ready = false
	local focus: string? = nil -- the fan's raised card
	local page: string? = nil -- the picker's page
	local pageIds: { string } = {}
	local moving: { [Instance]: Move } = {}
	local pulse: Tween? = nil

	local function L(): Lay
		return if small then PHONE else DESK
	end
	local function cw(): number
		return bw - 2 * L().cx
	end
	local function tileSize(): (number, number)
		local l = L()
		return (cw() - l.tileGap) / 2, (l.short - l.tileGap) / 2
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

	-- the keys hint
	local hint = Style.small(root, "", 12, C.sand, UDim2.fromOffset(200, 58))
	hint.Name, hint.BackgroundColor3, hint.BackgroundTransparency, hint.ZIndex = "Keys", C.ink, 0.28, 1
	hint.TextXAlignment, hint.TextYAlignment, hint.LineHeight =
		Enum.TextXAlignment.Center, Enum.TextYAlignment.Center, 14 / 12
	hint.Visible = false
	Style.round(hint, 14)

	-- the command box: one holder anchored at its bottom-left, so only its height tweens and its bottom stays put
	local holder = frame(root, "Box", 2)
	holder.AnchorPoint, holder.Visible = Vector2.new(0, 1), false
	RumbleArt.piece(holder, "panel")
	local header = frame(holder, "Header", 3)
	header.AnchorPoint = Vector2.new(0.5, 0)
	RumbleArt.piece(header, "tab")
	local headRow = frame(header, "Row", 1)
	headRow.Size = UDim2.fromScale(1, 1)
	local headList = centred(headRow, 14, true)
	local headWords = label(headRow, "", 19, C.ink)
	headWords.LayoutOrder = 1
	local dotRow = strip(headRow, 9, 20, 1)
	dotRow.LayoutOrder = 2
	local dots: { Dot } = {}
	local content = frame(holder, "Content", 4) -- over the header: a chosen top tile's tick is never cut
	-- hung from the box's bottom, as the tabs are: while the box grows for YOUR CARDS the fan never covers them
	content.AnchorPoint = Vector2.new(0, 1)
	local tilesFrame = frame(content, "Tiles", 1)
	tilesFrame.Size = UDim2.fromScale(1, 1)

	-- the foe or ally picker: the page under the cursor in a recessed slot, chevrons and dots that only point
	local plaque = frame(content, "Plaque", 1)
	plaque.Size, plaque.Visible = UDim2.fromScale(1, 1), false
	local plaqueTitle = Style.text(plaque, "", 15, C.ink, UDim2.new(1, 0, 0, 22))
	plaqueTitle.TextXAlignment, plaqueTitle.TextWrapped, plaqueTitle.ZIndex = Enum.TextXAlignment.Center, false, 2
	plaqueTitle.TextTruncate = Enum.TextTruncate.AtEnd
	local function turn(by: number)
		local n = #pageIds
		if n > 0 then
			local at = table.find(pageIds, page or "") or 1
			on.point(pageIds[(at - 1 + by) % n + 1])
		end
	end
	local plaqueL = RumbleArt.chevron(plaque, "left", UDim2.fromOffset(48, 48), function()
		turn(-1)
	end)
	local plaqueR = RumbleArt.chevron(plaque, "right", UDim2.fromOffset(48, 48), function()
		turn(1)
	end)
	local plaqueSlot = RumbleArt.slot(plaque, UDim2.new())
	plaqueSlot.Name = "Slot"
	local plaqueDots = frame(plaque, "Dots", 2)
	centred(plaqueDots, 6, true)
	local plaqueCount = label(plaqueDots, "", 12, C.muted, true)
	plaqueCount.LayoutOrder = 999

	-- the cards: the fan on the left, the right column (what the raised card does, the small options)
	local cardsFrame = frame(content, "Cards", 1)
	cardsFrame.Size, cardsFrame.Visible = UDim2.fromScale(1, 1), false
	local fan = frame(cardsFrame, "Fan", 1)
	local side = frame(cardsFrame, "Side", 1)
	local info = frame(side, "Info", 1)
	Style.list(info, 3)
	local sellHead = Style.text(info, "SELL MODE", 18, C.gold, UDim2.new(1, 0, 0, 22))
	sellHead.LayoutOrder, sellHead.TextWrapped, sellHead.ZIndex = 0, false, 2
	Style.stroke(sellHead, C.ink, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	local infoName = Style.text(info, "", 17, C.ink)
	infoName.LayoutOrder, infoName.ZIndex = 1, 2
	local infoNameBox = frame(info, "NameBox", 2) -- the phone's one line, shrinking to fit
	infoNameBox.LayoutOrder, infoNameBox.Size = 1, UDim2.new(1, 0, 0, 16)
	local infoNamePhone = RumbleCards.text(infoNameBox, "", 14, C.ink)
	infoNamePhone.Size, infoNamePhone.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Left
	local infoStats = strip(info, 3, 16, 2)
	infoStats.LayoutOrder = 2
	local infoLine = Style.small(info, "", 13, C.ink)
	infoLine.LayoutOrder, infoLine.ZIndex = 3, 2

	-- BACK under the block (DONE in gold once the plan is whole), anchored to the box's bottom
	local homeBtn = RumbleArt.button(holder, "BACK", click("home"), "tab", UDim2.fromOffset(180, 48))
	homeBtn.Name, homeBtn.ZIndex, homeBtn.AnchorPoint = "Back", 3, Vector2.new(0.5, 1)

	-- YOUR TEAM (HOME): its header and stamina pool, then a card an animal
	local teamPanel = RumbleArt.panel(root, UDim2.fromOffset(590, 260))
	teamPanel.Name, teamPanel.Visible = "Team", false
	local teamHead = label(teamPanel, "YOUR TEAM", 20, C.ink)
	local teamStam = strip(teamPanel, 4, 24, 2)
	teamStam.AnchorPoint = Vector2.new(1, 0)
	local teamBolt = RumbleArt.icon(teamStam, "stamina", 20)
	teamBolt.LayoutOrder, teamBolt.ZIndex = 1, 2
	local teamPool = label(teamStam, "", 18, C.ink)
	teamPool.LayoutOrder = 2
	local teamCards = frame(teamPanel, "Cards", 1)

	-- the command panel (HOME): concept PBP1's side bar down its left, the animal's name between ‹ and ›, GO
	local cmd = RumbleArt.panel(root, UDim2.fromOffset(440, 260))
	cmd.Name, cmd.Visible = "Command", false
	local bar = Style.frame(cmd, UDim2.new(), C.cardHi)
	bar.Name, bar.ZIndex = "SideBar", 1
	Style.round(bar, 14)
	Style.stroke(bar, C.ink, 2)
	local tabs: { [string]: TabParts } = {}
	for _, key in SIDE do
		local b = RumbleArt.button(bar, "", click("tab:" .. key), "tab", UDim2.fromOffset(126, 48))
		b.Name, b.ZIndex = `Side_{key}`, 2
		local col = frame(b, "Words", 2)
		col.Size = UDim2.new(1, 0, 1, -3) -- above the art's bottom lip
		centred(col, 0).HorizontalAlignment = Enum.HorizontalAlignment.Left
		local inset = Instance.new("UIPadding")
		inset.PaddingLeft, inset.Parent = UDim.new(0, 8), col
		local row = strip(col, 6, 26, 2)
		row.LayoutOrder = 1
		local icon: ImageLabel = if key == "guard" then Style.icon(row, "shield", 26) else RumbleArt.icon(row, key, 26)
		icon.LayoutOrder, icon.ZIndex = 1, 2
		local word = label(row, "", 17, C.ink)
		word.LayoutOrder = 2
		local sub = Style.small(col, "", 12, C.muted, UDim2.new(1, -16, 0, 14))
		sub.LayoutOrder, sub.ZIndex, sub.TextWrapped = 2, 2, false
		sub.TextXAlignment, sub.TextTruncate = Enum.TextXAlignment.Left, Enum.TextTruncate.AtEnd
		local tick = RumbleArt.tick(b, 24)
		tick.Name, tick.AnchorPoint, tick.ZIndex, tick.Visible = "Tick", Vector2.new(0.5, 0.5), 3, false
		tabs[key] = { b = b, row = row, icon = icon, word = word, sub = sub, tick = tick }
	end
	local cmdName = Style.text(cmd, "", 20, C.ink, UDim2.new())
	cmdName.TextXAlignment, cmdName.TextWrapped, cmdName.ZIndex = Enum.TextXAlignment.Center, false, 2
	cmdName.TextTruncate = Enum.TextTruncate.AtEnd
	-- ‹ › switch the animal: by the name on HOME, big beside the box in a submenu (placeChevrons moves them)
	local prevBtn = RumbleArt.chevron(cmd, "left", UDim2.fromOffset(44, 44), click("prev"))
	local nextBtn = RumbleArt.chevron(cmd, "right", UDim2.fromOffset(44, 44), click("next"))
	for _, c in { prevBtn, nextBtn } do
		c.ZIndex = 3
	end

	-- the GO cluster in the command panel: a bottom-anchored column, its parts stacked upward
	local goCol = frame(cmd, "GoCluster", 5)
	goCol.AnchorPoint = Vector2.new(0, 1)
	local goList = centred(goCol, 6)
	goList.VerticalAlignment = Enum.VerticalAlignment.Bottom
	local chipRow = frame(goCol, "Chips", 1)
	chipRow.AutomaticSize, chipRow.LayoutOrder = Enum.AutomaticSize.Y, 1
	local chipList = Style.list(chipRow, 4, true, true)
	chipList.HorizontalAlignment = CENTRE_X
	local goLine = Style.small(goCol, "", 13, C.sand, UDim2.fromOffset(164, 30))
	goLine.Name, goLine.LayoutOrder, goLine.ZIndex = "Line", 2, 1
	goLine.BackgroundColor3, goLine.BackgroundTransparency = C.ink, 0.22
	goLine.TextXAlignment, goLine.TextWrapped = Enum.TextXAlignment.Center, false
	Style.round(goLine, 15)
	local coinSlot = frame(goCol, "CoinSlot", 1)
	coinSlot.LayoutOrder = 3
	local coinHolder = frame(coinSlot, "Coin", 1) -- the rise and the pulse go here, never on the button
	coinHolder.AnchorPoint, coinHolder.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(1, 1)
	coinHolder.Position = UDim2.fromScale(0.5, 0.5)
	local coinScale = Instance.new("UIScale")
	coinScale.Parent = coinHolder
	local glow = Instance.new("ImageLabel")
	glow.Name, glow.BackgroundTransparency, glow.Image = "Glow", 1, RumbleFx.TEX.glow
	glow.ImageColor3, glow.ImageTransparency, glow.ZIndex = C.gold, 0.35, 0
	glow.AnchorPoint, glow.Position, glow.Size =
		Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1.6, 1.6)
	glow.Parent = coinHolder
	local coin = RumbleArt.goCoin(coinHolder, click("go"), true)
	coin.ZIndex = 1
	local coinArt = coin:FindFirstChild("Art") :: ImageLabel
	Style.radius(coin, 999)
	local changeSlot = frame(goCol, "ChangeSlot", 1)
	changeSlot.LayoutOrder, changeSlot.Visible = 5, false
	local change = RumbleArt.button(changeSlot, "", click("change"), "tab", UDim2.fromOffset(156, 40))
	change.Name, change.AnchorPoint, change.Position = "ChangePlan", Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1)
	local changeRow = strip(change, 4, 20, 2)
	changeRow.AnchorPoint, changeRow.Position = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, -2)
	local changeIcon = RumbleArt.icon(changeRow, "change", 20)
	changeIcon.LayoutOrder, changeIcon.ZIndex = 1, 2
	local changeWord = label(changeRow, "CHANGE PLAN", 14, C.ink)
	changeWord.LayoutOrder = 2
	local waitPill = Style.small(goCol, "", 12, C.sand, UDim2.fromOffset(164, 28))
	waitPill.Name, waitPill.LayoutOrder, waitPill.ZIndex = "Left", 4, 1 -- (over CHANGE PLAN when the rules refuse)
	waitPill.AutomaticSize, waitPill.TextXAlignment = Enum.AutomaticSize.Y, Enum.TextXAlignment.Center
	Style.round(waitPill, 14)
	local waitPad = Instance.new("UIPadding")
	waitPad.PaddingLeft, waitPad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	waitPad.PaddingTop, waitPad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4)
	waitPad.Parent = waitPill

	-- the won/lost panel (design units, over everything)
	local over = frame(layer, "RumbleOver", 10)
	over.Size, over.Visible = UDim2.fromScale(1, 1), false
	local box = RumbleArt.panel(over, UDim2.fromOffset(640, 380))
	box.AnchorPoint, box.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local head = frame(box, "Head", 2)
	centred(head, 12, true)
	local title = Style.text(head, "", 34, C.ink, UDim2.fromOffset(0, 44))
	title.AutomaticSize, title.TextWrapped, title.LayoutOrder, title.ZIndex = Enum.AutomaticSize.X, false, 1, 2
	local grade = Style.chip(head, "", C.gold)
	grade.LayoutOrder, grade.ZIndex = 2, 2
	local line = Style.text(box, "", 18, C.muted, UDim2.new())
	line.TextXAlignment, line.ZIndex = Enum.TextXAlignment.Center, 2
	local offers = frame(box, "Offers", 2)
	centred(offers, 12, true).VerticalAlignment = Enum.VerticalAlignment.Bottom
	local buttons = frame(box, "Buttons", 2)
	centred(buttons, 14, true)
	local panelBuilt: { Instance } = {}
	local panelFits: { () -> () } = {}
	local panelHasCards = false

	-- The box's height for a content.
	local function boxH(contentName: string?): number
		local l = L()
		local tall = contentName == "cards" or contentName == "sell"
		return l.head + (if tall then l.tall else l.short) + l.gap + l.tabH + l.pad
	end

	-- ‹ and › go by the name on HOME and beside the box in a submenu, level with its content (at its height now).
	local function placeChevrons()
		local l = L()
		local v = view
		local home = v == nil or v.content == "home"
		local c = if home then 44 else l.chev
		local ch = if v and (v.content == "cards" or v.content == "sell") then l.tall else l.short
		for i, b in { prevBtn, nextBtn } do
			b.Parent, b.Size = if home then cmd else holder, UDim2.fromOffset(c, c)
			b.AnchorPoint = if home then Vector2.zero else Vector2.new(0, 0.5)
			if home then
				local rx = l.edge + l.barW + l.edge
				b.Position = UDim2.fromOffset(if i == 1 then rx else cmd.Size.X.Offset - l.edge - 6 - c, l.edge + 4)
			else
				local y = -(l.gap + l.tabH + l.pad + ch / 2)
				b.Position = UDim2.new(0, if i == 1 then -c - 6 else bw + 6, 1, y)
			end
		end
	end

	-- Everything that follows the layout (not the view): the box's place and parts, the picker, the cards' areas,
	-- HOME's panels, the side bar and the GO column.
	local function lay()
		local l = L()
		local F, Fh = W / kScale, H / kScale
		-- the room left of the meter's RUMBLE! button (desk W-266, phone W-170, design units: it hangs left of the
		-- meter's column at the height of these panels and the box), 24 or 16 clear of it
		local gR = if small then W - 186 else (W - 290) / kScale
		local x, bottom
		if small then -- that width, the ‹ › inside it
			x, bottom = 8 + l.chev + 6, H - 6
			bw = math.max(360, gR - x - l.chev - 6)
		else -- centred in that room, the ‹ › inside it
			bw = math.min(720, gR - 2 * (l.chev + 12))
			x, bottom = math.max(l.chev + 12, math.min(F / 2, gR / 2) - bw / 2), Fh - 12
		end
		holder.Position = UDim2.fromOffset(x, bottom)
		local m = moving[holder]
		if m then
			m.tween:Cancel()
			moving[holder] = nil
		end
		local view_ = view
		holder.Size = UDim2.fromOffset(bw, boxH(if view_ then view_.content else nil))
		header.Size, header.Position = UDim2.fromOffset(l.headW, l.headH), UDim2.new(0.5, 0, 0, -l.headUp)
		headRow.Position = UDim2.fromOffset(0, -2)
		headList.Padding = UDim.new(0, l.headGap)
		headWords.TextSize, headWords.Size = l.headText, UDim2.fromOffset(0, l.headText + 4)
		dotRow.Size = UDim2.fromOffset(0, l.dot + 8)
		local dotList = dotRow:FindFirstChildOfClass("UIListLayout") :: UIListLayout
		dotList.Padding = UDim.new(0, l.dotGap)
		for _, d in dots do
			d.slot.Size = UDim2.fromOffset(l.dot, l.dot)
		end
		content.Position = UDim2.new(0, l.cx, 1, -(l.gap + l.tabH + l.pad))
		homeBtn.Size, homeBtn.Position = UDim2.fromOffset(l.backW, l.tabH), UDim2.new(0.5, 0, 1, -l.pad)
		homeBtn.TextSize = if small then 16 else 18

		-- HOME: YOUR TEAM and the command panel side by side along the bottom, clear of the meter
		local ph, e = l.panelH, l.edge
		local top = (if small then H - 6 else Fh - 16) - ph
		-- (a desk's 1280-wide board leaves 962 for the two: the command panel gives way first, down to 340)
		local cmdW = if small then l.cmdW else math.clamp(math.floor((gR - 28) * 0.42), 340, l.cmdW)
		local teamW = if small then gR - 8 - 6 - cmdW else math.min(590, gR - 16 - 12 - cmdW)
		teamPanel.Position, teamPanel.Size = UDim2.fromOffset(if small then 8 else 16, top), UDim2.fromOffset(teamW, ph)
		cmd.Position = UDim2.fromOffset(teamPanel.Position.X.Offset + teamW + (if small then 6 else 12), top)
		cmd.Size = UDim2.fromOffset(cmdW, ph)
		teamHead.TextSize, teamHead.Size = if small then 15 else 20, UDim2.fromOffset(0, if small then 19 else 24)
		teamHead.Position = UDim2.fromOffset(if small then 10 else 18, if small then 6 else 10)
		teamStam.Position = UDim2.new(1, if small then -10 else -18, 0, if small then 4 else 10)
		teamBolt.Size = if small then UDim2.fromOffset(16, 16) else UDim2.fromOffset(20, 20)
		teamPool.TextSize, teamPool.Size = if small then 14 else 18, UDim2.fromOffset(0, if small then 18 else 22)
		local cy = if small then 28 else 42
		teamCards.Position = UDim2.fromOffset(if small then 8 else 12, cy)
		teamCards.Size = UDim2.fromOffset(teamW - 2 * (if small then 8 else 12), ph - cy - (if small then 8 else 12))
		bar.Position, bar.Size = UDim2.fromOffset(e + 2, e + 2), UDim2.new(0, l.barW, 1, -2 * e - 4)
		local bp = if small then 6 else 10
		for i, key in SIDE do
			local t = tabs[key]
			t.b.Size = UDim2.fromOffset(l.barW - 2 * bp, l.sideH)
			t.b.Position = UDim2.fromOffset(bp, bp + (i - 1) * (l.sideH + l.sideGap))
			local s = if small then 18 else 22
			t.tick.Size = UDim2.fromOffset(s, s)
			t.tick.Position = UDim2.new(1, -5, 0, 4)
		end
		local rx = e + l.barW + e
		colW = cmdW - rx - e - 4
		cmdName.Position, cmdName.Size = UDim2.fromOffset(rx + 48, e + 4), UDim2.fromOffset(colW - 96, 44)
		placeChevrons()

		local w = cw()
		local h = l.short
		plaqueTitle.Size, plaqueTitle.TextSize = UDim2.new(1, 0, 0, if small then 16 else 22), if small then 12 else 15
		local pc = if small then 44 else 48 -- the touch rule on a phone
		plaqueL.Size, plaqueR.Size = UDim2.fromOffset(pc, pc), UDim2.fromOffset(pc, pc)
		plaqueL.Position = UDim2.fromOffset(0, if small then 36 else 61)
		plaqueR.Position = UDim2.fromOffset(w - pc, if small then 36 else 61)
		if small then
			plaqueSlot.Position, plaqueSlot.Size = UDim2.fromOffset(48, 18), UDim2.fromOffset(w - 96, 82)
			plaqueDots.Position, plaqueDots.Size = UDim2.fromOffset(0, 102), UDim2.fromOffset(w, 14)
		else
			plaqueSlot.Position, plaqueSlot.Size = UDim2.fromOffset(58, 26), UDim2.fromOffset(w - 116, h - 46)
			plaqueDots.Position, plaqueDots.Size = UDim2.fromOffset(0, h - 16), UDim2.fromOffset(w, 16)
		end

		local tall = l.tall
		if small then
			fan.Size, side.Position, side.Size =
				UDim2.fromOffset(w - 124, tall), UDim2.fromOffset(w - 120, 0), UDim2.fromOffset(120, tall)
			info.Size = UDim2.fromOffset(120, 72)
		else
			fan.Size, side.Position, side.Size =
				UDim2.fromOffset(w - 178, tall), UDim2.fromOffset(w - 162, 0), UDim2.fromOffset(162, tall)
			info.Size = UDim2.fromOffset(162, 118)
		end
		sellHead.TextSize, sellHead.Size = if small then 14 else 18, UDim2.new(1, 0, 0, if small then 18 else 22)
		infoName.TextSize = 17
		infoLine.TextSize = if small then 12 else 13

		goLine.Size, goLine.TextSize =
			UDim2.fromOffset(math.min(colW, 220), if small then 24 else 28), if small then 12 else 13
		waitPill.Size = UDim2.fromOffset(colW, if small then 26 else 28)
		chipRow.Size = UDim2.fromOffset(colW, 0)
		goCol.Position = UDim2.fromOffset(rx, ph - e - 2)
		goCol.Size = UDim2.fromOffset(colW, ph - 2 * e - 52)
		change.Size = if small then UDim2.fromOffset(128, 44) else UDim2.fromOffset(156, 40)
		changeSlot.Size = UDim2.fromOffset(colW, if small then 44 else 40)
		changeIcon.Size = if small then UDim2.fromOffset(14, 14) else UDim2.fromOffset(20, 20)
		changeWord.TextSize, changeWord.Size = if small then 12 else 14, UDim2.fromOffset(0, if small then 16 else 18)
		local changeList = changeRow:FindFirstChildOfClass("UIListLayout") :: UIListLayout
		changeList.Padding = UDim.new(0, if small then 2 else 4)
		goList.Padding = UDim.new(0, if small then 3 else 4)
	end

	-- The keys hint (desk, not on touch): over the team panel on HOME, over the box's right end in a submenu.
	local function placeHint()
		local v = view
		local show = v ~= nil and not small and not Style.touch()
		hint.Visible = show
		if not show then
			return
		end
		local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		hint.Text = if pad
			then "D-pad move · A picks · B back\nLB / RB: the next animal"
			else "Arrows move · Enter picks · Backspace back\nQ / E or the side arrows: the next animal"
		hint.Size = UDim2.fromOffset(300, 42)
		local shown = (v :: MenuView).content
		-- in a submenu, over the box's right end, clear of its header tab (the HUD's own pills are top left)
		hint.Position = if shown == "home"
			then UDim2.fromOffset(16, teamPanel.Position.Y.Offset - 8 - 42)
			else UDim2.fromOffset(
				holder.Position.X.Offset + bw - 300,
				holder.Position.Y.Offset - boxH(shown) - L().headUp - 8 - 42
			)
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
		unring(plaqueSlot)
		for _, t in tiles do
			t.gui:Destroy()
		end
		table.clear(tiles)
		tilesKey = ""
	end
	local function forgetCards()
		for id, c in cards do
			unring(c.holder)
			moving[c.holder], moving[c.scale] = nil, nil
			c.holder:Destroy()
			cards[id] = nil
		end
		cardOrder = {}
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
	local function tileTick(b: GuiObject, size: number, x: number, y: number): Frame
		local t = RumbleArt.tick(b, size)
		t.Name, t.AnchorPoint, t.Position, t.ZIndex, t.Visible =
			"Tick", Vector2.new(0.5, 0.5), UDim2.new(1, x, 0, y), 3, false
		return t
	end

	-- A move: its name, the press kind and a box a press (a move card's extras gold-edged), what it hits, its number.
	local function moveTile(o: Option): Tile
		local w, h = tileSize()
		local b = RumbleArt.button(tilesFrame, "", click(o.id), "slot", UDim2.fromOffset(w, h))
		b.Name = o.id
		local name = Style.text(b, "", 21, C.ink, UDim2.new())
		name.TextWrapped, name.TextTruncate, name.ZIndex = false, Enum.TextTruncate.AtEnd, 1
		local left = if small then 12 else 16
		name.Position = UDim2.fromOffset(left, if small then 7 else 10) -- (set once: a press moves it, paint must not)
		local press = strip(b, if small then 3 else 4, if small then 14 else 20, 1)
		press.Position = if small then UDim2.fromOffset(10, h - 24) else UDim2.fromOffset(16, h - 32)
		local pressIcon = iconSlot(press, if small then 14 else 18, 1, 1)
		local boxRow = strip(press, if small then 3 else 4, if small then 12 else 16, 1)
		boxRow.LayoutOrder = 2
		local times = label(press, "", 12, C.muted, true)
		times.LayoutOrder, times.ZIndex = 3, 1
		local hit, hitText = pill(b, if small then 18 else 22, (if small then 120 else 170) - 30, 2)
		hit.Position = if small then UDim2.new(1, -10, 0, 6) else UDim2.new(1, -14, 0, 9)
		local hitIcon = iconSlot(hit, if small then 12 else 14, 1, 2)
		local stat = frame(b, "Stat", 1)
		if small then
			stat.Position, stat.Size = UDim2.new(1, -110, 1, -22), UDim2.fromOffset(100, 18)
		else
			stat.Position, stat.Size = UDim2.new(1, -150, 1, -32), UDim2.fromOffset(136, 22)
		end
		local statList = Style.list(stat, 3, true)
		statList.HorizontalAlignment, statList.VerticalAlignment = Enum.HorizontalAlignment.Right, CENTRE_Y
		local statIcon = iconSlot(stat, if small then 12 else 16, 1, 1)
		local statText = label(stat, "", if small then 13 else 17, C.ink)
		statText.LayoutOrder, statText.ZIndex = 2, 1
		local tick = tileTick(b, if small then 20 else 28, -2, if small then 2 else 4)
		local boxesKey = ""
		local function paint(p: Option)
			local gold = p.chosen == true
			RumbleArt.set(b, if gold then "tabon" else "slot")
			pressIcon(p.press)
			local n, extra = p.boxes or 1, p.extra or 0
			local key = `{n}+{extra}`
			if key ~= boxesKey then
				boxesKey = key
				Style.clear(boxRow)
				local size = if small then 12 else 16
				for i = 1, n + extra do
					pressBox(boxRow, size, p.colour or C.accent, if i > n then C.gold else C.ink, i)
				end
			end
			times.Text = `{string.upper(p.press or "tap")} ×{n + extra}`
			times.TextColor3 = if gold then C.ink else C.muted
			hitIcon(p.hits or "one")
			hitText.Text = p.pill or ""
			hit.BackgroundColor3, hitText.TextColor3 = if gold then WHITE else C.ink, if gold then C.ink else C.sand
			statIcon(if p.hits == "heal" then "heal" else "damage")
			statText.Text = p.stat or ""
			-- "TAP ×n" only while it ends 6 short of the number (a Double's 6 boxes and "N each ×2" meet): the boxes
			-- already count the presses
			local sz, gp, all = if small then 12 else 16, if small then 3 else 4, n + extra
			-- (the row's x and press icon, then the boxes, the gaps between them all and the words)
			local rowEnd = (if small then 10 + 14 else 16 + 18) + all * sz + (all + 1) * gp + textW(times.Text, 12)
			local statAt = w
				- (if small then 10 else 14)
				- textW(statText.Text, if small then 13 else 17)
				- 3
				- (if small then 12 else 16)
			times.Visible = rowEnd + 6 <= statAt
			-- the name stops 8 short of the hit pill (its measured words, capped as the pill is)
			local most = if small then 120 else 170
			local pillW = math.min(most, textW(p.pill or "", 12) + (if small then 12 else 14) + 18)
			local long = #p.text >= 11
			name.Text = p.text
			name.TextSize = if small then (if long then 13 else 16) else (if long then 18 else 21)
			name.Size = UDim2.fromOffset(w - left - (if small then 10 else 14) - pillW - 8, if small then 18 else 26)
			tickFor(tick, (view and view.head or "") .. p.id, gold)
		end
		return { gui = b, kind = "move", paint = paint }
	end

	-- An item: its icon, name, uses (or "→ LION" once chosen with an ally) and what it does; greyed with why.
	local function itemTile(o: Option): Tile
		local w, h = tileSize()
		local b = RumbleArt.button(tilesFrame, "", click(o.id), "slot", UDim2.fromOffset(w, h))
		b.Name = o.id
		-- (every place on the button is set here, once: a press moves its children and a click's redraw must not)
		local iconAt = frame(b, "IconAt", 1)
		iconAt.Position = if small then UDim2.fromOffset(8, 11) else UDim2.fromOffset(14, 16)
		iconAt.Size = if small then UDim2.fromOffset(32, 32) else UDim2.fromOffset(44, 44)
		local icon = iconSlot(iconAt, if small then 32 else 44, 0, 1)
		local x = if small then 46 else 66
		local name = RumbleCards.text(b, "", if small then 16 else 21, C.ink)
		name.TextXAlignment, name.ZIndex = Enum.TextXAlignment.Left, 1
		name.Position = UDim2.fromOffset(x, if small then 4 else 10)
		local uses, usesText = pill(b, if small then 18 else 22, (if small then 90 else 120) - 16, 2)
		uses.Position = if small then UDim2.new(1, -10, 0, 6) else UDim2.new(1, -14, 0, 10)
		local about = Style.small(
			b,
			"",
			if small then 12 else 13,
			C.muted,
			UDim2.fromOffset(w - x - 14, if small then 28 else 30)
		)
		-- two lines at Nunito's own line height (about 1.36) overran the slot: 0.85 keeps them in it
		about.Position, about.ZIndex, about.TextYAlignment, about.LineHeight =
			UDim2.fromOffset(x, if small then 22 else 40), 1, Enum.TextYAlignment.Top, 0.85
		local why = label(b, "", 12, WHITE, true)
		why.Name, why.Position, why.ZIndex = "Why", UDim2.fromOffset(x, if small then 26 else 42), 2
		why.BackgroundColor3, why.BackgroundTransparency, why.Size = C.bad, 0, UDim2.fromOffset(0, 18)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = why
		Style.stroke(why, C.ink, 2)
		local whyPad = Instance.new("UIPadding")
		whyPad.PaddingLeft, whyPad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
		whyPad.Parent = why
		local tick = tileTick(b, if small then 20 else 28, -2, if small then 2 else 4)
		local function paint(p: Option)
			local gold = p.chosen == true and p.off == nil
			RumbleArt.set(b, if gold then "tabon" else "slot")
			RumbleArt.off(b, p.off ~= nil, 0.5)
			local img = icon(p.icon)
			if img then
				dim(img, if p.off then 0.5 else 0)
			end
			local words = p.pill or p.tag or ""
			uses.Visible = words ~= ""
			usesText.Text = words
			local onAlly = p.pill ~= nil
			uses.BackgroundColor3, usesText.TextColor3 =
				if onAlly then WHITE else C.ink, if onAlly then C.ink else C.sand
			local faded = if p.off then 0.5 else 0
			uses.BackgroundTransparency, usesText.TextTransparency = faded, faded
			local usesW = if words == "" then 0 else math.min(if small then 90 else 120, textW(words, 12) + 15)
			name.Text, name.TextTransparency = p.text, faded
			name.Size = UDim2.fromOffset(
				w - x - (if small then 10 else 14) - usesW - (if small then 6 else 8),
				if small then 20 else 26
			)
			about.Text, about.Visible = p.sub or "", p.off == nil
			why.Text, why.Visible = string.upper(p.off or ""), p.off ~= nil
			tickFor(tick, (view and view.head or "") .. p.id, gold)
		end
		return { gui = b, kind = "item", paint = paint }
	end

	-- "No item": the wide tile under the items; never gold.
	local function noItemTile(o: Option): Tile
		local w, h = cw(), select(2, tileSize())
		local b = RumbleArt.button(tilesFrame, "", click(o.id), "slot", UDim2.fromOffset(w, h))
		b.Name = o.id
		local name =
			Style.text(b, "", if small then 16 else 21, C.ink, UDim2.fromOffset(w - 30, if small then 20 else 26))
		name.Position, name.TextWrapped, name.ZIndex =
			UDim2.fromOffset(if small then 10 else 16, if small then 4 else 10), false, 1
		local about =
			Style.small(b, "", if small then 12 else 13, C.muted, UDim2.fromOffset(w - 30, if small then 18 else 22))
		about.Position, about.ZIndex = UDim2.fromOffset(if small then 10 else 16, if small then 26 else 40), 1
		local function paint(p: Option)
			name.Text, about.Text = p.text, p.sub or ""
		end
		return { gui = b, kind = "noitem", paint = paint }
	end

	-- A chip on a picker page (a foe's rank, "CARD").
	local function chip(parent: Instance, text: string, fill: Color3, ink: Color3, order: number): TextLabel
		local c = label(parent, text, 12, ink, true)
		c.Size, c.LayoutOrder, c.ZIndex = UDim2.fromOffset(0, 18), order, 3
		c.BackgroundColor3, c.BackgroundTransparency = fill, 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = c
		Style.stroke(c, C.ink, 2)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
		pad.Parent = c
		return c
	end

	-- A page of the picker: the foe's or ally's name (a rank chip before it, a CARD chip after), health and line.
	local function pageTile(o: Option): Tile
		local sw, sh = plaqueSlot.Size.X.Offset, plaqueSlot.Size.Y.Offset
		local p = Instance.new("TextButton")
		p.Name, p.BackgroundTransparency, p.Text, p.AutoButtonColor = o.id, 1, "", false
		p.Size, p.ZIndex, p.Visible = UDim2.fromScale(1, 1), 2, false
		p.Parent = plaqueSlot
		local nameRow = frame(p, "Name", 2)
		nameRow.Position, nameRow.Size =
			UDim2.fromOffset(0, if small then 6 else 10), UDim2.fromOffset(sw, if small then 22 else 30)
		centred(nameRow, 6, true)
		local name = label(nameRow, "", if small then 18 else 26, C.ink)
		name.LayoutOrder, name.ZIndex = 2, 3
		local track = Style.frame(p, UDim2.new(), WHITE)
		track.ZIndex = 2
		if small then
			track.Position, track.Size = UDim2.fromOffset(50, 34), UDim2.fromOffset(sw - 150, 14)
		else
			track.Position, track.Size = UDim2.fromOffset(70, 48), UDim2.fromOffset(sw - 200, 18)
		end
		Style.round(track, 9)
		Style.stroke(track, C.ink, 2)
		track.ClipsDescendants = true
		local fill = Style.frame(track, UDim2.fromScale(0, 1), C.bad)
		fill.ZIndex = 3
		Style.round(fill, 9)
		local nums = Style.small(p, "", 12, C.muted, UDim2.new())
		nums.ZIndex, nums.TextWrapped = 2, false
		if small then
			nums.Position, nums.Size = UDim2.fromOffset(sw - 96, 34), UDim2.fromOffset(86, 14)
		else
			nums.Position, nums.Size = UDim2.fromOffset(sw - 124, 48), UDim2.fromOffset(110, 18)
		end
		local sub = Style.small(p, "", if small then 12 else 13, C.ink, UDim2.fromOffset(sw, 18))
		sub.Position, sub.ZIndex, sub.TextWrapped = UDim2.fromOffset(0, sh - (if small then 24 else 30)), 2, false
		sub.TextXAlignment, sub.TextTruncate = Enum.TextXAlignment.Center, Enum.TextTruncate.AtEnd
		local chips: { Instance } = {}
		p.Activated:Connect(function()
			if o.id ~= page then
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
			for _, c in chips do
				c:Destroy()
			end
			table.clear(chips)
			name.Text = string.upper(q.text)
			if q.rank then
				local boss = q.rank == "BOSS"
				table.insert(
					chips,
					chip(nameRow, q.rank, if boss then C.bad else C.gold, if boss then WHITE else C.ink, 1)
				)
			end
			if q.tag then
				table.insert(chips, chip(nameRow, q.tag, C.bad, WHITE, 3))
			end
			local hp = q.hp
			track.Visible, nums.Visible = hp ~= nil, hp ~= nil
			if hp then
				fill.Size = UDim2.fromScale(math.clamp(hp[1] / math.max(1, hp[2]), 0, 1), 1)
				nums.Text = `{hp[1]}/{hp[2]}`
			end
			fill.BackgroundColor3 = if q.kind == "ally" then C.good else C.bad
			sub.Text = q.sub or ""
		end
		return { gui = p, kind = o.kind, paint = paint }
	end

	-- A team card (HOME): its portrait (desk; a ViewportFrame, so made once an animal), name, health, and its three
	-- lines (its attack, item and card; a phone shows the attack's words and only the item's and card's icons); a ring
	-- for the selected one, "DOWN" over a fallen one.
	local function memberCard(o: Option): Member
		local b = RumbleArt.button(teamCards, "", click(o.id), "slot", UDim2.fromOffset(120, 160))
		b.Name = o.id
		-- (every place on the button is set here, once: a press moves its children and a click's redraw must not)
		if not small and o.art then
			local pic = Portrait.new(b, o.art, {
				size = UDim2.fromOffset(48, 48),
				background = C.cardHi,
				zoom = 0.9,
				rainbow = o.rainbow,
			})
			pic.Position, pic.ZIndex = UDim2.fromOffset(8, 8), 1
			Style.stroke(pic, C.ink, 2)
		end
		local x = if small then 6 else 8
		local name =
			Style.text(b, "", if small then 13 else 15, C.ink, UDim2.new(1, -2 * x, 0, if small then 16 else 20))
		name.Position, name.TextWrapped, name.ZIndex = UDim2.fromOffset(x, if small then 6 else 62), false, 1
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local track = Style.frame(b, if small then UDim2.new(1, -12, 0, 8) else UDim2.new(1, -70, 0, 10), WHITE)
		track.Position = if small then UDim2.fromOffset(6, 26) else UDim2.fromOffset(62, 14)
		track.ZIndex, track.ClipsDescendants = 1, true
		Style.round(track, 5)
		Style.stroke(track, C.ink, 2)
		local fill = Style.frame(track, UDim2.fromScale(1, 1), C.good)
		fill.ZIndex = 1
		Style.round(fill, 5)
		local hp = Style.small(b, "", 12, C.muted, UDim2.new(1, -70, 0, 14))
		hp.Position, hp.ZIndex, hp.TextWrapped, hp.Visible = UDim2.fromOffset(62, 30), 1, false, not small
		local lines: { LineParts } = {}
		for i = 1, 3 do
			local row = strip(b, 3, if small then 20 else 22, 1)
			row.Position = if not small
				then UDim2.fromOffset(8, 92 + (i - 1) * 30)
				elseif i == 1 then UDim2.fromOffset(6, 42)
				else UDim2.fromOffset(6 + (i - 2) * 30, 70)
			local text = label(row, "", if small then 12 else 13, C.ink, true)
			text.LayoutOrder, text.ZIndex, text.TextTruncate = 2, 1, Enum.TextTruncate.AtEnd
			local cap = Instance.new("UISizeConstraint")
			cap.Parent = text
			local cost = label(row, "", if small then 12 else 13, C.ink, true)
			cost.LayoutOrder, cost.ZIndex = 3, 1
			local bolt = RumbleArt.icon(row, "stamina", if small then 12 else 14)
			bolt.LayoutOrder, bolt.ZIndex = 4, 1
			lines[i] = {
				row = row,
				icon = iconSlot(row, 18, 1, 1),
				text = text,
				cap = cap,
				cost = cost,
				bolt = bolt,
			}
		end
		local gold = frame(b, "Ring", 3)
		gold.Position, gold.Size = UDim2.fromOffset(-5, -5), UDim2.new(1, 10, 1, 10)
		Style.round(gold, 16)
		Style.stroke(gold, C.gold, 4)
		local down = label(b, "DOWN", if small then 14 else 18, WHITE)
		down.AnchorPoint, down.Position, down.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.55), 4
		down.BackgroundColor3, down.BackgroundTransparency = C.bad, 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = down
		Style.stroke(down, C.ink, 2)
		local downPad = Instance.new("UIPadding")
		downPad.PaddingLeft, downPad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
		downPad.Parent = down
		return { b = b, key = "", name = name, fill = fill, hp = hp, lines = lines, ring = gold, down = down }
	end

	local function paintMember(m: Member, o: Option, w: number)
		local down = o.off ~= nil
		RumbleArt.off(m.b, down, 0.5) -- (a tap on a fallen card is denied: it is no option)
		m.name.Text, m.name.TextTransparency = o.text, if down then 0.4 else 0
		local hp = o.hp or { 0, 1 }
		m.fill.Size = UDim2.fromScale(math.clamp(hp[1] / math.max(1, hp[2]), 0, 1), 1)
		m.hp.Text = `{hp[1]}/{hp[2]}`
		m.ring.Visible, m.down.Visible = o.chosen == true and not down, down
		local ts = if small then 12 else 13
		for i, p in m.lines do
			local ln = (o.lines or {})[i]
			local iconOnly = small and i > 1 -- a phone's item and card: their icons
			p.row.Visible = ln ~= nil and not down and not (iconOnly and ln.faint)
			if ln == nil or not p.row.Visible then
				continue
			end
			local img = p.icon(if ln.faint then nil else ln.icon)
			if img then
				img.Size = if iconOnly then UDim2.fromOffset(22, 22) else UDim2.fromOffset(18, 18)
			end
			p.text.Visible, p.text.Text = not iconOnly, ln.text
			p.text.TextColor3 = ln.colour or (if ln.faint then C.muted else C.ink)
			p.cost.Text, p.cost.Visible = ln.cost or "", ln.cost ~= nil and not iconOnly
			p.bolt.Visible = p.cost.Visible
			local costW = if p.cost.Visible then textW(p.cost.Text, ts) + 20 else 0
			p.cap.MaxSize =
				Vector2.new(math.max(20, w - 2 * (if small then 6 else 8) - (if img then 21 else 0) - costW), 40)
		end
	end

	local BUILD = {
		move = moveTile,
		item = itemTile,
		noitem = noItemTile,
		foe = pageTile,
		ally = pageTile,
	} :: { [string]: (o: Option) -> Tile }

	-- The picker's page and dots follow the cursor (restyled, never rebuilt: the camera follows every turn).
	local function showPage()
		local at = table.find(pageIds, page or "") or 0
		for i, id in pageIds do
			local t = tiles[id]
			if t then
				t.gui.Visible = i == at
			end
		end
		for _, d in plaqueDots:GetChildren() do
			local n = d:GetAttribute("Page")
			if d:IsA("TextButton") and n then
				(d:FindFirstChild("Face") :: Frame).BackgroundColor3 = if n == at then C.ink else WHITE
			end
		end
		plaqueCount.Text = `{at} of {#pageIds}`
	end

	-- The fan (never rotated: Portrait ViewportFrames do not rotate), centred on the hand so the cards never slide
	-- sideways as the cursor moves; the raised card x1.1, its neighbours dropping by up to two steps.
	local function layFan(instant: { [string]: boolean }?)
		local n = #cardOrder
		if n == 0 then
			return
		end
		local base = if small then 74 else 104
		local fw, fh = fan.Size.X.Offset, fan.Size.Y.Offset
		local wmax = 0
		for _, id in cardOrder do
			wmax = math.max(wmax, cards[id].holder.Size.X.Offset)
		end
		local step = math.min(0.7 * base, (fw - 1.1 * wmax - 8) / math.max(1, n - 1))
		local f = table.find(cardOrder, focus or "") or 1
		for i, id in cardOrder do
			local c = cards[id]
			local d = math.abs(i - f)
			local x = fw / 2 + (i - (n + 1) / 2) * step
			local y = fh
				- 4
				+ math.min(d, 2) * (if small then 4 else 6)
				- (if d == 0 then (if small then 10 else 14) else 0)
			c.holder.ZIndex = 20 - d
			local at, s = UDim2.fromOffset(x, y), if d == 0 then 1.1 else 1
			if instant and instant[id] then
				c.holder.Position, c.scale.Scale = at, s
			else
				move(c.holder, QUICK, { Position = at })
				move(c.scale, QUICK, { Scale = s })
			end
		end
	end

	-- The right column: what the raised card is and does (or sell mode's words).
	local function showInfo()
		local v = view
		if v == nil then
			return
		end
		local selling = v.content == "sell"
		local o = if focus then cardOpts[focus :: string] else nil
		sellHead.Visible = selling
		infoName.Visible = not selling and not small and o ~= nil
		infoNameBox.Visible = not selling and small and o ~= nil
		Style.clear(infoStats)
		infoStats.Visible = false
		if selling then
			infoLine.Text = if small
				then "Pick one to sell."
				else "Pick a card to sell for stamina. One sale a turn; you can unsell it until GO."
			return
		end
		local name = if o then string.upper(o.title or o.text) else ""
		infoName.Text, infoNamePhone.Text = name, name
		infoLine.Text = if o then o.line or "" else ""
		local c = if o then o.card else nil
		if c and not small then
			infoStats.Visible = true
			local stars = if c.move then 0 else c.stars
			for i = 1, stars do
				local s = RumbleArt.icon(infoStats, "star", 14)
				s.LayoutOrder, s.ZIndex = i, 2
			end
			local bolt = RumbleArt.icon(infoStats, "stamina", 14)
			bolt.LayoutOrder, bolt.ZIndex = 10, 2
			local cost = label(infoStats, tostring(RumbleRules.cost(c)), 14, C.ink, true)
			cost.LayoutOrder = 11
			local word = label(infoStats, "stamina", 13, C.muted, true)
			word.LayoutOrder = 12
		end
	end

	-- A fan card: a holder (the focus UIScale, never a Style.button: its squash would fight it) with a clear Hit over
	-- the face. A first tap points, a second chooses.
	local function fanCard(o: Option): FanCard
		local h = frame(fan, o.id, 1)
		h.AnchorPoint = Vector2.new(0.5, 1)
		local s = Instance.new("UIScale")
		s.Name, s.Parent = "Focus", h
		local hit = Instance.new("TextButton")
		hit.Name, hit.BackgroundTransparency, hit.Text, hit.AutoButtonColor = "Hit", 1, "", false
		hit.Size, hit.ZIndex = UDim2.fromScale(1, 1), 30
		hit.Parent = h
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
		return { holder = h, scale = s, face = nil, key = "" }
	end

	-- A card's face is rebuilt only when its own look changes: each rebuild makes a new Portrait.
	local function paintCard(c: FanCard, o: Option)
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
		local tk = (view and view.head or "") .. o.id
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
		local b = RumbleArt.button(side, "", click(o.id), "tab", UDim2.fromOffset(162, 46))
		b.Name, b.ZIndex = o.id, 1
		local col = frame(b, "Words", 2)
		col.Size = UDim2.new(1, 0, 1, -3)
		centred(col, 0)
		local top = strip(col, 4, 20, 2)
		top.LayoutOrder = 1
		local icon = iconSlot(top, 18, 1, 2)
		local word = label(top, "", 15, C.ink)
		word.LayoutOrder = 2
		local low = strip(col, 2, 16, 2)
		low.LayoutOrder = 2
		local sub = label(low, "", 12, C.muted, true)
		sub.LayoutOrder = 1
		local subIcon = RumbleArt.icon(low, "stamina", 12)
		subIcon.LayoutOrder, subIcon.ZIndex = 2, 2
		return { b = b, top = top, word = word, low = low, sub = sub, subIcon = subIcon, icon = icon }
	end
	local function paintSmall(s: SmallOpt, o: Option, at: number)
		s.b.Size = if small then UDim2.fromOffset(120, 44) else UDim2.fromOffset(162, 46)
		s.b.Position =
			UDim2.fromOffset(0, if small then (if at == 1 then 76 else 126) else (if at == 1 then 124 else 180))
		RumbleArt.set(s.b, if o.chosen then "tabon" else "tab")
		RumbleArt.off(s.b, o.off ~= nil, 0.55)
		local img = s.icon(o.icon)
		if img then
			img.Size = if small then UDim2.fromOffset(14, 14) else UDim2.fromOffset(18, 18)
			dim(img, if o.off then 0.55 else 0)
		end
		s.word.Text, s.word.TextSize = o.text, if small then 13 else 15
		s.word.Size = UDim2.fromOffset(0, if small then 16 else 19)
		s.word.TextColor3 = if o.off then C.muted else C.ink
		s.low.Visible = not small and o.sub ~= nil -- one line on a phone
		s.sub.Text = o.sub or ""
		s.sub.TextColor3 = if o.chosen then C.ink else C.muted
		s.subIcon.Visible = isSignedNumber(o.sub) -- UNSELL's "−2": stamina back
	end

	-- The header dots: one a standing animal, gold once planned (it fills, then pops), the shown one ringed.
	local function paintDots(list_: { { planned: boolean, current: boolean } })
		local l = L()
		while #dots < #list_ do
			local slot = frame(dotRow, "Dot", 1)
			slot.Size, slot.LayoutOrder = UDim2.fromOffset(l.dot, l.dot), #dots + 1
			local inner = Style.frame(slot, UDim2.new(1, -4, 1, -4), DOT_OFF)
			inner.Name, inner.AnchorPoint, inner.Position = "Fill", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
			Style.round(inner, 99)
			Style.stroke(inner, C.ink, 2)
			local w = frame(inner, "White", 1)
			w.Position, w.Size = UDim2.fromOffset(-2, -2), UDim2.new(1, 4, 1, 4)
			Style.round(w, 99)
			Style.stroke(w, WHITE, 3)
			local k = frame(inner, "Ink", 1)
			k.Position, k.Size = UDim2.fromOffset(-5, -5), UDim2.new(1, 10, 1, 10)
			Style.round(k, 99)
			Style.stroke(k, C.ink, 2)
			table.insert(dots, { slot = slot, inner = inner, white = w, ink = k })
		end
		for i, d in dots do
			local dot = list_[i]
			d.slot.Visible = dot ~= nil
			if dot then
				local was = planned[i]
				planned[i] = dot.planned
				local colour = if dot.planned then C.gold else DOT_OFF
				if dot.planned and not was and not calm() then
					local t = TweenService:Create(d.inner, QUICK, { BackgroundColor3 = colour })
					t.Completed:Once(function()
						RumbleFx.slam(d.inner, 1.5, 0.2)
					end)
					t:Play()
				else
					d.inner.BackgroundColor3 = colour
				end
				d.white.Visible, d.ink.Visible = dot.current, dot.current
			end
		end
	end

	local function paintTab(t: Tab, head_: string)
		local p = tabs[t.key]
		if p == nil then
			return
		end
		RumbleArt.set(p.b, if t.open then "tabon" else "tab")
		RumbleArt.off(p.b, t.off == true, 0.55)
		local ls, is = if small then 13 else 17, if small then 18 else 26
		p.word.Text, p.word.TextSize, p.word.Size = t.text, ls, UDim2.fromOffset(0, ls + 4)
		p.word.TextColor3 = if t.off then C.muted else C.ink
		p.icon.Size = UDim2.fromOffset(is, is)
		dim(p.icon, if t.off then 0.55 else 0)
		p.row.Size = UDim2.fromOffset(0, math.max(is, ls + 4))
		p.sub.Text, p.sub.Visible = t.sub or "", t.sub ~= nil
		p.sub.TextColor3 = if t.open then C.ink else C.muted
		tickFor(p.tick, head_ .. "tab:" .. t.key, t.done)
	end

	local function goLineText(reach: any): string
		if reach == nil then
			return ""
		end
		local n, secs = RumbleMenu.time(reach)
		local t = math.floor(secs + 0.5)
		local presses = `{n} {if n == 1 then "press" else "presses"}`
		return if small then `{presses} · {t} s` else `{presses} · about {t} s`
	end

	-- A GO chip: RUMBLE! purple with white words, a COMBO gold with its stars' icon, anything else sun.
	local function goChip(text: string, order: number)
		local upper = string.upper(text)
		local rumble, combo = string.find(upper, "RUMBLE") ~= nil, string.find(upper, "COMBO") ~= nil
		local c = Instance.new("Frame")
		c.Name, c.BorderSizePixel, c.LayoutOrder, c.ZIndex = "Chip", 0, order, 1
		c.BackgroundColor3 = if rumble then N.main elseif combo then C.gold else C.accent
		c.AutomaticSize, c.Size = Enum.AutomaticSize.XY, UDim2.fromOffset(0, 20)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10) -- round at one line, a rounded box at two
		corner.Parent = c
		Style.stroke(c, C.ink, 2)
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 7)
		pad.Parent = c
		Style.list(c, 3, true).VerticalAlignment = CENTRE_Y
		if rumble or combo then
			local i = RumbleArt.icon(c, if rumble then "rumble" else "combostars", 14)
			i.LayoutOrder, i.ZIndex = 1, 2
		end
		local l = label(c, text, 12, if rumble then WHITE else C.ink, true)
		l.LayoutOrder, l.AutomaticSize, l.TextWrapped = 2, Enum.AutomaticSize.XY, true
		l.TextXAlignment = Enum.TextXAlignment.Center
		local most = Instance.new("UISizeConstraint") -- a chip never passes the column ("TITAN RUMBLE! ×3" on a phone)
		most.MaxSize = Vector2.new(colW - (if rumble or combo then 34 else 17), math.huge)
		most.Parent = l
		c.Parent = chipRow
	end

	local function paintGo(go: Go)
		local now = go.ready and go.why == nil
		for _, c in chipRow:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		for i, text in go.chips do
			goChip(text, i)
		end
		chipRow.Visible = now and #go.chips > 0
		goLine.Visible, goLine.Text = now, goLineText(go.reach)
		changeSlot.Visible = go.ready -- (also when the rules refuse the plan: CHANGE PLAN starts it again)
		waitPill.Visible = not now
		if go.why then -- planned, but the rules refuse it
			waitPill.Text, waitPill.TextColor3 = go.why, WHITE
			waitPill.BackgroundColor3, waitPill.BackgroundTransparency = C.bad, 0
		else
			waitPill.Text = `{go.left} {if go.left == 1 then "animal still needs" else "animals still need"} an attack`
			waitPill.TextColor3, waitPill.BackgroundColor3, waitPill.BackgroundTransparency = C.sand, C.ink, 0.28
		end
		RumbleArt.off(coin, not now, 0.65)
		coinArt.ImageColor3 = if now then WHITE else GREY
		local d = if now then (if small then 48 else 80) else (if small then 44 else 72) -- (it fits the panel's column)
		coinSlot.Size = UDim2.fromOffset(d, d)
		coin.TextSize = math.floor(d * 0.4)
		glow.Visible = now
		local rose = now and not ready
		local fell = ready and not now
		ready = now
		if rose then -- it rises in, then breathes
			if not calm() then
				coinHolder.Position, coinScale.Scale = UDim2.new(0.5, 0, 0.5, 40), 0.8
				move(coinHolder, RISE, { Position = UDim2.fromScale(0.5, 0.5) })
				move(coinScale, RISE, { Scale = 1 })
				task.delay(0.25, function()
					if ready and pulse == nil and not calm() then
						local t = TweenService:Create(coinScale, PULSE, { Scale = 1.05 })
						pulse = t
						t:Play()
					end
				end)
			end
		elseif fell then
			local p = pulse
			if p then
				p:Cancel()
				pulse = nil
			end
			coinScale.Scale, coinHolder.Position = 1, UDim2.fromScale(0.5, 0.5)
		end
	end

	-- The tiles of the moves, Guard and items contents, by id, in their places.
	local function drawTiles(v: MenuView, regs: { Reg })
		local tw, th = tileSize()
		local l = L()
		local listed: { [string]: boolean } = {}
		local moveAt, itemAt = 0, 0
		for _, o in v.options do
			local build = BUILD[o.kind]
			if build == nil or o.kind == "foe" or o.kind == "ally" then
				continue
			end
			local t = tiles[o.id]
			if t == nil or t.kind ~= o.kind then
				if t then
					unring(t.gui)
					t.gui:Destroy()
				end
				t = build(o)
				tiles[o.id] = t
			end
			local tile = t :: Tile
			tile.paint(o)
			listed[o.id] = true
			if o.kind == "move" then
				moveAt += 1
				local col, row = (moveAt - 1) % 2, (moveAt - 1) // 2
				tile.gui.Position = UDim2.fromOffset(col * (tw + l.tileGap), row * (th + l.tileGap))
			elseif o.kind == "item" then
				itemAt += 1
				tile.gui.Position = UDim2.fromOffset((itemAt - 1) * (tw + l.tileGap), 0)
			elseif o.kind == "noitem" then
				tile.gui.Position = UDim2.fromOffset(0, th + l.tileGap)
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
					f.Name, f.Position = id, UDim2.fromOffset((s - 1) * (tw + l.tileGap), 0)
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

	local function drawPlaque(v: MenuView, regs: { Reg })
		plaqueTitle.Text = v.title or ""
		pageIds = {}
		local listed: { [string]: boolean } = {}
		local row = if v.content == "ally" then "allies" else "foes"
		for _, o in v.options do
			if o.kind ~= "foe" and o.kind ~= "ally" then
				continue
			end
			local t = tiles[o.id]
			if t == nil then
				t = pageTile(o)
				tiles[o.id] = t
			end
			local tile = t :: Tile
			tile.paint(o)
			listed[o.id] = true
			table.insert(pageIds, o.id)
			table.insert(
				regs,
				{
					id = o.id,
					gui = tile.gui,
					fn = o.fn,
					side = o.side,
					slot = o.slot,
					row = row,
					wrap = true,
					box = plaqueSlot,
				} :: Reg
			)
		end
		for id, t in tiles do
			if not listed[id] then
				unring(t.gui)
				t.gui:Destroy()
				tiles[id] = nil
			end
		end
		if page == nil or not listed[page :: string] then
			page = pageIds[1]
		end
		for _, d in plaqueDots:GetChildren() do
			if d:IsA("TextButton") then
				d:Destroy()
			end
		end
		local size = if small then 10 else 12
		for i, id in pageIds do
			local dot = Instance.new("TextButton")
			dot.Name, dot.BackgroundTransparency, dot.Text, dot.AutoButtonColor = "Dot", 1, "", false
			dot.Size, dot.LayoutOrder, dot.ZIndex = UDim2.fromOffset(size + 6, size + 6), i, 2
			dot:SetAttribute("Page", i)
			local face = Style.frame(dot, UDim2.fromOffset(size - 4, size - 4), WHITE)
			face.Name, face.AnchorPoint, face.Position, face.ZIndex =
				"Face", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 3
			Style.round(face, 99)
			Style.stroke(face, C.ink, 2)
			dot.Parent = plaqueDots
			dot.Activated:Connect(function()
				on.point(id)
			end)
		end
		plaqueL.Visible, plaqueR.Visible = #pageIds > 1, #pageIds > 1
		showPage()
	end

	local function drawCards(v: MenuView, regs: { Reg }, sideRegs: { Reg })
		local listed: { [string]: boolean } = {}
		cardOrder = {}
		table.clear(cardOpts)
		local fresh: { [string]: boolean } = {}
		local start: string? = nil
		for _, o in v.options do
			if o.kind ~= "card" or o.card == nil then
				continue
			end
			listed[o.id] = true
			table.insert(cardOrder, o.id)
			cardOpts[o.id] = o
			if o.chosen and start == nil then
				start = o.id
			end
		end
		for id, c in cards do
			if not listed[id] then
				unring(c.holder)
				moving[c.holder], moving[c.scale] = nil, nil
				c.holder:Destroy()
				cards[id] = nil
			end
		end
		for _, id in cardOrder do
			local c = cards[id]
			if c == nil then
				c = fanCard(cardOpts[id])
				cards[id] = c
				fresh[id] = true
			end
			paintCard(c :: FanCard, cardOpts[id])
			table.insert(
				regs,
				{
					id = id,
					gui = (c :: FanCard).holder,
					fn = cardOpts[id].fn,
					row = "fan",
					wrap = false,
					box = fan,
				} :: Reg
			)
		end
		-- the raised card stays while listed, else the chosen one, else the first that can be played
		if focus == nil or not listed[focus :: string] then
			focus = start
			if focus == nil then
				for _, id in cardOrder do
					if cardOpts[id].off == nil then
						focus = id
						break
					end
				end
			end
			focus = focus or cardOrder[1]
		end
		layFan(fresh)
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

	-- HOME: the team cards (kept by id; a new one only for a new animal or layout), the side bar and the name.
	local function drawHome(v: MenuView, regs: { Reg })
		teamPool.Text = v.stamina
		local n, gap = math.max(1, #v.team), if small then 6 else 10
		local fw, fh = teamCards.Size.X.Offset, teamCards.Size.Y.Offset
		local w = math.floor((fw - (n - 1) * gap) / n)
		local listed: { [string]: boolean } = {}
		for i, o in v.team do
			local key = `{o.art}|{small}`
			local m = members[o.id]
			if m == nil or m.key ~= key then
				if m then
					unring(m.b)
					moving[m.b] = nil
					m.b:Destroy()
				end
				local made = memberCard(o)
				made.key = key
				members[o.id], m = made, made
			end
			local card = m :: Member
			card.b.Size = UDim2.fromOffset(w, fh - 8)
			local at = UDim2.fromOffset((i - 1) * (w + gap), if o.chosen then 0 else 8) -- the selected one raised
			if card.b.Position.X.Offset == at.X.Offset then
				if card.b.Position ~= at then
					move(card.b, QUICK, { Position = at })
				end
			else
				card.b.Position = at
			end
			paintMember(card, o, w)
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
		for _, t in v.tabs do
			paintTab(t, v.head)
			local p = tabs[t.key]
			if p then
				table.insert(regs, { id = "tab:" .. t.key, gui = p.b :: GuiObject, fn = t.fn })
			end
		end
		cmdName.Text = v.head
		local most = if small then 14 else 20 -- (shrunk to fit between ‹ and ›; truncated past 12)
		cmdName.TextSize =
			math.clamp(math.floor(most * cmdName.Size.X.Offset / math.max(1, textW(v.head, most))), 12, most)
	end

	-- A submenu: the box's header, height, slide, BACK or DONE, and its content.
	local function drawBox(v: MenuView, regs: { Reg })
		local l = L()
		headWords.Text = v.head
		local dotsW = #v.dots * (l.dot + l.dotGap)
		header.Size = UDim2.fromOffset(math.max(l.headW, textW(v.head, l.headText) + dotsW + l.headGap + 48), l.headH)
		paintDots(v.dots)
		local h = boxH(v.content)
		if holder.Size.Y.Offset ~= h or holder.Size.X.Offset ~= bw then
			move(holder, QUICK, { Size = UDim2.fromOffset(bw, h) })
		end
		local tall = v.content == "cards" or v.content == "sell"
		content.Size = UDim2.fromOffset(cw(), if tall then l.tall else l.short)
		if v.slide ~= 0 and not calm() then -- a little the way the chevron points
			local up = -(l.gap + l.tabH + l.pad)
			content.Position = UDim2.new(0, l.cx - 24 * v.slide, 1, up)
			move(content, SLIDE, { Position = UDim2.new(0, l.cx, 1, up) })
			headRow.Position = UDim2.fromOffset(-24 * v.slide, -2)
			move(headRow, SLIDE, { Position = UDim2.fromOffset(0, -2) })
		end
		homeBtn.Text = if v.done then "DONE" else "BACK"
		RumbleArt.set(homeBtn, if v.done then "tabon" else "tab")

		local key = v.head .. "|" .. v.content
		if key ~= tilesKey then
			forgetTiles()
			tilesKey = key
		end
		local picker = v.content == "foe" or v.content == "ally"
		tilesFrame.Visible = not picker and not tall
		plaque.Visible = picker
		cardsFrame.Visible = tall
		local sideRegs: { Reg } = {}
		if picker then
			drawPlaque(v, regs)
		elseif tall then
			drawCards(v, regs, sideRegs)
		else
			drawTiles(v, regs)
		end
		for _, r in sideRegs do
			table.insert(regs, r)
		end
	end

	local function draw(v: MenuView?, opt: Opt)
		view = v
		if v == nil then
			holder.Visible, teamPanel.Visible, cmd.Visible, hint.Visible = false, false, false, false
			unring(root)
			return
		end
		local home = v.content == "home"
		holder.Visible, teamPanel.Visible, cmd.Visible = not home, home, home
		table.clear(current)
		for _, list in { v.options, v.side or {}, v.team } do
			for _, o in list do
				if o.kind ~= "team" or o.off == nil then -- (a fallen animal's card is no option)
					current[o.id] = o.fn
				end
			end
		end
		for _, t in v.tabs do
			current["tab:" .. t.key] = t.fn
		end
		if v.prev then
			current.prev = v.prev
		end
		if v.next then
			current.next = v.next
		end
		current.home, current.go, current.change = v.home, v.go.fn, v.go.change
		if stale then
			forgetTiles()
			forgetCards()
			forgetSmalls()
			forgetMembers()
			stale = false
		end
		placeChevrons()
		RumbleArt.off(prevBtn, v.prev == nil, 0.55)
		RumbleArt.off(nextBtn, v.next == nil, 0.55)
		paintGo(v.go)
		placeHint()

		local regs: { Reg } = {}
		if home then
			drawHome(v, regs)
		else
			drawBox(v, regs)
		end
		for _, r in regs do
			opt(r)
		end
		if v.prev then
			opt({ id = "prev", gui = prevBtn, fn = v.prev })
		end
		if v.next then
			opt({ id = "next", gui = nextBtn, fn = v.next })
		end
		if home then
			opt({ id = "go", gui = coin, fn = v.go.fn })
			if v.go.ready then
				opt({ id = "change", gui = change, fn = v.go.change })
			end
		else
			opt({ id = "home", gui = homeBtn, fn = v.home })
		end
	end

	local function point(id: string?, gui: GuiObject?)
		if gui == nil then
			ring.Parent = nil
			return
		end
		local c = if id then cards[id :: string] else nil
		local round = UDim.new(0, 12)
		if c and gui == c.holder then
			round = UDim.new(0, 15 * c.holder.Size.X.Offset / 110)
		elseif gui == prevBtn or gui == nextBtn then
			round = UDim.new(0, 10)
		elseif gui == coin then
			round = UDim.new(0.5, 0)
		end
		whiteCorner.CornerRadius = round
		ringCorner.CornerRadius = if round.Scale > 0 then round else UDim.new(0, round.Offset + 3)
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
			layFan()
			showInfo()
		elseif id and table.find(pageIds, id :: string) and page ~= id then
			page = id
			showPage()
		end
	end

	local function layPanel()
		local w = if small then 560 else 640
		local h = if panelHasCards then (if small then 310 else 390) else (if small then 200 else 240)
		box.Size = UDim2.fromOffset(w, h)
		head.Position, head.Size = UDim2.fromOffset(0, 12), UDim2.new(1, 0, 0, if small then 34 else 46)
		title.TextSize = if small then 26 else 34
		title.Size = UDim2.fromOffset(0, if small then 32 else 44)
		line.Position = UDim2.fromOffset(20, if small then 48 else 62)
		line.Size, line.TextSize = UDim2.new(1, -40, 0, 22), if small then 15 else 18
		offers.Visible = panelHasCards
		offers.Position = UDim2.fromOffset(12, if small then 74 else 92)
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
		panelHasCards = false
		if v == nil then
			over.Visible = false
			return
		end
		over.Visible = true
		title.Text, line.Text = v.title, v.line
		grade.Visible, grade.Text = v.chip ~= nil, v.chip or ""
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
				local art = if o.kind == "leave" then "tab" else "tabon"
				local b = RumbleArt.button(buttons, o.text, function()
					on.point(id)
					fn()
				end, art, UDim2.fromOffset(200, 52), o.off ~= nil)
				b.LayoutOrder = k
				table.insert(panelBuilt, b)
				local kind = o.kind
				table.insert(panelFits, function()
					b.Size = UDim2.fromOffset(
						if kind == "leave" then 150 else (if small then 170 else 210),
						if small then 44 else 52
					)
					b.TextSize = if small then 17 else 20
				end)
				gui = b
			end
			opt({ id = id, gui = gui, fn = fn, side = o.side, slot = o.slot })
		end
		layPanel()
	end

	local function compact(phone: boolean, k: number, w: number, h: number)
		local was, wasW = small, bw
		small, kScale, W, H = phone, k, w, h
		root.Size, rootScale.Scale = UDim2.fromScale(1 / k, 1 / k), k
		lay()
		if phone ~= was or bw ~= wasW then -- the tiles, cards and small options take the new sizes at the next draw
			stale = true
		end
		placeHint()
		layPanel()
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
