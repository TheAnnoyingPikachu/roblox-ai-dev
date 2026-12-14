--!strict
-- Rumble Turns' boards (STATION-258, 263 and 268, decisions 0163 and 0164): the stage pill at the top and the press
-- strip down the left while a turn plays (a tile a team animal, the one pressing lit). YOUR CHAIN and the stamina are
-- RumbleMenu's (the HUD v2 boards). The pill is drawn in board px in a scaled frame of its own (as RumbleMenu's), the
-- strip in design units. A strip tile is made once a team slot for the battle, with its portrait, and only re-laid
-- after, so a redraw makes no ViewportFrame. Display only: HudRumble decides.
--
-- API (side 1 is the team):
--   RumblePlan.new(layer): Board
--   board.pill, board.team       the stage pill (in the scaled frame; HudRumble's film title reads its bottom) and the
--                                press strip (in `layer`)
--   board.battle(b)              a new battle: forgets the last one's tiles (the next `plan` makes them)
--   board.stage(s)               "Level 1/10 · Wave 1/2 · Turn 1"; a phone shows "Level 1 · Wave 1/2 · Turn 1" (no
--                                "Level" when it would pass 340)
--   board.plan(rows?)            the press strip (rows in team order, the `active` one lit, `hitBy` ringed berry, a
--                                fallen one faded); nil hides it (planning)
--   board.compact(phone, k, W, H)   the layout: k board px a design unit (the scaled frame), W x H the HUD root
--   board.reset()                the battle closed: every tile gone

local TextService = game:GetService("TextService")
local Style = require(script.Parent:WaitForChild("Style"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local RumbleArt = require(script.Parent:WaitForChild("RumbleArt"))

local C = Style.C
local WHITE = Color3.new(1, 1, 1)
local CENTRE_Y = Enum.VerticalAlignment.Center

export type PlanRow = {
	slot: number,
	name: string,
	asset: string,
	coat: string?,
	hp: number,
	maxHp: number,
	state: string, -- "fallen" | "planned"
	active: boolean?,
	hitBy: boolean?,
}
export type Stage = {
	level: number,
	levels: number,
	wave: number,
	waves: number,
	turn: number,
	title: string?, -- in place of the level and the wave (the intro's battles have neither)
	land: string?, -- the region's land (a desk's: a phone has no room)
	timed: boolean?, -- its turns run against a clock, which stands over the pill (decision 0186)
}
export type Board = {
	pill: Frame,
	team: Frame,
	battle: (b: any) -> (),
	stage: (s: Stage) -> (),
	clock: (seconds: number?) -> (),
	plan: (rows: { PlanRow }?) -> (),
	compact: (phone: boolean, k: number, W: number, H: number) -> (),
	reset: () -> (),
}

type Row = { card: Frame, edge: Frame, ring: UIStroke, pic: ViewportFrame, order: TextLabel, tag: TextLabel }

local RumblePlan = {}

local function width(s: string, size: number): number
	return TextService:GetTextSize(s, size, Enum.Font.FredokaOne, Vector2.new(4000, 200)).X
end

local function frame(parent: Instance, name: string): Frame
	local f = Instance.new("Frame")
	f.Name, f.BackgroundTransparency, f.BorderSizePixel = name, 1, 0
	f.Parent = parent
	return f
end

-- A horizontal list as wide as what it holds, centred on its height.
local function strip(parent: Instance, gap: number): Frame
	local f = frame(parent, "Strip")
	f.AutomaticSize = Enum.AutomaticSize.X
	Style.list(f, gap, true).VerticalAlignment = CENTRE_Y
	return f
end

local function words(parent: Instance, size: number, colour: Color3, small: boolean?): TextLabel
	local l = if small
		then Style.small(parent, "", size, colour, UDim2.fromOffset(0, size + 4))
		else Style.text(parent, "", size, colour, UDim2.fromOffset(0, size + 4))
	l.AutomaticSize, l.TextWrapped = Enum.AutomaticSize.X, false
	return l
end

-- A ring just outside a tile for the animal pressing (gold) or the one a dodge is aimed at (berry).
local function edge(card: Frame): (Frame, UIStroke)
	local f = frame(card, "Edge")
	f.Visible, f.ZIndex = false, 3
	f.Position, f.Size = UDim2.fromOffset(-4, -4), UDim2.new(1, 8, 1, 8)
	Style.round(f, 17)
	return f, Style.stroke(f, C.gold, 4)
end

function RumblePlan.new(layer: Frame): Board
	local small = false
	local k, W = 1, 1280
	local F = W / k

	-- the board's own scaled frame: board px inside, k design units a px
	local root = frame(layer, "RumbleBoard")
	root.Size = UDim2.fromScale(1, 1)
	local scale = Instance.new("UIScale")
	scale.Parent = root

	-- the stage pill
	local pill = frame(root, "RumbleStage")
	RumbleArt.piece(pill, "tab")
	local pillRow = strip(pill, 10)
	pillRow.AnchorPoint, pillRow.Position = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, -2)
	pillRow.Size, pillRow.ZIndex = UDim2.fromOffset(0, 24), 1
	local where = words(pillRow, 19, C.ink)
	where.LayoutOrder = 1
	local lastStage: Stage? = nil
	-- the turn clock (decision 0186), centred over the pill
	local timer = frame(root, "RumbleClock")
	RumbleArt.piece(timer, "tab")
	timer.Visible = false
	local time = words(timer, 19, C.ink)
	time.Size, time.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center

	-- the press strip
	local team = frame(layer, "RumblePlan")
	team.Visible = false
	local teamLayout = Style.list(team, 6)
	local rows: { [number]: Row } = {}
	local listed: { PlanRow } = {}

	local function newRow(d: PlanRow): Row
		local card = RumbleArt.slot(team, UDim2.fromOffset(64, 64))
		card.Name = `Slot{d.slot}`
		local e, ring = edge(card)
		local pic = Portrait.new(card, d.asset, {
			size = UDim2.fromOffset(52, 52),
			background = C.cardHi,
			zoom = 0.9,
			coat = d.coat,
		})
		pic.ZIndex, pic.BackgroundTransparency = 1, 1 -- the animal stands in the slot's recess
		local order = Style.text(card, "", 14, C.ink, UDim2.fromOffset(24, 24))
		order.Name, order.BackgroundColor3, order.BackgroundTransparency = "Order", C.sand, 0
		order.Position, order.TextXAlignment, order.ZIndex = UDim2.fromOffset(-7, -7), Enum.TextXAlignment.Center, 4
		Style.round(order, 14)
		Style.stroke(order, C.ink, 2)
		local tag = Style.small(card, "", 12, WHITE, UDim2.new(1, 0, 0, 14))
		tag.AnchorPoint, tag.Position = Vector2.new(0, 1), UDim2.new(0, 0, 1, -3)
		tag.TextXAlignment, tag.TextWrapped, tag.TextTruncate, tag.ZIndex =
			Enum.TextXAlignment.Center, false, Enum.TextTruncate.AtEnd, 4
		tag.TextStrokeColor3, tag.TextStrokeTransparency = C.ink, 0
		return { card = card, edge = e, ring = ring, pic = pic, order = order, tag = tag }
	end

	local function layRow(r: Row, d: PlanRow)
		local fallen = d.state == "fallen"
		local lit = d.active == true or d.hitBy == true -- the press's animal, or the one a dodge is aimed at
		local s = if small then (if lit then 60 else 48) else (if lit then 84 else 64)
		r.card.Size, r.card.LayoutOrder = UDim2.fromOffset(s, s), d.slot
		RumbleArt.fade(r.card, if fallen then 0.45 elseif not lit then 0.35 else 0)
		r.pic.ImageTransparency = if fallen or not lit then 0.45 else 0
		local inset = if small then 6 else 8 -- the slot's painted rim shows round it
		r.pic.Position, r.pic.Size = UDim2.fromOffset(inset, inset), UDim2.new(1, -2 * inset, 1, -2 * inset)
		r.order.Text = tostring(d.slot) -- numbered by team slot, the order the animals act in
		r.tag.Visible = not small
		r.tag.Text = string.match(d.name, "(%S+)$") or d.name -- (the tile is lit: no " (active)", RUM-26)
		r.edge.Visible = lit
		r.ring.Color = if d.hitBy then C.bad else C.gold
	end

	local function placeTeam()
		team.Position = if small then UDim2.fromOffset(6, 6) else UDim2.fromOffset(16, 16)
		local h, w = 0, 0
		for _, d in listed do
			local r = rows[d.slot]
			if r then
				h += r.card.Size.Y.Offset + teamLayout.Padding.Offset
				w = math.max(w, r.card.Size.X.Offset)
			end
		end
		team.Size = UDim2.fromOffset(w, math.max(0, h - teamLayout.Padding.Offset))
	end

	local function plan(list: { PlanRow }?)
		team.Visible = list ~= nil
		if list == nil then
			return
		end
		listed = list
		for _, d in list do
			local r = rows[d.slot] or newRow(d)
			rows[d.slot] = r
			layRow(r, d)
		end
		placeTeam()
	end

	local function stage(s: Stage)
		lastStage = s
		local size = if small then 14 else 19
		local text = if s.title -- (the intro's battles are one wave and no level: decision 0167 J)
			then `{s.title} · Turn {s.turn}`
			elseif small then `Level {s.level} · Wave {s.wave}/{s.waves} · Turn {s.turn}`
			else `Level {s.level}/{s.levels} · Wave {s.wave}/{s.waves} · Turn {s.turn}`
		if s.land and not small then
			text = `{s.land} · {text}`
		end
		if small and width(text, size) + 24 > 340 then -- (too long for a phone's top)
			text = `Wave {s.wave}/{s.waves} · Turn {s.turn}`
		end
		where.Text, where.TextSize, where.Size = text, size, UDim2.fromOffset(0, size + 4)
		local w = width(text, size) + 24
		local x, y, tall
		if small then
			-- a phone: up in Roblox's top bar, whose middle is free, to leave the field clear (the owner, 2026-12-14)
			x = W / 2 - w / 2
			y, tall = if s.timed then -28 else -50, if s.timed then 32 else 38
		else
			w = math.max(360, w)
			x, y, tall = F / 2 - w / 2, if s.timed then 44 else 10, 48
		end
		pill.Size, pill.Position = UDim2.fromOffset(w, tall), UDim2.fromOffset(x, y)
		local tw, th = if small then 72 else 104, if small then 26 else 36
		time.TextSize = if small then 15 else 21
		timer.Size, timer.Position = UDim2.fromOffset(tw, th), UDim2.fromOffset(x + (w - tw) / 2, y - th - 2)
	end

	-- What is left of the turn being planned (nil: no clock is running for it), red for the last ten seconds.
	local function clock(seconds: number?)
		timer.Visible = seconds ~= nil
		if seconds == nil then
			return
		end
		local text = string.format("%d:%02d", seconds // 60, seconds % 60)
		if time.Text ~= text then
			time.Text = text
			time.TextColor3 = if seconds <= 10 then C.bad else C.ink
		end
	end

	local function reset()
		for _, r in rows do
			r.card:Destroy()
		end
		table.clear(rows)
		listed = {}
		team.Visible = false
	end

	local function compact(phone: boolean, scaleBy: number, w: number, _h: number)
		small, k, W = phone, scaleBy, w
		F = W / k
		root.Size, scale.Scale = UDim2.fromScale(1 / k, 1 / k), k
		plan(if team.Visible then listed else nil)
		if lastStage then
			stage(lastStage :: Stage)
		end
	end

	return {
		pill = pill,
		team = team,
		battle = function(_b: any)
			reset()
		end,
		stage = stage,
		clock = clock,
		plan = plan,
		compact = compact,
		reset = reset,
	}
end

return RumblePlan
