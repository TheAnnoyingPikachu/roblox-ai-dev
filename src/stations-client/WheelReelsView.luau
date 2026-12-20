--!strict
-- The reels of a Wheel Duel round a person plays (decision 0199, P5b): the two strips of cards (the move reel and the
-- effect reel) on the deck under the stage, with the tap that stops each, the REDRAW and LOCK IN that follow, and the
-- power panel that comes first for an animal with power to spend. Plain boxes and text, as v5's own reel panels are;
-- only the card faces are art in v5 and they are placeholders here. The rules (`WheelDuelRules`) do the judging: a reel
-- is a pure function of the seconds since it was released, so this keeps its own copy of what each reel is doing (a
-- tap is `at` seconds on the reel's clock, and the card it lands on is the rules') and reads `run` only when asked to
-- open, never between: the run is already at the end of the batch the stage is still playing.
-- `WheelPlay` owns the deck this sits on, steps `step` every frame and hands it the keys.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local W = require(Shared:WaitForChild("WheelDuelRules"))
local WheelShow = require(Shared:WaitForChild("WheelShow"))
local Look = require(Shared:WaitForChild("WheelCardLook"))
local Kit = require(script.Parent:WaitForChild("WheelHudKit"))
local Style = require(script.Parent:WaitForChild("Style"))

local N = Style.N
local K = W.K
local FONT = Enum.Font.FredokaOne
local STRIP_W, STRIP_H, STRIP_Y = 475, 125, 48 -- a panel of the boards' deck (608 x 160 on the 1280 board)
local GUARD = 0.25 -- seconds after a roll lands that REDRAW and LOCK IN ignore a press (v5: 0.25)
local TICK = 0.09 -- seconds between two ticks of a spinning reel

local LEVEL = { Color3.fromRGB(255, 210, 60), Color3.fromRGB(255, 122, 168), Color3.fromRGB(196, 166, 255) }
local TARGET_WORD =
	{ foe = "hits a foe", ally = "helps an ally", self = "works on itself", none = "does nothing" } :: { [string]: string }

type Reel = {
	ids: { string },
	pos0: number,
	speed: number,
	state: string, -- "spin" | "stopped"
	t0: number, -- the clock when it was released
	from: number, -- where it was tapped, and the slot it settles on, and the clock it was tapped at
	tgt: number,
	stopT: number,
}
type Strip = { kind: string, panel: Kit.Panel, cards: { Kit.Card }, centre: number }

export type View = {
	root: Frame,
	open: (run: any, phase: string, now: number) -> (),
	step: (now: number) -> (),
	key: (k: string, now: number) -> (),
	close: () -> (),
}

local WheelReelsView = {}

