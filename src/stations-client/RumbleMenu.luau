--!strict
-- Rumble Turns' planning menu (STATION-258, decision 0163; the play-by-play concepts PBP1-6): the bottom area of
-- Pokemon-style steps in cream sand and ink. A prompt pill on top; a strip of chips, the target picker or the fanned
-- cards; the command bar  ‹ MOVES · ITEMS · YOUR CARDS · GUARD ›; BACK at its left; in review the big GO coin and
-- CHANGE PLAN; and the won/lost panel. It only builds and places: HudRumble decides every option and what it does.
--
-- API (design units):
--   RumbleMenu.new(layer, on): Menu
--       on.back()     the BACK button          on.nav(k)  "left" / "right": the ‹ › arrows of the bar, picker and fan
--       on.point(n)   a tap on a fan card or picker dot that is not the cursor's only points to it (a second tap chooses)
--   menu.root         a full-size Frame holding the whole planning menu: HudRumble shows it while planning, and it is
--                     the keys' gate (with menu.over)
--   menu.over         the full-size Frame of the won/lost panel
--   menu.draw(v, opt) builds step v.step's options and registers each, in v.options order, with
--                     opt(gui, fn, side?, slot?), so option k is R.opts[k] (R.opts must be empty first). Every draw
--                     makes fresh guis (HudRumble's opt connects MouseEnter, so a reused gui would gain one a draw),
--                     except an option's own `gui` (the meter's RUMBLE!, UNLEASH and LATER), registered as it is.
--                     A tap on a chip, tab or button chooses at once (its fn); a fan card or picker dot points first.
--   menu.point(n)     the cursor's look, called after HudRumble's white edge: a chip or tab in gold and a little bigger,
--                     the picker's page and dots, the fan re-laid round card n (raised, x1.1, a pulsing gold ring), a
--                     won panel's card ringed
--   menu.panel(v?, opt)  the won/lost panel: v.title, v.line, v.chip ("Presses: A"), options in order: offer (cards,
--                     a tap toggles at once), then next / again (gold; `off` greys it), leave; registered like draw.
--                     nil hides it.
--   menu.compact(on)  the phone layout; re-lays what is drawn (a card's phone details, its small print and the
--                     CHAIN word, follow the next draw)
--
-- MenuView.step picks the layout: who, moves, items: chips on the tray (who has no bar); action: the four tabs are the
-- options; target, ally: the picker over the bar; hand, card: the fan over the bar, the prompt on its caption ribbon;
-- review: GO coin and CHANGE PLAN, strip and bar hidden; unleash: only the options' own guis. v.tab lights a tab
-- outside action, v.hand is the YOUR CARDS dot, v.card the pending act's card (a mini in the prompt).
-- Option kinds: unit, change, chip (chips); tab (action); foe, ally (picker); card, nocard, sell (fan); go, change
-- (review); offer, next, again, leave (panel). A chip with `boxes` is a move (press boxes in `colour`, `sub` its reach),
-- one without is an item (`tag` its uses, `sub` its about); a unit chip shows `art`, `tag` (its role, in `colour`) and
-- `hp` ({hp, maxHp}). A foe's page shows `hp`, `sub` (its next attack) and `tag` ("CARD"); an ally's `art`, `hp`,
-- `sub`. `off` greys an option (its fn should say why: a tap still runs it); `chosen` and `sell` mark a card.

