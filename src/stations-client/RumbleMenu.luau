--!strict
-- Rumble Turns' planning menu (STATION-258 and 263, decisions 0163 and 0164; the play-by-play concepts PBP1-6): the
-- bottom panel of one animal's steps, in team order and in RumbleArt's painted pieces. ATTACK (its move chips and
-- GUARD), TARGET and ALLY (the plaque), ITEM (item chips and NO ITEM), CARD (the fan, NO CARD, SELL); the step bar
-- ATTACK / ITEM / CARD under them, the prompt as a cream tab on their top edge, BACK at their left; in review the GO
-- coin and CHANGE PLAN; and the won/lost panel. It only builds and places: HudRumble decides every option and what
-- it does.
--
-- API (design units):
--   RumbleMenu.new(layer, on): Menu
--       on.back()     the BACK button          on.nav(k)  "left" / "right": the chevrons of the bar, plaque and fan
--       on.point(n)   a tap on a fan card or plaque dot that is not the cursor's only points to it (a second tap chooses)
--   menu.root         a full-size Frame holding the whole planning menu: HudRumble shows it while planning, and it is
--                     the keys' gate (with menu.over)
--   menu.over         the full-size Frame of the won/lost panel
--   menu.draw(v, opt) builds step v.step's options and registers each, in v.options order, with
--                     opt(gui, fn, side?, slot?), so option k is R.opts[k] (R.opts must be empty first). Every draw
--                     makes fresh guis (HudRumble's opt connects MouseEnter, so a reused gui would gain one a draw),
--                     except an option's own `gui` (the meter's RUMBLE!, UNLEASH and LATER), registered as it is.
--                     A tap on a chip or button chooses at once (its fn); a fan card or plaque dot points first.
--   menu.point(n)     the cursor's look, called after HudRumble's white edge: a chip on the gold tab and a little
--                     bigger, the plaque's page and dots (restyled, never rebuilt: the camera follows every swap), the
--                     fan re-laid round card n (raised, x1.1, a pulsing gold ring), a won panel's card ringed
--   menu.panel(v?, opt)  the won/lost panel: v.title, v.line, v.chip ("Presses: A"), options in order: offer (cards,
--                     a tap toggles at once), then next / again (gold; `off` greys it), leave; registered like draw.
--                     nil hides it.
--   menu.compact(on)  the phone layout; re-lays what is drawn (a card's phone details, its small print and the
--                     CHAIN word, and the step bar's sizes follow the next draw)
--
-- MenuView.step picks the layout: attack, item: chips on the tray; target, ally: the plaque; card: the fan; review:
-- the GO coin and CHANGE PLAN; unleash: only the options' own guis. v.bar is the step bar's three states ("done" |
-- "now" | "next" | "skip"; nil: no bar; a phone shows it on the chip steps only, so a close-up stays clear above the
-- plaque and the fan); v.back shows BACK.
-- Option kinds: move, guard, item, none (chips); foe, ally (plaque); card, nocard, sell (fan); go, change (review);
-- offer, next, again, leave (panel). A move chip shows its press boxes (`boxes`, in `colour`) and `sub` (what it
-- hits); GUARD, item and NO ITEM chips show `tag` (uses) and `sub`; a foe's page `hp`, `sub` (its next attack), `tag`
-- ("CARD") and `rank` ("BOSS" / "ELITE"); an ally's `art`, `rainbow`, `hp`, `sub`. `off` greys an option (its fn
-- should say why: a tap still runs it); `chosen` and `sell` mark a card.