local function text(parent: Instance, s: string, size: number, colour: Color3, at: Vector2, dim: Vector2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Font, l.TextSize, l.Text, l.TextColor3 = 1, FONT, size, s, colour
	l.Position, l.Size, l.TextWrapped = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(dim.X, dim.Y), true
	Style.outline(l)
	l.Parent = parent
	return l
end

local function paint(c: Kit.Card, kind: string, id: string)
	if c.id == id then
		return
	end
	c.id = id
	local row = if kind == "move" then W.MOVES[id] else W.CARDS[id]
	if row ~= nil then
		Kit.paint(c, kind, row)
	end
end

-- Where a reel is on its own clock at `now`, and whether it has come to rest.
local function posOf(r: Reel, now: number): (number, boolean)
	if r.state == "spin" then
		return r.pos0 + r.speed * (now - r.t0), false
	end
	return WheelShow.slide(r.from, r.tgt, r.speed, now - r.stopT)
end

function WheelReelsView.new(
	parent: Instance,
	submit: (input: any) -> (),
	name: (side: string, i: number) -> string
): View
	local root = Instance.new("Frame")
	root.Name, root.Size, root.BackgroundTransparency, root.Visible = "Reels", UDim2.fromOffset(1000, 220), 1, false
	root.Parent = parent
	local line1 = text(root, "", 22, N.gold, Vector2.new(200, 0), Vector2.new(600, 28))
	local line2 = text(root, "", 14, Color3.fromRGB(221, 208, 245), Vector2.new(200, 28), Vector2.new(600, 20))

	-- the strips: a plum panel each, the middle card in a gold frame
	local strips = Instance.new("Frame")
	strips.Size, strips.BackgroundTransparency = UDim2.fromOffset(1000, 220), 1
	strips.Parent = root
	local list: { Strip } = {}
	for k, kind in { "move", "effect" } do
		local panel = Kit.panel(
			strips,
			if kind == "move" then "MOVE" else "EFFECT",
			Vector2.new(if k == 1 then 19 else 506, STRIP_Y),
			Vector2.new(STRIP_W, STRIP_H)
		)
		local cards: { Kit.Card } = {}
		for i = 1, 9 do
			cards[i] = Kit.card(panel.root)
		end
		Kit.marker(panel.root, UDim2.new(0.5, 0, 0.5, 4)) -- the card it lands on is the one in the gold
		list[k] = { kind = kind, panel = panel, cards = cards, centre = -1e9 }
	end
	local tapArea = Instance.new("TextButton") -- a tap anywhere on the strips stops the reel
	tapArea.Position, tapArea.Size = UDim2.fromOffset(0, STRIP_Y - 2), UDim2.fromOffset(1000, STRIP_H + 4)
	tapArea.BackgroundTransparency, tapArea.Text, tapArea.AutoButtonColor, tapArea.ZIndex = 1, "", false, 60
	tapArea.Parent = strips

	-- the power panel
	local choose = Instance.new("Frame")
	choose.Size, choose.BackgroundTransparency, choose.Visible = UDim2.fromOffset(1000, 220), 1, false
	choose.Parent = root
	local picks: { TextButton } = {}

	-- the buttons
	local function button(s: string, x: number, w: number, kind: string, onClick: () -> ()): TextButton
		local b = Style.button(root, s, onClick, kind, UDim2.fromOffset(w, 44))
		b.AnchorPoint, b.Position, b.Visible = Vector2.new(0.5, 0), UDim2.fromOffset(x, 174), false
		return b
	end

	local run: any = nil
	local phase, key = "", ""
	local reels: { [string]: Reel } = {}
	local pick = 1 -- the power level selected
	local readyAt = 0 -- the clock when REDRAW and LOCK IN take presses
	local lastTick = 0
	local now0 = 0

	local function send(input: any)
		submit(input)
	end
	local function tap(now: number)
		if phase ~= "spin" then
			return
		end
		local r = if reels.move.state == "spin" then reels.move else reels.effect
		if r.state ~= "spin" then
			return
		end
		local at = now - r.t0
		if at < K.reel.TAP_GUARD then
			return
		end
		at = WheelShow.tapAt(at, run)
		r.state, r.from, r.stopT = "stopped", r.pos0 + r.speed * at, r.t0 + at
		r.tgt = math.ceil(r.from) + K.reel.LAND_AHEAD
		local both = reels.move.state ~= "spin" and reels.effect.state ~= "spin"
		Style.sound("hatch_land")
		send({ t = "stop", at = at })
		if both then
			phase = "landing" -- (until the rules say the roll stands: a redraw is left, or it locks itself)
		end
	end
	tapArea.InputBegan:Connect(function(i: InputObject)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			tap(os.clock())
		end
	end)

	local redrawMove = button("REDRAW MOVE", 230, 220, "night", function()
		if now0 >= readyAt and phase == "landed" then
			send({ t = "redraw", which = "move" })
		end
	end)
	local redrawCard = button("REDRAW CARD", 470, 220, "night", function()
		if now0 >= readyAt and phase == "landed" then
			send({ t = "redraw", which = "effect" })
		end
	end)
	local lock = button("LOCK IN", 760, 240, "gold", function()
		if now0 >= readyAt and phase == "landed" then
			send({ t = "lock" })
		end
	end)
	local spinIt: TextButton
	local unleash: TextButton
	local function answerChoose(input: any)
		if phase ~= "choose" or now0 < readyAt then
			return
		end
		phase = "" -- (the run is already past this roller: nothing here reads it until the next ask)
		choose.Visible, spinIt.Visible, unleash.Visible = false, false, false
		line1.Text, line2.Text = "", ""
		send(input)
	end
	spinIt = button("SPIN INSTEAD", 330, 260, "night", function()
		answerChoose({ t = "spin" })
	end)
	unleash = button("UNLEASH", 700, 340, "gold", function()
		answerChoose({ t = "special", level = pick })
	end)

	local function paintPicks()
		local u = run.me[run.cur.unit]
		local have = W.powerLevel(u)
		for i, b in picks do
			local sp = W.SPECIALS[u.kit .. i]
			local on = i == pick
			b.TextColor3 = if i <= have then LEVEL[i] else N.muted
			b.BackgroundTransparency = if i <= have then 0.1 else 0.5
			local stroke = b:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color, stroke.Thickness = if on then N.gold else N.edge, if on then 5 else 2
			end
			b.Text = if i <= have then `LV{i}\n{sp.name}` else `LV{i}\nneeds {i * K.power.LEVEL}`
		end
		unleash.Text = `UNLEASH LEVEL {pick}!`
	end
	for i = 1, K.power.LEVELS do
		local b = Instance.new("TextButton")
		b.Size, b.Position, b.AnchorPoint =
			UDim2.fromOffset(280, 100), UDim2.fromOffset(190 + (i - 1) * 310, 56), Vector2.new(0.5, 0)
		b.BackgroundColor3, b.Font, b.TextSize, b.AutoButtonColor = N.glass, FONT, 22, false
		Style.round(b, 14)
		Style.stroke(b, N.edge, 2)
		b.Parent = choose
		b.Activated:Connect(function()
			if phase == "choose" and i <= W.powerLevel(run.me[run.cur.unit]) then
				pick = i
				paintPicks()
			end
		end)
		picks[i] = b
	end

	-- keep the reels' own copy of one roll
	local function sync(now: number, fresh: boolean)
		for _, slot in { "move", "effect" } do
			local src = run.reels[slot]
			local mine = reels[slot]
			if src.state == "spin" then
				if fresh or mine == nil or mine.state ~= "spin" then
					reels[slot] = {
						ids = src.ids,
						pos0 = src.pos0,
						speed = src.speed,
						state = "spin",
						t0 = now,
						from = 0,
						tgt = 0,
						stopT = 0,
					}
				end
			elseif fresh or mine == nil or mine.state == "spin" then -- (a stop this view never saw: at rest)
				reels[slot] = {
					ids = src.ids,
					pos0 = src.pos0,
					speed = src.speed,
					state = "stopped",
					t0 = 0,
					from = src.tgt,
					tgt = src.tgt,
					stopT = -10,
				}
			end
		end
	end

	local function open(r: any, ph: string, now: number)
		run, phase, now0, root.Visible = r, ph, now, true
		local who = name("me", r.cur.unit)
		for _, b in { redrawMove, redrawCard, lock, spinIt, unleash } do
			b.Visible = false
		end
		if ph == "choose" then
			strips.Visible, choose.Visible = false, true
			local have = W.powerLevel(r.me[r.cur.unit])
			pick = have
			paintPicks()
			line1.Text, line1.TextColor3 = `{who} HAS POWER!`, N.gold
			line2.Text = "Spend power on a guaranteed special, or spin as usual."
			spinIt.Visible, unleash.Visible = true, true
			readyAt = now + GUARD
			return
		end
		strips.Visible, choose.Visible = true, false
		local k = `{r.fight}:{r.round}:{r.rollAt}`
		local fresh = k ~= key
		key = k
		sync(now, fresh)
		if fresh then
			for _, s in list do
				s.centre = -1e9
				for _, c in s.cards do
					c.id = ""
				end
			end
		end
		if ph == "spin" then
			line1.Text, line1.TextColor3 = `{who} rolls  ({r.rollAt} of {#r.rollOrder})`, N.gold
			line2.Text = if reels.move.state == "spin"
				then "TAP TO STOP THE MOVE REEL"
				else "TAP TO STOP THE EFFECT REEL"
			return
		end
		-- landed: the roll is in, and a redraw is left
		local move, card = r.cur.move, r.cur.card
		local amp = W.ampOf(move, card)
		line1.Text = if amp then `{who}: {move.name}  >  {amp.name}` else `{who}: {move.name}`
		line1.TextColor3 = if amp then N.gold else N.text
		line2.Text = `{card.name}: {TARGET_WORD[move.tgt] or ""}`
			.. (if card.qadd > 0 then `  ·  +{card.qadd} QTE` else "")
		readyAt = now + GUARD
		redrawMove.Visible, redrawCard.Visible, lock.Visible = true, true, true
	end

	local function step(now: number)
		now0 = now
		if not root.Visible or not strips.Visible then
			return
		end
		for _, s in list do
			local r = reels[s.kind]
			if r then
				local pos = posOf(r, now)
				local base = math.floor(pos + 0.5)
				if base ~= s.centre then -- (the head says what the card in the gold does)
					local id = WheelShow.slotId(r.ids, base)
					local row = if s.kind == "move" then W.MOVES[id] else W.CARDS[id]
					s.panel.rule.Text = if row then Look.head(s.kind, row) else ""
				end
				for k, c in s.cards do
					local i = base + k - 5
					local d = i - pos
					local offset, scale, alpha = Look.at(d)
					paint(c, s.kind, WheelShow.slotId(r.ids, i))
					c.zoom.Scale = scale
					c.rule.Visible = math.abs(d) < 0.5
					c.group.Position = UDim2.new(0.5, offset, 0.5, 4)
					c.group.GroupTransparency, c.group.ZIndex = 1 - alpha, 20 - math.floor(math.abs(d) * 3)
				end
				if r.state == "spin" and base ~= s.centre and now - lastTick > TICK then
					lastTick = now
					Style.sound("hatch_tick")
				end
				s.centre = base
			end
		end
		if phase == "spin" and reels.move.state ~= "spin" then
			line2.Text = "TAP TO STOP THE EFFECT REEL"
		end
	end

	return {
		root = root,
		open = open,
		step = step,
		key = function(k: string, now: number)
			now0 = now
			if phase == "spin" and k == "go" then
				tap(now)
			elseif phase == "landed" and now >= readyAt then
				if k == "go" then
					send({ t = "lock" })
				elseif k == "r" then
					send({ t = "redraw", which = "move" })
				elseif k == "c" then
					send({ t = "redraw", which = "effect" })
				end
			elseif phase == "choose" then
				local n = tonumber(k)
				if n and n <= W.powerLevel(run.me[run.cur.unit]) then
					pick = n
					paintPicks()
				elseif k == "go" then
					answerChoose({ t = "special", level = pick })
				elseif k == "s" then
					answerChoose({ t = "spin" })
				end
			end
		end,
		close = function()
			run, phase, key, root.Visible = nil, "", "", false
		end,
	}
end

return WheelReelsView