local TweenService = game:GetService("TweenService")
local Style = require(script.Parent:WaitForChild("Style"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local RumbleCards = require(script.Parent:WaitForChild("RumbleCards"))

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
	chosen: boolean?,
	sell: number?,
	start: boolean?,
	gui: GuiObject?,
}
export type MenuView = {
	step: string,
	prompt: string?,
	tab: string?,
	options: { Option },
	selling: boolean?,
	card: any?,
	hand: number?,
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
	look: string, -- gui | chip | tab | page | card | coin | button | offer
	button: TextButton?,
	scale: UIScale?,
	page: Frame?,
	dot: Frame?,
}

local MODE = {
	who = "chips",
	moves = "chips",
	items = "chips",
	action = "bar",
	target = "picker",
	ally = "picker",
	hand = "fan",
	card = "fan",
	review = "review",
} :: { [string]: string }
local TABS = { "MOVES", "ITEMS", "YOUR CARDS", "GUARD" }
-- The bottom area's parts, desk and phone (spec C1). The fan is as tall as a focused ★★★ card (x1.1, raised) plus
-- half the caption, so the caption never covers the stars of the card under the cursor.
local DESK = { w = 820, prompt = 34, chips = 72, picker = 120, pickW = 460, fan = 290, bar = 72, tabW = 150, tabH = 52 }
local PHONE = { w = 620, prompt = 26, chips = 52, picker = 96, pickW = 340, fan = 200, bar = 56, tabW = 112, tabH = 48 }
local CHIP = { unit = Vector2.new(190, 60), move = Vector2.new(180, 60), item = Vector2.new(200, 60) }
local CHIP_PHONE = { unit = Vector2.new(140, 44), move = Vector2.new(140, 44), item = Vector2.new(160, 44) }
local OVERLAP = 0.28 -- of a card's width, in the fan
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
	local step, mode = "", "none"
	local entries: { Entry } = {}
	local built: { Instance } = {} -- this draw's guis, gone at the next
	local fits: { () -> () } = {} -- re-size this draw's guis for the layout (compact)
	local fanList: { number } = {} -- the options in the fan, in order
	local fanAt = 1 -- the fan's cursor, a place in fanList
	local focus = 0
	local fresh = false -- the fan has not been pointed since it was drawn: lay it without sliding
	local active = "menu" -- or "panel": whose options point(n) reads
	local promptOn, promptMini = false, nil :: Frame?

	local root = frame(layer, "RumbleMenu")
	root.Size = UDim2.fromScale(1, 1)
	local bottom = frame(root, "Bottom")
	bottom.AnchorPoint, bottom.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -12)

	-- the tray: the chips over the command bar, one cream panel as in PBP1 and PBP3
	local tray = Style.panel(bottom, UDim2.fromOffset(820, 72))
	tray.Name, tray.AnchorPoint, tray.Position = "Tray", Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1)
	local chipRow = frame(tray, "Chips", 2)
	centredList(chipRow, 8, true)
	local tabRow = frame(tray, "Bar", 2)
	local tabs = frame(tabRow, "Tabs", 2)
	tabs.Size = UDim2.fromScale(1, 1)
	centredList(tabs, 10, true)
	local function arrow(parent: Instance, text: string, k: string): TextButton
		local b = Style.button(parent, text, function()
			on.nav(k)
		end, "ghost", UDim2.fromOffset(56, 56))
		b.TextSize, b.ZIndex = 34, 4
		b:SetAttribute("Sound", "hover")
		return b
	end
	local prev, next = arrow(tabRow, "‹", "left"), arrow(tabRow, "›", "right")
	prev.AnchorPoint, next.AnchorPoint = Vector2.new(0, 0.5), Vector2.new(1, 0.5)

	-- the target picker (PBP2): the focused option's page, its dots, ‹ › at its ends; a tap on it chooses
	local picker = Style.panel(bottom, UDim2.fromOffset(460, 120))
	picker.Name, picker.AnchorPoint = "Picker", Vector2.new(0.5, 1)
	local pickHit = Instance.new("TextButton")
	pickHit.Name, pickHit.BackgroundTransparency, pickHit.Text, pickHit.Size = "Hit", 1, "", UDim2.fromScale(1, 1)
	pickHit.ZIndex = 1
	pickHit.Parent = picker
	local pages = frame(picker, "Pages", 2)
	local dots = frame(picker, "Dots", 3)
	dots.AnchorPoint, dots.Position, dots.Size =
		Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -4), UDim2.new(0.74, 0, 0, 24)
	centredList(dots, 4, true)
	local count = Style.small(dots, "", 13, C.muted, UDim2.fromOffset(0, 20))
	count.AutomaticSize, count.LayoutOrder, count.ZIndex = Enum.AutomaticSize.X, 999, 3
	local pickPrev, pickNext = arrow(picker, "‹", "left"), arrow(picker, "›", "right")
	pickPrev.Position, pickNext.Position = UDim2.new(0, 10, 0.45, 0), UDim2.new(1, -10, 0.45, 0)
	pickPrev.AnchorPoint, pickNext.AnchorPoint = Vector2.new(0, 0.5), Vector2.new(1, 0.5)
	pickPrev.Size, pickNext.Size = UDim2.fromOffset(44, 56), UDim2.fromOffset(44, 56)

	-- the fan (PBP5): cards over the bar, « » when some are out of its window of seven
	local fan = frame(bottom, "Fan", 2)
	fan.AnchorPoint = Vector2.new(0.5, 1)
	local less, more = arrow(fan, "«", "left"), arrow(fan, "»", "right")
	less.AnchorPoint, more.AnchorPoint = Vector2.new(0, 1), Vector2.new(1, 1)
	less.Position, more.Position = UDim2.new(0, -8, 1, -40), UDim2.new(1, 8, 1, -40)
	less.ZIndex, more.ZIndex = 40, 40
	local ring = frame(root, "Ring", 12) -- the fan's and won panel's cursor: a pulsing gold edge
	ring.Position, ring.Size = UDim2.fromOffset(-7, -7), UDim2.new(1, 14, 1, 14)
	Style.round(ring, 17)
	TweenService:Create(Style.stroke(ring, N.gold, 4), PULSE, { Transparency = 0.6 }):Play()
	ring.Parent = nil

	-- the prompt: an ink pill on the top edge, or the fan's cream caption ribbon
	local prompt = Instance.new("Frame")
	prompt.Name, prompt.AnchorPoint, prompt.ZIndex = "Prompt", Vector2.new(0.5, 0.5), 30
	Style.round(prompt, 17)
	local promptEdge = Style.stroke(prompt, C.sand, 2)
	local promptPad = Instance.new("UIPadding")
	promptPad.PaddingLeft, promptPad.PaddingRight = UDim.new(0, 16), UDim.new(0, 16)
	promptPad.Parent = prompt
	centredList(prompt, 8, true)
	local promptText = Style.text(prompt, "", 15, C.sand, UDim2.fromOffset(0, 24))
	promptText.AutomaticSize, promptText.TextWrapped, promptText.ZIndex = Enum.AutomaticSize.X, false, 31
	prompt.Parent = bottom

	local back = Style.button(root, "BACK", function()
		on.back()
	end, "ghost", UDim2.fromOffset(76, 44))
	back.AnchorPoint, back.TextSize = Vector2.new(1, 1), 16
	back:SetAttribute("Sound", "close")

	-- the won/lost panel
	local over = frame(layer, "RumbleOver", 10)
	over.Size, over.Visible = UDim2.fromScale(1, 1), false
	local box = Style.panel(over, UDim2.fromOffset(640, 380))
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

	-- The fan round its cursor: at most seven, overlapping, the cursor's raised and bigger; the rest hidden.
	local function layFan(instant: boolean)
		local n = #fanList
		less.Visible, more.Visible = false, false
		if n == 0 then
			return
		end
		local f = math.clamp(fanAt, 1, n)
		local first = math.max(1, f - 3)
		local last = math.min(n, first + 6)
		first = math.max(1, last - 6)
		local total = 0
		for i = first, last do
			local w = entries[fanList[i]].gui.Size.X.Offset
			total += if i < last then w * (1 - OVERLAP) else w
		end
		local base, raise = if small then 14 else 24, if small then 22 else 34
		local x = -total / 2
		for i, k in fanList do
			local e = entries[k]
			local g = e.gui
			if i < first or i > last then
				g.Visible = false
				continue
			end
			local w = g.Size.X.Offset
			local d = math.abs(i - f)
			local to = UDim2.new(0.5, x + w / 2, 1, if d == 0 then -(base + raise) else -base + math.min(4 * d * d, 20))
			x += w * (1 - OVERLAP)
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
		local barOn = mode == "bar" or mode == "picker" or mode == "fan" or (chipsOn and step ~= "who")
		-- the prompt sits on the top edge of the topmost part: that part gets half its height of room on top
		local room = if promptOn and mode ~= "fan" then math.floor(s.prompt / 2) + 2 else 0
		local trayRoom = if mode == "chips" or mode == "bar" then room else 0
		local trayH = trayRoom + (if chipsOn then s.chips else 0) + (if barOn then s.bar else 0)
		tray.Visible = trayH > 0
		tray.Size = UDim2.fromOffset(s.w, trayH)
		chipRow.Visible, chipRow.Size = chipsOn, UDim2.new(1, 0, 0, s.chips)
		chipRow.Position = UDim2.fromOffset(0, trayRoom)
		tabRow.Visible = barOn
		tabRow.Position, tabRow.Size = UDim2.new(0, 0, 1, -s.bar), UDim2.new(1, 0, 0, s.bar)
		local arrowD = if small then 48 else 56
		prev.Size, next.Size = UDim2.fromOffset(arrowD, arrowD), UDim2.fromOffset(arrowD, arrowD)
		prev.Position, next.Position = UDim2.new(0, 8, 0.5, 0), UDim2.new(1, -8, 0.5, 0)
		Style.radius(prev, arrowD / 2)
		Style.radius(next, arrowD / 2)
		local y = trayH
		picker.Visible = mode == "picker"
		if picker.Visible then
			picker.Size = UDim2.fromOffset(s.pickW, s.picker + room)
			pages.Position, pages.Size = UDim2.fromOffset(58, room + 4), UDim2.new(1, -116, 1, -(room + 4 + 28)) -- clear of ‹ ›
			picker.Position = UDim2.new(0.5, 0, 1, -(y + 10))
			y += 10 + s.picker + room
		end
		fan.Visible = mode == "fan"
		if fan.Visible then
			fan.Size = UDim2.fromOffset(s.w, s.fan)
			fan.Position = UDim2.new(0.5, 0, 1, -y)
			y += s.fan
		end
		bottom.Size = UDim2.fromOffset(s.w, y)

		local caption = mode == "fan"
		prompt.Visible = promptOn and y > 0
		prompt.BackgroundColor3 = if caption then C.sand else C.ink
		promptEdge.Color, promptEdge.Thickness = if caption then C.ink else C.sand, if caption then 3 else 2
		promptText.TextColor3 = if caption then C.ink else C.sand
		promptText.TextSize = if small then 13 elseif caption then 17 else 15
		prompt.AutomaticSize = if caption then Enum.AutomaticSize.None else Enum.AutomaticSize.X
		prompt.Size = if caption
			then UDim2.fromOffset(if small then 460 else 640, s.prompt)
			else UDim2.fromOffset(0, s.prompt)
		prompt.Position = UDim2.new(0.5, 0, 1, -y)

		local go = if small then 104 else 150
		back.Visible = step ~= "who" and mode ~= "none"
		back.Size = if small then UDim2.fromOffset(68, 44) else UDim2.fromOffset(76, 44)
		back.Position = if mode == "review"
			then UDim2.new(1, -(40 + go + 14 + (if small then 110 else 140) + 12), 1, -40)
			else UDim2.new(0.5, -s.w / 2 - 10, 1, -12)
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
		if promptMini then
			(promptMini :: Frame):Destroy()
			promptMini = nil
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

	-- A chip on the tray: a ghost button in a holder whose UIScale is the cursor's 1.06.
	local function chip(o: Option, k: number): Entry
		local which = if o.kind == "unit" then "unit" elseif o.boxes then "move" else "item"
		local holder = frame(chipRow, `Chip{k}`, 2)
		holder.LayoutOrder = k
		local scale = Instance.new("UIScale")
		scale.Name, scale.Parent = "Focus", holder
		local b = Style.button(holder, "", o.fn, if o.off then "off" else "ghost", UDim2.fromScale(1, 1))
		b.Name = o.text
		local tag: Frame? = nil
		local sub: TextLabel? = nil
		local hpBack: Frame? = nil
		if o.kind == "change" then
			b.Text, b.TextWrapped = o.text, true
		elseif which == "unit" then
			if o.art then
				local view = Portrait.new(b, o.art, { background = C.cardHi, zoom = 0.9, rainbow = o.rainbow })
				view.AnchorPoint, view.Position, view.Size =
					Vector2.new(0, 0.5), UDim2.new(0, 6, 0.5, 0), UDim2.fromScale(0.74, 0.74)
				view.SizeConstraint, view.ZIndex = Enum.SizeConstraint.RelativeYY, 2
			end
			local name = RumbleCards.text(b, o.text, 17)
			place(name, 0.31, 0.06, 0.66, 0.42)
			name.TextXAlignment, name.TextTruncate = Enum.TextXAlignment.Left, Enum.TextTruncate.AtEnd
			if o.tag then
				local t = Style.frame(b, UDim2.new(), o.colour or C.muted)
				t.ZIndex = 2
				Style.round(t, 6)
				Style.stroke(t, C.ink, 1.5)
				place(t, 0.31, 0.54, 0.31, 0.32)
				local words = RumbleCards.text(t, o.tag, 12, WHITE)
				words.Size, words.ZIndex = UDim2.fromScale(1, 1), 3
				words.TextStrokeColor3, words.TextStrokeTransparency = C.ink, 0.25
				tag = t
			end
			if o.hp then
				local hpFill
				hpBack, hpFill = bar(b, C.good)
				hpFill.Size = UDim2.fromScale(math.clamp(o.hp[1] / math.max(1, o.hp[2]), 0, 1), 1)
			end
		else
			local name = RumbleCards.text(b, o.text, 17)
			name.TextXAlignment, name.TextTruncate = Enum.TextXAlignment.Left, Enum.TextTruncate.AtEnd
			place(name, 0.06, 0.06, if o.tag then 0.7 else 0.88, 0.42)
			if o.boxes then
				local row = frame(b, "Boxes", 2)
				place(row, 0.06, 0.52, 0.88, 0.17)
				Style.list(row, 3, true)
				for _ = 1, o.boxes do
					local sq = Style.frame(row, UDim2.fromScale(1, 1), o.colour or C.accent)
					sq.SizeConstraint, sq.ZIndex = Enum.SizeConstraint.RelativeYY, 3
					Style.round(sq, 2)
					Style.stroke(sq, C.ink, 1.5)
				end
			end
			if o.tag then
				local t = Style.frame(b, UDim2.new(), C.sand)
				t.ZIndex = 2
				Style.round(t, 8)
				Style.stroke(t, C.ink, 1.5)
				place(t, 0.76, 0.08, 0.18, 0.36)
				local words = RumbleCards.text(t, o.tag, 14, C.ink)
				words.Size, words.ZIndex = UDim2.fromScale(1, 1), 3
			end
			if o.sub then
				local s = RumbleCards.text(b, o.sub, 12, C.muted)
				s.TextXAlignment = Enum.TextXAlignment.Left
				place(s, 0.06, if o.boxes then 0.72 else 0.5, 0.88, if o.boxes then 0.24 else 0.46)
				sub = s
			end
		end
		table.insert(fits, function()
			local size = if o.kind == "change"
				then (if small then Vector2.new(120, 44) else Vector2.new(150, 60))
				else (if small then CHIP_PHONE else CHIP)[which]
			holder.Size = UDim2.fromOffset(size.X, size.Y)
			b.TextSize = if small then 14 else 16
			if sub then
				sub.Visible = not small
			end
			if tag and which == "unit" then
				tag.Visible = not small
			end
			if hpBack then
				if small or tag == nil then
					place(hpBack, 0.31, 0.62, 0.62, 0.16)
				else
					place(hpBack, 0.66, 0.62, 0.3, 0.16)
				end
			end
		end)
		return { o = o, gui = b, look = "chip", button = b, scale = scale }
	end

	-- A tab of the command bar; with no fn it is only the step's label (lit or not) and takes no input.
	local function tab(text: string, kind: string, fn: (() -> ())?, order: number, dot: string?): TextButton
		local b = Style.button(tabs, text, fn or function() end, kind, UDim2.fromOffset(150, 52))
		b.LayoutOrder, b.TextWrapped = order, true
		b:SetAttribute("Sound", "tab")
		b.Interactable = fn ~= nil
		if dot then
			Style.dot(b, dot)
		end
		table.insert(fits, function()
			local s = L()
			b.Size, b.TextSize = UDim2.fromOffset(s.tabW, s.tabH), if small then 15 else 18
		end)
		return b
	end

	-- A page of the picker: the focused foe's or ally's name, health and line.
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
		local name = RumbleCards.text(p, string.upper(o.text), if ally then 26 else 30)
		place(name, left, 0, 1 - left, 0.4)
		if not ally then
			name.TextXAlignment = Enum.TextXAlignment.Center
		else
			name.TextXAlignment = Enum.TextXAlignment.Left
		end
		if o.hp then
			local track, fill = bar(p, if ally then C.good else C.bad)
			place(track, left + (if ally then 0 else 0.06), 0.44, 0.5, 0.16)
			fill.Size = UDim2.fromScale(math.clamp(o.hp[1] / math.max(1, o.hp[2]), 0, 1), 1)
			local nums = RumbleCards.text(p, `{o.hp[1]}/{o.hp[2]}`, 13, C.muted)
			nums.FontFace = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.ExtraBold)
			nums.TextXAlignment = Enum.TextXAlignment.Left
			local at = left + (if ally then 0.53 else 0.59)
			place(nums, at, 0.4, 1 - at, 0.24)
		end
		local low = frame(p, "Line", 2)
		place(low, left, 0.68, 1 - left, 0.3)
		local lowList = Style.list(low, 6, true)
		lowList.VerticalAlignment = Enum.VerticalAlignment.Center
		lowList.HorizontalAlignment = if ally then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center
		if o.sub then
			local s = Style.small(low, o.sub, 13, C.ink, UDim2.fromOffset(0, 18))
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

	-- An empty card's place in the fan: NO CARD, SELL A CARD, UNSELL.
	local function slotTile(o: Option): Frame
		local f = Instance.new("Frame")
		f.Name, f.BackgroundTransparency = "Tile", 1
		Style.lip(f, 12)
		local face =
			Style.frame(f, UDim2.fromScale(1, 1), if o.kind == "sell" then C.sand:Lerp(C.good, 0.25) else C.sand)
		face.Name, face.ZIndex = "Face", 0
		Style.round(face, 12)
		Style.stroke(face, C.ink, 3)
		local inner = Style.frame(f, UDim2.new(1, -14, 1, -14), C.sand)
		inner.Position, inner.BackgroundTransparency, inner.ZIndex = UDim2.fromOffset(7, 7), 1, 1
		Style.round(inner, 8)
		Style.stroke(inner, C.ink, 2).Transparency = 0.6
		local words = RumbleCards.text(f, o.text, 17, C.ink)
		place(words, 0.1, 0.22, 0.8, 0.4)
		if o.sub then
			local s = RumbleCards.text(f, o.sub, 15, C.good)
			place(s, 0.1, 0.64, 0.8, 0.2)
			s.TextStrokeColor3, s.TextStrokeTransparency = C.ink, 0.6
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

	-- The GO coin (PBP6): gold, round, gently pulsing while it can go.
	local function coin(o: Option): Entry
		local holder = frame(root, "Go", 3)
		holder.AnchorPoint, holder.Position = Vector2.new(1, 1), UDim2.new(1, -40, 1, -40)
		table.insert(built, holder)
		local throb = Instance.new("UIScale")
		throb.Parent = holder
		if not o.off then
			TweenService:Create(throb, PULSE, { Scale = 1.05 }):Play()
		end
		local b = Style.button(holder, "GO", o.fn, if o.off then "off" else "primary", UDim2.fromScale(1, 1))
		local rim = frame(b, "Rim", 1)
		rim.Position, rim.Size = UDim2.fromOffset(9, 9), UDim2.new(1, -18, 1, -18)
		Style.round(rim, 80)
		Style.stroke(rim, C.gold:Lerp(WHITE, 0.55), 4)
		local shine = Instance.new("UIGradient")
		shine.Color = ColorSequence.new(WHITE, Color3.fromRGB(226, 196, 160))
		shine.Rotation = 90
		shine.Parent = b:FindFirstChild("Face")
		if o.off then
			local why = Style.chip(holder, o.off, C.bad, WHITE)
			why.AnchorPoint, why.Position, why.ZIndex = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 0, -10), 4
		end
		table.insert(fits, function()
			local d = if small then 104 else 150
			holder.Size = UDim2.fromOffset(d, d)
			Style.radius(b, d / 2)
			b.TextSize = if small then 40 else 58
		end)
		return { o = o, gui = b, look = "coin", button = b }
	end

	local function change(o: Option): Entry
		local b = Style.button(root, o.text, o.fn, "ghost", UDim2.fromOffset(140, 60))
		b.AnchorPoint, b.TextWrapped, b.ZIndex = Vector2.new(1, 1), true, 3
		table.insert(built, b)
		table.insert(fits, function()
			local go = if small then 104 else 150
			b.Size = if small then UDim2.fromOffset(110, 48) else UDim2.fromOffset(140, 60)
			b.Position, b.TextSize = UDim2.new(1, -(40 + go + 14), 1, -40), if small then 14 else 17
		end)
		return { o = o, gui = b, look = "button", button = b }
	end

	local function draw(v: MenuView, opt: Opt)
		forget()
		entries, focus, active, fanAt, fresh = {}, 0, "menu", 1, true
		step, mode = v.step, MODE[v.step] or "none"
		promptOn = v.prompt ~= nil and v.prompt ~= ""
		promptText.Text = v.prompt or ""
		if v.card then
			local mini = RumbleCards.mini(prompt, v.card)
			mini.LayoutOrder = 2
			local shrink = Instance.new("UIScale")
			shrink.Scale, shrink.Parent = 0.62, mini
			promptMini = mini
		end
		if mode ~= "bar" then -- the bar only shows which step this is
			for k, name in TABS do
				tab(
					name,
					if name == v.tab then "primary" else "ghost",
					nil,
					k,
					if name == "YOUR CARDS" and (v.hand or 0) > 0 then tostring(v.hand) else nil
				)
			end
		end
		for k, o in v.options do
			local e: Entry
			if o.gui then
				e = { o = o, gui = o.gui :: GuiObject, look = "gui" }
			elseif mode == "bar" then
				local b = tab(o.text, if o.off then "off" else "ghost", o.fn, k, o.tag)
				e = { o = o, gui = b, look = "tab", button = b }
			elseif mode == "picker" then
				e = page(o, k)
			elseif mode == "fan" then
				e = fanCard(o, k)
			elseif o.kind == "go" then
				e = coin(o)
			elseif o.kind == "change" and mode == "review" then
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
		if last and last.button and (last.look == "chip" or last.look == "tab") and not last.o.off then
			last.button.BackgroundColor3 = WHITE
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
		if (e.look == "chip" or e.look == "tab") and e.button and not e.o.off then
			e.button.BackgroundColor3 = C.accent -- gold: press this now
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
				local kind = if o.kind == "leave" then "ghost" elseif o.off then "off" else "primary"
				local b = Style.button(buttons, o.text, o.fn, kind, UDim2.fromOffset(200, 52))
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