local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Style = require(script.Parent:WaitForChild("Style"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local RumbleCards = require(script.Parent:WaitForChild("RumbleCards"))
local RumbleArt = require(script.Parent:WaitForChild("RumbleArt"))

local C, N = Style.C, Style.N
local WHITE = Color3.new(1, 1, 1)

export type Option = {
	kind: string,
	text: string,
	fn: () -> (),
	sub: string?,
	tag: string?,
	colour: Color3?,
	boxes: number?,
	side: number?,
	slot: number?,
	off: string?,
	card: any?,
	art: string?,
	rainbow: boolean?,
	title: string?,
	hp: { number }?,
	rank: string?,
	chosen: boolean?,
	sell: number?,
	start: boolean?,
	gui: GuiObject?,
}
export type MenuView = {
	step: string,
	prompt: string?,
	options: { Option },
	bar: { string }?,
	back: boolean?,
}
export type Panel = { title: string, line: string, chip: string?, options: { Option } }
export type Opt = (gui: GuiObject, fn: () -> (), side: number?, slot: number?) -> ()
export type Menu = {
	root: Frame,
	over: Frame,
	draw: (v: MenuView, opt: Opt) -> (),
	point: (n: number) -> (),
	panel: (v: Panel?, opt: Opt) -> (),
	compact: (on: boolean) -> (),
}

type Entry = {
	o: Option,
	gui: GuiObject,
	look: string, -- gui | chip | page | card | coin | button | offer
	button: TextButton?,
	scale: UIScale?,
	page: Frame?,
	dot: Frame?,
}

local MODE = {
	attack = "chips",
	item = "chips",
	target = "picker",
	ally = "picker",
	card = "fan",
	review = "review",
} :: { [string]: string }
local STEPS = { "ATTACK", "ITEM", "CARD" }
-- The bottom area's parts, desk and phone (the layout table of the official build's flow spec, section 8). The fan is
-- as tall as a focused ★★★ card (x1.1, its ring) raised by `lift`, plus half the caption and a little, so the caption
-- never covers it. goX and goY place the GO coin from the bottom-right corner: on a desk left of the HUD's Admin
-- button (84 wide, 16 from the edge); on a phone (Admin at the top) left and down, clear of the score meter.
local DESK = {
	w = 900,
	prompt = 36,
	text = 17,
	chips = 80,
	gap = 10,
	picker = 170,
	pickW = 580,
	fan = 290,
	lift = 36,
	bar = 64,
	tabW = 170,
	tabH = 48,
	tabGap = 12,
	chev = 52,
	goX = 112,
	goY = 40,
}
local PHONE = {
	w = 640,
	prompt = 28,
	text = 13,
	chips = 68,
	gap = 6,
	picker = 120,
	pickW = 420,
	fan = 200,
	lift = 16,
	bar = 52,
	tabW = 130,
	tabH = 40,
	tabGap = 8,
	chev = 44,
	goX = 110,
	goY = 12,
}
-- A chip's lines sit on the slot's flat face, FACE in from its rim and bottom bevel: tall enough for the name, the
-- presses and one line of `sub` (two for an item's) at Style.MIN_TEXT.
local CHIP = { move = Vector2.new(160, 68), item = Vector2.new(200, 68) }
local CHIP_PHONE = { move = Vector2.new(116, 60), item = Vector2.new(150, 60) }
local FACE = 10
local OVERLAP = 0.05 -- of two neighbours' mean width, in the fan (more where a side would pass its end)
local QUICK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local PULSE = TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

local RumbleMenu = {}

local function frame(parent: Instance, name: string, z: number?): Frame
	local f = Instance.new("Frame")
	f.Name, f.BackgroundTransparency, f.ZIndex = name, 1, z or 1
	f.Parent = parent
	return f
end

local function centredList(parent: Instance, gap: number, horizontal: boolean?): UIListLayout
	local l = Style.list(parent, gap, horizontal)
	l.HorizontalAlignment, l.VerticalAlignment = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	return l
end

-- A bar drawn in fractions (Style.bar is in fixed units): returns the fill to size.
local function bar(parent: Instance, colour: Color3): (Frame, Frame)
	local back = Style.frame(parent, UDim2.new(), WHITE)
	back.ZIndex = 2
	Style.round(back, 6)
	Style.stroke(back, C.ink, 2)
	local fill = Style.frame(back, UDim2.fromScale(0, 1), colour)
	fill.ZIndex = 3
	Style.round(fill, 6)
	return back, fill
end

local function place(g: GuiObject, x: number, y: number, w: number, h: number)
	g.Position, g.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
end

function RumbleMenu.new(layer: Frame, on: { back: () -> (), nav: (k: string) -> (), point: (n: number) -> () }): Menu
	local small = false
	local mode = "none"
	local entries: { Entry } = {}
	local built: { Instance } = {} -- this draw's guis, gone at the next
	local fits: { () -> () } = {} -- re-size this draw's guis for the layout (compact)
	local fanList: { number } = {} -- the options in the fan, in order
	local fanAt = 1 -- the fan's cursor, a place in fanList
	local focus = 0
	local fresh = false -- the fan has not been pointed since it was drawn: lay it without sliding
	local active = "menu" -- or "panel": whose options point(n) reads
	local promptOn = false
	local barStates: { string }? = nil -- the step bar's states this draw (nil: no bar)
	local backOn = false

	local root = frame(layer, "RumbleMenu")
	root.Size = UDim2.fromScale(1, 1)
	local bottom = frame(root, "Bottom")
	bottom.AnchorPoint, bottom.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -12)

	-- the tray: the chips over the step bar, one cream panel as in PBP1 and PBP3
	local tray = RumbleArt.panel(bottom, UDim2.fromOffset(900, 168))
	tray.Name, tray.AnchorPoint, tray.Position = "Tray", Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1)
	local chipRow = frame(tray, "Chips", 2)
	local chipList = centredList(chipRow, 10, true)
	local tabRow = frame(tray, "Bar", 2)
	local tabs = frame(tabRow, "Tabs", 2)
	tabs.Size = UDim2.fromScale(1, 1)
	local tabList = centredList(tabs, 12, true)
	local function arrow(parent: Instance, k: string): TextButton
		local b = RumbleArt.chevron(parent, k, UDim2.fromOffset(52, 52), function()
			on.nav(k)
		end)
		b.ZIndex = 4
		return b
	end
	local prev, next = arrow(tabRow, "left"), arrow(tabRow, "right")
	prev.AnchorPoint, next.AnchorPoint = Vector2.new(0, 0.5), Vector2.new(1, 0.5)

	-- the target plaque (PBP2): the focused option's page in a recessed slot, its dots, chevrons at its ends; a tap on
	-- it chooses. Its pages are built at the step's draw and only restyled by point, so a swap never rebuilds it.
	local picker = RumbleArt.panel(bottom, UDim2.fromOffset(580, 170))
	picker.Name, picker.AnchorPoint = "Picker", Vector2.new(0.5, 1)
	local pickHit = Instance.new("TextButton")
	pickHit.Name, pickHit.BackgroundTransparency, pickHit.Text, pickHit.Size = "Hit", 1, "", UDim2.fromScale(1, 1)
	pickHit.ZIndex = 1
	pickHit.Parent = picker
	local inner = RumbleArt.slot(picker, UDim2.new())
	inner.Name, inner.AnchorPoint, inner.ZIndex = "Inner", Vector2.new(0.5, 0), 2
	local pages = frame(inner, "Pages", 2)
	pages.Position, pages.Size = UDim2.fromOffset(10, 6), UDim2.new(1, -20, 1, -12)
	local dots = frame(picker, "Dots", 3)
	dots.AnchorPoint, dots.Position, dots.Size =
		Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -6), UDim2.new(0.74, 0, 0, 24)
	centredList(dots, 4, true)
	local count = Style.small(dots, "", 13, C.muted, UDim2.fromOffset(0, 20))
	count.AutomaticSize, count.LayoutOrder, count.ZIndex = Enum.AutomaticSize.X, 999, 3
	local pickPrev, pickNext = arrow(picker, "left"), arrow(picker, "right")
	pickPrev.AnchorPoint, pickNext.AnchorPoint = Vector2.new(0, 0.5), Vector2.new(1, 0.5)

	-- the fan (PBP5): cards over the bar, big chevrons outside its ends when some are out of its window of seven
	local fan = frame(bottom, "Fan", 2)
	fan.AnchorPoint = Vector2.new(0.5, 1)
	local less, more = arrow(fan, "left"), arrow(fan, "right")
	less.AnchorPoint, more.AnchorPoint = Vector2.new(1, 0.5), Vector2.new(0, 0.5)
	less.Position, more.Position = UDim2.new(0, -8, 0.6, 0), UDim2.new(1, 8, 0.6, 0)
	less.ZIndex, more.ZIndex = 40, 40
	local ring = frame(root, "Ring", 12) -- the fan's and won panel's cursor: a pulsing gold edge
	ring.Position, ring.Size = UDim2.fromOffset(-7, -7), UDim2.new(1, 14, 1, 14)
	Style.round(ring, 17)
	TweenService:Create(Style.stroke(ring, N.gold, 4), PULSE, { Transparency = 0.6 }):Play()
	ring.Parent = nil

	-- the prompt: a cream tab on the top edge of the topmost part, sized from its words (the fan's caption is wider)
	local prompt = Instance.new("Frame")
	prompt.Name, prompt.AnchorPoint, prompt.BackgroundTransparency, prompt.ZIndex =
		"Prompt", Vector2.new(0.5, 0.5), 1, 30
	RumbleArt.piece(prompt, "tab")
	local promptText = Style.text(prompt, "", 17, C.ink, UDim2.fromScale(1, 1))
	promptText.TextXAlignment, promptText.TextWrapped, promptText.ZIndex = Enum.TextXAlignment.Center, false, 31
	prompt.Parent = bottom

	local back = RumbleArt.button(root, "BACK", function()
		on.back()
	end, "tab", UDim2.fromOffset(96, 48))
	back.AnchorPoint, back.TextSize = Vector2.new(1, 1), 16
	back:SetAttribute("Sound", "close")

	-- the won/lost panel
	local over = frame(layer, "RumbleOver", 10)
	over.Size, over.Visible = UDim2.fromScale(1, 1), false
	local box = RumbleArt.panel(over, UDim2.fromOffset(640, 380))
	box.AnchorPoint, box.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local head = frame(box, "Head", 2)
	centredList(head, 12, true)
	local title = Style.text(head, "", 34, C.ink, UDim2.fromOffset(0, 44))
	title.AutomaticSize, title.TextWrapped, title.LayoutOrder, title.ZIndex = Enum.AutomaticSize.X, false, 1, 2
	local grade = Style.chip(head, "", C.gold)
	grade.LayoutOrder, grade.ZIndex = 2, 2
	local line = Style.text(box, "", 18, C.muted, UDim2.new())
	line.TextXAlignment, line.ZIndex = Enum.TextXAlignment.Center, 2
	local offers = frame(box, "Offers", 2)
	centredList(offers, 12, true).VerticalAlignment = Enum.VerticalAlignment.Bottom
	local buttons = frame(box, "Buttons", 2)
	centredList(buttons, 14, true)
	local panelEntries: { Entry } = {}
	local panelBuilt: { Instance } = {}
	local panelFits: { () -> () } = {}

	local function L()
		return if small then PHONE else DESK
	end

	-- The fan round its cursor (PBP5): its card in the middle, raised and bigger, up to three a side fanning out and
	-- down, each overlapping its neighbour a little; the rest hidden behind the chevrons.
	local function layFan(instant: boolean)
		local n = #fanList
		less.Visible, more.Visible = false, false
		if n == 0 then
			return
		end
		local f = math.clamp(fanAt, 1, n)
		local first, last = math.max(1, f - 3), math.min(n, f + 3)
		local function width(i: number): number
			return entries[fanList[i]].gui.Size.X.Offset * (if i == f then 1.1 else 1)
		end
		local xs, half = { [f] = 0 }, L().w / 2
		for _, dir in { -1, 1 } do
			local x, to = 0, if dir < 0 then first else last
			for i = f + dir, to, dir do
				x += dir * (width(i - dir) + width(i)) / 2 * (1 - OVERLAP)
				xs[i] = x
			end
			local room = half - width(to) / 2 -- a side that would pass the fan's end squeezes in
			if math.abs(x) > room then
				for i = f + dir, to, dir do
					xs[i] *= room / math.abs(x)
				end
			end
		end
		local lift = L().lift
		for i, k in fanList do
			local e = entries[k]
			local g = e.gui
			if i < first or i > last then
				g.Visible = false
				continue
			end
			local d = math.abs(i - f)
			local to =
				UDim2.new(0.5, math.round(xs[i]), 1, -math.floor(if d == 0 then lift else lift / 2 * (1 - d * d / 10)))
			g.ZIndex = if d == 0 then 30 else 20 - d
			if instant or not g.Visible then
				g.Position = to
			else
				TweenService:Create(g, QUICK, { Position = to }):Play()
			end
			g.Visible = true
			if e.scale then
				TweenService:Create(e.scale, QUICK, { Scale = if d == 0 then 1.1 else 1 }):Play()
			end
		end
		less.Visible, more.Visible = first > 1, last < n
		ring.Parent = entries[fanList[f]].gui
	end

	local function layout()
		local s = L()
		local chipsOn = mode == "chips"
		-- a phone shows the step bar on the chip steps only, so a close-up stays clear above the plaque and the fan
		local barOn = barStates ~= nil and not (small and not chipsOn)
		-- the prompt sits on the top edge of the topmost part: that part gets half its height of room on top
		local room = if promptOn and mode ~= "fan" then math.floor(s.prompt / 2) + 2 else 0
		local trayRoom = if chipsOn then room else 0
		local trayH = if chipsOn then trayRoom + s.chips + s.bar + 16 elseif barOn then s.bar + 12 else 0
		tray.Visible, tray.Size = trayH > 0, UDim2.fromOffset(s.w, trayH)
		chipRow.Visible = chipsOn
		chipRow.Position, chipRow.Size = UDim2.fromOffset(0, trayRoom + 6), UDim2.new(1, 0, 0, s.chips)
		chipList.Padding, tabList.Padding = UDim.new(0, s.gap), UDim.new(0, s.tabGap)
		tabRow.Visible = barOn
		tabRow.Position, tabRow.Size = UDim2.new(0, 0, 1, -(s.bar + 6)), UDim2.new(1, 0, 0, s.bar)
		for _, a in { prev, next } do
			a.Visible, a.Size = mode ~= "picker", UDim2.fromOffset(s.chev, s.chev) -- (the plaque has its own)
		end
		prev.Position, next.Position = UDim2.new(0, 14, 0.5, 0), UDim2.new(1, -14, 0.5, 0)
		local y = trayH
		picker.Visible = mode == "picker"
		if picker.Visible then
			picker.Size = UDim2.fromOffset(s.pickW, s.picker + room)
			picker.Position = UDim2.new(0.5, 0, 1, -(y + 10))
			local dotsH = if small then 18 else 24
			inner.Position = UDim2.new(0.5, 0, 0, room + 8)
			inner.Size = UDim2.new(1, -2 * (s.chev + 14), 1, -(room + 8 + dotsH + 12)) -- clear of the chevrons and dots
			dots.Size = UDim2.new(0.74, 0, 0, dotsH)
			for _, a in { pickPrev, pickNext } do
				a.Size = UDim2.fromOffset(s.chev, s.chev)
			end
			pickPrev.Position, pickNext.Position = UDim2.new(0, 14, 0.45, 0), UDim2.new(1, -14, 0.45, 0)
			y += 10 + s.picker + room
		end
		fan.Visible = mode == "fan"
		if fan.Visible then
			fan.Size, fan.Position = UDim2.fromOffset(s.w, s.fan), UDim2.new(0.5, 0, 1, -y)
			less.Size, more.Size =
				UDim2.fromOffset(s.chev + 12, s.chev + 12), UDim2.fromOffset(s.chev + 12, s.chev + 12)
			y += s.fan
		end
		bottom.Size = UDim2.fromOffset(s.w, y)
		bottom.Position = UDim2.new(0.5, 0, 1, if small then -6 else -12)

		prompt.Visible = promptOn and y > 0
		promptText.TextSize = s.text
		local w = if mode == "fan"
			then (if small then 460 else 640)
			else TextService:GetTextSize(promptText.Text, s.text, Enum.Font.FredokaOne, Vector2.new(4000, 100)).X + 44
		prompt.Size, prompt.Position = UDim2.fromOffset(w, s.prompt), UDim2.new(0.5, 0, 1, -y)

		local go = if small then 104 else 150
		back.Visible = backOn and mode ~= "none"
		back.Size = if small then UDim2.fromOffset(76, 44) else UDim2.fromOffset(96, 48)
		back.Position = if mode == "review"
			then UDim2.new(1, -(s.goX + go + 14 + (if small then 110 else 140) + 12), 1, -s.goY)
			else UDim2.new(0.5, -s.w / 2 - 10, 1, if small then -6 else -12)
		for _, fit in fits do
			fit()
		end
		if mode == "fan" then
			layFan(true)
		end
	end

	local function forget()
		ring.Parent = nil
		for _, g in built do
			g:Destroy()
		end
		table.clear(built)
		table.clear(fits)
		table.clear(fanList)
		Style.clear(chipRow)
		Style.clear(tabs)
		Style.clear(pages)
		for _, d in dots:GetChildren() do
			if d ~= count and d:IsA("GuiObject") then
				d:Destroy()
			end
		end
	end

	local function choose(k: number)
		local e = entries[k]
		if e then
			Style.sound(if e.gui:GetAttribute("Kind") == "off" then "denied" else "press")
			task.spawn(e.o.fn)
		end
	end
	local function tap(k: number)
		if k ~= focus then
			Style.sound("hover")
			on.point(k)
		else
			choose(k)
		end
	end
	pickHit.Activated:Connect(function()
		if mode == "picker" then
			choose(focus)
		end
	end)

	-- A chip on the tray: a recessed slot button in a holder whose UIScale is the cursor's 1.06.
	local function chip(o: Option, k: number): Entry
		local which = if o.kind == "item" or o.kind == "none" then "item" else "move"
		local holder = frame(chipRow, `Chip{k}`, 2)
		holder.LayoutOrder = k
		local scale = Instance.new("UIScale")
		scale.Name, scale.Parent = "Focus", holder
		local b = RumbleArt.button(holder, "", o.fn, "slot", UDim2.fromScale(1, 1), o.off ~= nil)
		b.Name = o.text
		local name = RumbleCards.text(b, o.text, 17)
		name.TextXAlignment, name.TextTruncate = Enum.TextXAlignment.Left, Enum.TextTruncate.AtEnd
		local boxes: Frame? = nil
		if o.boxes then
			local row = frame(b, "Boxes", 2)
			Style.list(row, 3, true)
			for _ = 1, o.boxes do
				local sq = Style.frame(row, UDim2.fromScale(1, 1), o.colour or C.accent)
				sq.SizeConstraint, sq.ZIndex = Enum.SizeConstraint.RelativeYY, 3
				Style.round(sq, 2)
				Style.stroke(sq, C.ink, 1.5)
			end
			boxes = row
		end
		local tag: Frame? = nil
		if o.tag then
			local t = Style.frame(b, UDim2.new(), C.sand)
			t.AnchorPoint, t.ZIndex = Vector2.new(1, 0), 2
			Style.round(t, 8)
			Style.stroke(t, C.ink, 1.5)
			local words = RumbleCards.text(t, o.tag, 14, C.ink)
			words.Size, words.ZIndex = UDim2.fromScale(1, 1), 3
			tag = t
		end
		local sub: TextLabel? = nil
		if o.sub then -- MIN_TEXT, wrapped in whole lines and cut short rather than spill off the face
			local s = RumbleCards.text(b, o.sub, Style.MIN_TEXT, C.muted)
			s.TextScaled, s.TextSize = false, Style.MIN_TEXT
			s.TextXAlignment, s.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
			s.TextTruncate = Enum.TextTruncate.AtEnd
			sub = s
		end
		table.insert(fits, function()
			local size = (if small then CHIP_PHONE else CHIP)[which]
			holder.Size = UDim2.fromOffset(size.X, size.Y)
			-- what a move hits also shows on a phone; other subs are desk only (an item's needs two lines there)
			local subOn = sub ~= nil and (not small or o.kind == "move")
			local w, top = size.X - 2 * FACE, if small then 14 else 19
			local tagW = if tag then (if small then 30 else 36) else 0
			if tag then
				tag.Position, tag.Size = UDim2.fromOffset(size.X - FACE, FACE), UDim2.fromOffset(tagW, top)
			end
			-- alone, the name fills the face; with more, it is the top line and the rest follow down to the bevel
			local y = FACE + (if subOn or boxes then top else size.Y - 2 * FACE)
			name.Position, name.Size = UDim2.fromOffset(FACE, FACE), UDim2.fromOffset(w - tagW - 4, y - FACE)
			y += 2
			if boxes then
				local h = if small then 8 else 10
				boxes.Position, boxes.Size = UDim2.fromOffset(FACE, y), UDim2.fromOffset(w, h)
				y += h + 3
			end
			if sub then
				sub.Visible = subOn
				sub.Position, sub.Size = UDim2.fromOffset(FACE, y), UDim2.fromOffset(w, size.Y - FACE - y)
			end
		end)
		return { o = o, gui = b, look = "chip", button = b, scale = scale }
	end

	-- The step bar: ATTACK / ITEM / CARD in their states (labels only: Back is how to go back).
	local function steps(states: { string })
		local s = L()
		for k, name in STEPS do
			local t = RumbleArt.tab(tabs, name, states[k], UDim2.fromOffset(s.tabW, s.tabH), if small then 15 else 18)
			t.LayoutOrder = k
		end
	end

	-- A page of the plaque: the focused foe's or ally's name, health and line, in the recessed slot.
	local function page(o: Option, k: number): Entry
		local p = frame(pages, `Page{k}`, 2)
		p.Size, p.Visible = UDim2.fromScale(1, 1), false
		local ally = o.kind == "ally"
		local left = 0
		if ally and o.art then
			local view = Portrait.new(p, o.art, { background = C.cardHi, zoom = 0.9, rainbow = o.rainbow })
			view.Position, view.Size, view.SizeConstraint, view.ZIndex =
				UDim2.fromScale(0, 0.02), UDim2.fromScale(0.82, 0.82), Enum.SizeConstraint.RelativeYY, 3
			Style.stroke(view, C.ink, 2)
			left = 0.24
		end
		local name = RumbleCards.text(p, string.upper(o.text), if ally then 26 elseif small then 22 else 30)
		if ally then
			place(name, left, 0, 1 - left, 0.4)
			name.TextXAlignment = Enum.TextXAlignment.Left
		else
			place(name, 0, 0, 1, 0.38)
			name.TextXAlignment = Enum.TextXAlignment.Center
		end
		if o.rank then -- a boss or an elite, on the plaque's corner (the ENEMY TEAM panel's tag before)
			local boss = o.rank == "BOSS"
			local r = Style.chip(p, o.rank, if boss then C.bad else C.gold, if boss then WHITE else C.ink)
			r.AnchorPoint, r.Position, r.ZIndex = Vector2.new(1, 0), UDim2.fromScale(1, 0), 3
			r.Size, r.TextSize = UDim2.fromOffset(0, 20), 12
		end
		if o.hp then
			local track, fill = bar(p, if ally then C.good else C.bad)
			if ally then
				place(track, left, 0.44, 0.5, 0.16)
			else
				place(track, 0.08, 0.44, 0.62, 0.16)
			end
			fill.Size = UDim2.fromScale(math.clamp(o.hp[1] / math.max(1, o.hp[2]), 0, 1), 1)
			local nums = RumbleCards.text(p, `{o.hp[1]}/{o.hp[2]}`, 13, C.muted)
			nums.FontFace = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.ExtraBold)
			nums.TextXAlignment = Enum.TextXAlignment.Left
			local at = if ally then left + 0.53 else 0.72
			place(nums, at, 0.4, 1 - at, 0.24)
		end
		local low = frame(p, "Line", 2)
		if ally then
			place(low, left, 0.68, 1 - left, 0.3)
		else
			place(low, 0, 0.66, 1, 0.32)
		end
		local lowList = Style.list(low, 6, true)
		lowList.VerticalAlignment = Enum.VerticalAlignment.Center
		lowList.HorizontalAlignment = if ally then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center
		if o.sub then
			local s =
				Style.small(low, o.sub, if ally then 13 elseif small then 12 else 14, C.ink, UDim2.fromOffset(0, 18))
			s.AutomaticSize, s.TextWrapped, s.ZIndex = Enum.AutomaticSize.X, false, 3
		end
		if o.tag then
			local t = Style.chip(low, o.tag, C.gold)
			t.Size, t.TextSize, t.LayoutOrder, t.ZIndex = UDim2.fromOffset(0, 18), 12, 2, 3
		end
		local dot = Instance.new("TextButton")
		dot.Name, dot.BackgroundTransparency, dot.Text, dot.ZIndex = `Dot{k}`, 1, "", 3
		dot.Size, dot.LayoutOrder = UDim2.fromOffset(22, 22), k
		local face = Style.frame(dot, UDim2.fromOffset(14, 14), C.sand)
		face.Name, face.AnchorPoint, face.Position, face.ZIndex =
			"Face", Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 4
		Style.round(face, 7)
		Style.stroke(face, C.ink, 2)
		dot.Parent = dots
		dot.Activated:Connect(function()
			tap(k)
		end)
		return { o = o, gui = dot, look = "page", page = p, dot = face }
	end

	-- An empty card's place in the fan: NO CARD, SELL A CARD, UNSELL. Its slot's Face is the cursor's edge.
	local function slotTile(o: Option): Frame
		local f = RumbleArt.slot(fan, UDim2.new())
		f.Name = "Tile"
		local side = if small then 6 else FACE -- the rim is about 6.5 wide; a phone tile needs room for STAMINA
		local words = RumbleCards.text(f, o.text, 17, C.ink)
		words.Position, words.Size = UDim2.new(0, side, 0.12, 0), UDim2.new(1, -2 * side, 0.42, 0)
		if o.sub then -- a darker leaf than the cards' ribbons: plain green on the cream face is too faint
			local s = RumbleCards.text(f, o.sub, 15, C.good:Lerp(C.ink, 0.35))
			s.Position, s.Size = UDim2.new(0, side, 0.56, 0), UDim2.new(1, -2 * side, 0.3, 0)
		end
		return f
	end

	-- A card (or an empty place) in the fan; a tap points, a second chooses.
	local function fanCard(o: Option, k: number): Entry
		local g: Frame = if o.card
			then RumbleCards.face(fan, o.card, {
				art = o.art,
				title = o.title,
				off = o.off,
				chosen = o.chosen,
				sell = o.sell,
				compact = small,
			})
			else slotTile(o)
		g.Name, g.AnchorPoint, g.Visible = `Card{k}`, Vector2.new(0.5, 1), false
		g.Parent = fan
		table.insert(built, g)
		local scale = Instance.new("UIScale")
		scale.Name, scale.Parent = "Focus", g
		local hit = Instance.new("TextButton")
		hit.Name, hit.BackgroundTransparency, hit.Text, hit.Size, hit.ZIndex = "Hit", 1, "", UDim2.fromScale(1, 1), 20
		hit.Parent = g
		hit.Activated:Connect(function()
			tap(k)
		end)
		local card = o.card
		table.insert(fits, function()
			local size = if card
				then RumbleCards.size(card, small)
				elseif small then Vector2.new(67, 93)
				else Vector2.new(96, 134)
			g.Size = UDim2.fromOffset(size.X, size.Y)
		end)
		table.insert(fanList, k)
		return { o = o, gui = g, look = "card", scale = scale }
	end

	-- The GO coin (PBP6): the painted gold coin, gently pulsing while it can go.
	local function coin(o: Option): Entry
		local holder = frame(root, "Go", 3)
		holder.AnchorPoint = Vector2.new(1, 1)
		table.insert(built, holder)
		local throb = Instance.new("UIScale")
		throb.Parent = holder
		if not o.off then
			TweenService:Create(throb, PULSE, { Scale = 1.05 }):Play()
		end
		local b = RumbleArt.goCoin(holder, o.fn, o.off ~= nil)
		if o.off then -- its right edge on the coin's, so on a phone it stays clear of the meter too
			local why = Style.chip(holder, o.off, C.bad, WHITE)
			why.AnchorPoint, why.Position, why.ZIndex = Vector2.new(1, 1), UDim2.new(1, 0, 0, -10), 4
		end
		table.insert(fits, function()
			local s = L()
			local d = if small then 104 else 150
			holder.Size, holder.Position = UDim2.fromOffset(d, d), UDim2.new(1, -s.goX, 1, -s.goY)
			Style.radius(b, d / 2) -- the cursor's white edge round the coin, not a square
			b.TextSize = if small then 40 else 58
		end)
		return { o = o, gui = b, look = "coin", button = b }
	end

	local function change(o: Option): Entry
		local b = RumbleArt.button(root, o.text, o.fn, "tab", UDim2.fromOffset(140, 60))
		b.AnchorPoint, b.TextWrapped, b.ZIndex = Vector2.new(1, 1), true, 3
		table.insert(built, b)
		table.insert(fits, function()
			local s = L()
			local go = if small then 104 else 150
			b.Size = if small then UDim2.fromOffset(110, 48) else UDim2.fromOffset(140, 60)
			b.Position, b.TextSize = UDim2.new(1, -(s.goX + go + 14), 1, -s.goY), if small then 14 else 17
		end)
		return { o = o, gui = b, look = "button", button = b }
	end

	local function draw(v: MenuView, opt: Opt)
		forget()
		entries, focus, active, fanAt, fresh = {}, 0, "menu", 1, true
		mode = MODE[v.step] or "none"
		promptOn = v.prompt ~= nil and v.prompt ~= ""
		promptText.Text = v.prompt or ""
		barStates, backOn = v.bar, v.back == true
		if v.bar then
			steps(v.bar)
		end
		for k, o in v.options do
			local e: Entry
			if o.gui then
				e = { o = o, gui = o.gui :: GuiObject, look = "gui" }
			elseif mode == "picker" then
				e = page(o, k)
			elseif mode == "fan" then
				e = fanCard(o, k)
			elseif o.kind == "go" then
				e = coin(o)
			elseif o.kind == "change" then
				e = change(o)
			else
				e = chip(o, k)
			end
			entries[k] = e
			opt(e.gui, o.fn, o.side, o.slot)
		end
		layout()
	end

	local function point(n: number)
		local list = if active == "panel" then panelEntries else entries
		local last = list[focus]
		if last and last.button and last.look == "chip" and not last.o.off then
			RumbleArt.set(last.button, "slot")
		end
		if last and last.scale and last.look == "chip" then
			TweenService:Create(last.scale, QUICK, { Scale = 1 }):Play()
		end
		focus = n
		local e = list[n]
		ring.Parent = nil -- only a card wears it; layFan or the offer below puts it back
		if e == nil then
			return
		end
		if e.look == "chip" and e.button and not e.o.off then
			RumbleArt.set(e.button, "tabon") -- gold: press this now
		end
		if e.look == "chip" and e.scale then
			TweenService:Create(e.scale, QUICK, { Scale = 1.06 }):Play()
		elseif e.look == "page" then
			local at, of = 0, 0
			for _, x in list do
				if x.look == "page" then
					of += 1
					local lit = x == e
					at = if lit then of else at;
					(x.page :: Frame).Visible = lit;
					(x.dot :: Frame).BackgroundColor3 = if lit then C.ink else C.sand
				end
			end
			count.Text = `{at} of {of}`
		elseif e.look == "card" then
			fanAt = table.find(fanList, n) or fanAt
			layFan(fresh)
			fresh = false
		elseif e.look == "offer" then
			ring.Parent = e.gui
		end
	end

	local function layPanel()
		local cards = #panelEntries > 0 and panelEntries[1].look == "offer"
		local w = if small then 560 else 640
		local h = if cards then (if small then 310 else 390) else (if small then 200 else 240)
		box.Size = UDim2.fromOffset(w, h)
		head.Position, head.Size = UDim2.fromOffset(0, 12), UDim2.new(1, 0, 0, if small then 34 else 46)
		title.TextSize = if small then 26 else 34
		title.Size = UDim2.fromOffset(0, if small then 32 else 44)
		line.Position = UDim2.fromOffset(20, if small then 48 else 62)
		line.Size, line.TextSize = UDim2.new(1, -40, 0, 22), if small then 15 else 18
		offers.Visible = cards
		offers.Position = UDim2.fromOffset(12, if small then 74 else 92)
		offers.Size = UDim2.new(1, -24, 0, if small then 160 else 222)
		buttons.AnchorPoint, buttons.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -14)
		buttons.Size = UDim2.new(1, -24, 0, 52)
		for _, fit in panelFits do
			fit()
		end
	end

	local function panel(v: Panel?, opt: Opt)
		ring.Parent = nil
		for _, g in panelBuilt do
			g:Destroy()
		end
		table.clear(panelBuilt)
		table.clear(panelFits)
		panelEntries = {}
		if v == nil then
			over.Visible, active = false, "menu"
			return
		end
		over.Visible, active, focus = true, "panel", 0
		title.Text, line.Text = v.title, v.line
		grade.Visible, grade.Text = v.chip ~= nil, v.chip or ""
		for k, o in v.options do
			local e: Entry
			if o.gui then
				e = { o = o, gui = o.gui :: GuiObject, look = "gui" }
			elseif o.kind == "offer" and o.card then
				local card = o.card
				local holder = frame(offers, `Offer{k}`, 2)
				holder.LayoutOrder = k
				table.insert(panelBuilt, holder)
				local g = RumbleCards.face(holder, card, {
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
				local fn = o.fn
				hit.Activated:Connect(function()
					Style.sound("press")
					task.spawn(fn)
				end)
				table.insert(panelFits, function()
					local size = RumbleCards.size(card, small)
					local lift = if o.chosen then 20 else 0
					holder.Size = UDim2.fromOffset(size.X, size.Y + 20)
					g.Size, g.Position = UDim2.fromOffset(size.X, size.Y), UDim2.new(0.5, 0, 1, -lift)
				end)
				e = { o = o, gui = g, look = "offer" }
			else
				local art = if o.kind == "leave" then "tab" else "tabon"
				local b = RumbleArt.button(buttons, o.text, o.fn, art, UDim2.fromOffset(200, 52), o.off ~= nil)
				b.LayoutOrder = k
				table.insert(panelBuilt, b)
				table.insert(panelFits, function()
					b.Size = UDim2.fromOffset(
						if o.kind == "leave" then 150 else (if small then 170 else 210),
						if small then 44 else 52
					)
					b.TextSize = if small then 17 else 20
				end)
				e = { o = o, gui = b, look = "button", button = b }
			end
			panelEntries[k] = e
			opt(e.gui, o.fn, o.side, o.slot)
		end
		layPanel()
	end

	local function compact(phone: boolean)
		if phone == small then
			return
		end
		small = phone
		layout()
		layPanel()
	end

	layout()
	layPanel()
	return { root = root, over = over, draw = draw, point = point, panel = panel, compact = compact }
end

return RumbleMenu
