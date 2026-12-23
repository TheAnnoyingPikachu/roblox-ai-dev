--!strict
-- The intro (decisions 0116, 0158, 0170 and 0185): the Professor shows a new player round their ranch, then his two
-- bubbles over the Legion's castle, and his one battle
-- on loan, a Rumble battle with a lesson for each new thing in it. The loading cover holds the blurb before it
-- (LoadCover); HudTour walks the player on from the win. The server decides every step (StationIntro). Any finished
-- player may see the bubbles and the battle again from the Sound panel ("Replay the intro").
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local RumbleData = require(Shared:WaitForChild("RumbleData"))
local StationIntro = require(Shared:WaitForChild("StationIntro"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local ValleyMap = require(Shared:WaitForChild("ValleyMap"):WaitForChild("SelectMap"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local Style = require(script.Parent:WaitForChild("Style"))
local remotes = ReplicatedStorage:WaitForChild("StationsRemotes")
local request = remotes:WaitForChild("Request") :: RemoteFunction
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local C = App.C
local RARITY_COLOUR = App.RARITY_COLOUR
local REFUSED = App.REFUSED
local Hud = App.Hud
local screen = App.screen
local root = App.root
local show = App.show
local N = Style.N
local player = Players.LocalPlayer

-- Every word of the Professor, to edit here (decisions 0170 and 0185 list them): TOUR bubbles round the player's own
-- ranch, then two over the Legion's castle
local BUBBLES = {
	"Welcome to your ranch! I'm the Professor. This oasis is your new home, and your animals will live here.",
	"Eggs are how animals join you. You buy them at the egg stall, and they hatch in the Hatchery's nests.",
	"Your team walks this meadow. All your other animals rest in the Barn.",
	"Out in the valleys are six training grounds. Animals grow stronger there, even while you are away.",
	"But there's trouble. See that castle? The Shadow Legion holds it, and their knights are marching on the ranches.",
	"They are strong, but slow. Animals that fight together can beat them. You have none yet, so borrow mine!",
}
local TOUR = 4
local GROUND = 1 -- the training ground the fourth bubble looks at (StationConfig.STATIONS' order)
local WORDS = {
	name = "THE PROFESSOR",
	next = "Next",
	battle = "To battle",
	leave = "Leave replay",
	sure = "SURE?",
	title = "The Professor's lesson",
	replayed = "That was the replay: the eggs, the coins and the cards were given the first time",
	lessoned = "Well done! The Professor has nothing more to teach you about the Wheel",
}
-- What he says to a player who finished the intro on the card combat and is owed the Wheel's lesson (decision 0199, P13d)
local LESSON_BUBBLE =
	"The Shadow Legion fights differently now: on the Wheel! Borrow my team once more, and I'll show you how it spins."
local replaying = false -- the intro seen again (Hud.replayIntro): nothing is given a second time
local owed = false -- the replay is the Wheel's lesson a finished player is owed once (offerLesson), not a replay
local offered = false -- that lesson is offered once a session
local teach: any = nil -- S.teach, while the battle is on

-- Whether the loading cover is still up (its own Begin must not answer the bubble under it)
local function covered(): boolean
	local cover = player.PlayerGui:FindFirstChild("StationsLoading") :: ScreenGui?
	return cover ~= nil and cover.Enabled
end

-- Progress dots (decision 0170): where the player is in the whole intro, with a chime at each step done. 1 the
-- Professor, 2 the battle, then HudTour's steps.
local DOTS = 9
local reached = 0
function App.introDots(parent: Instance): (at: number) -> ()
	local row = Instance.new("Frame")
	row.Name, row.BackgroundTransparency, row.ZIndex = "Dots", 1, parent:IsA("GuiObject") and parent.ZIndex or 1
	row.AnchorPoint, row.Position, row.Size = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 8), UDim2.fromOffset(240, 18)
	local list = Style.list(row, 6, true)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.Parent = parent
	local dots: { TextLabel } = {}
	for k = 1, DOTS do
		local d = Instance.new("TextLabel")
		d.LayoutOrder, d.Size, d.BorderSizePixel = k, UDim2.fromOffset(18, 18), 0
		d.Font, d.TextSize, d.Text, d.ZIndex = Enum.Font.FredokaOne, 13, "", row.ZIndex
		Style.round(d, 9)
		Style.stroke(d, C.ink, 2)
		d.Parent = row
		dots[k] = d
	end
	return function(at: number)
		if at > reached then
			if reached > 0 then
				Style.sound("claim")
			end
			reached = at
		end
		for k, d in dots do
			d.BackgroundColor3 = if k < at then C.good elseif k == at then N.gold else C.sand
			d.Text, d.TextColor3 = if k < at then "✓" else "", Color3.new(1, 1, 1)
		end
	end
end

-- The Professor himself (decision 0185): the meerkat in his lab coat, `height` tall, wherever his words are. Nil
-- until his picture is uploaded (Style.ICONS.ui_professor). PICTURE is its width over its height.
local PICTURE = 316 / 558
function App.professor(parent: GuiObject, height: number): ImageLabel?
	if Style.image("ui_professor") == "" then
		return nil
	end
	local face = Style.icon(parent, "ui_professor", height)
	face.Name, face.ZIndex = "Professor", parent.ZIndex + 1
	face.Size = UDim2.fromOffset(math.floor(height * PICTURE), height)
	return face
end

-- The bubble: the Professor's words at the bottom of the screen while the camera looks round.
local offer = Style.panel(root, UDim2.fromOffset(620, 204))
offer.Name, offer.Visible, offer.ZIndex = "IntroBubble", false, 9
offer.AnchorPoint, offer.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -14)
offer:GetPropertyChangedSignal("Visible"):Connect(function() -- no stick or jump button over his words (decision 0183)
	GuiService.TouchControlsEnabled = not offer.Visible and S.openName == nil and not S.fighting
end)
local bubbleDots = App.introDots(offer)
Style.chip(offer, WORDS.name, C.accent).Position = UDim2.fromOffset(20, 30)
local says = Style.text(offer, "", 19, C.text, UDim2.new(1, -40, 0, 72))
says.Position, says.AutomaticSize, says.TextYAlignment =
	UDim2.fromOffset(20, 60), Enum.AutomaticSize.None, Enum.TextYAlignment.Top
local speaker = App.professor(offer, 170) -- standing on the bubble's top left
if speaker then
	speaker.AnchorPoint, speaker.Position = Vector2.new(0, 1), UDim2.fromOffset(6, 24)
end
local now = Style.chip(offer, "", C.cardHi) -- on the ranch: what stands at this stop right now
now.Position, now.ZIndex = UDim2.fromOffset(20, 152), 9
local team = Instance.new("Frame") -- the four on loan, under the last words
team.BackgroundTransparency, team.ZIndex, team.Visible = 1, 9, false
team.Position, team.Size = UDim2.fromOffset(20, 138), UDim2.fromOffset(240, 56)
Style.list(team, 8, true)
team.Parent = offer
for k, a in StationIntro.TEAM do
	local va = StationConfig.variant(a.s, a.v) :: any
	local view =
		Portrait.new(team, StationRules.assetOf(a.s, a.v), { size = UDim2.fromOffset(52, 52), background = C.cardHi })
	view.LayoutOrder = k
	Style.round(view, 12)
	Style.stroke(view, RARITY_COLOUR[va.rarity], 2)
end
local nextBtn = Style.button(offer, WORDS.next, function() end, "good", UDim2.fromOffset(220, 56))
nextBtn.AnchorPoint, nextBtn.Position, nextBtn.TextSize = Vector2.new(1, 1), UDim2.new(1, -18, 1, -10), 24
Style.radius(nextBtn, 18)
local space = Style.key(nextBtn, "Space")
space.AnchorPoint, space.Position = Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, 0)
local skip = Style.button(root, WORDS.leave, function() end, "ghost", UDim2.fromOffset(150, 46))
skip.Name, skip.Visible, skip.ZIndex, skip.TextSize = "IntroSkip", false, 9, 16
-- (LEAVE's corner, which a scripted battle leaves empty)
skip.AnchorPoint, skip.Position = Vector2.new(1, 0), UDim2.new(1, -12, 0, 12)
local skipPad = Instance.new("ImageLabel") -- the gamepad button that presses it
skipPad.BackgroundTransparency, skipPad.Size, skipPad.ZIndex = 1, UDim2.fromOffset(28, 28), 29
skipPad.AnchorPoint, skipPad.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0, 0.5)
skipPad.Image = UserInputService:GetImageForKeyCode(Enum.KeyCode.ButtonSelect)
skipPad.Parent = skip
local note = Style.pill(root, UDim2.fromOffset(560, 54), 16)
note.Name, note.Visible, note.ZIndex = "IntroNote", false, 7
note.AnchorPoint, note.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 60)
local noteText = Style.text(note, "", 17, C.text, UDim2.new(1, -28, 1, 0))
noteText.Position, noteText.TextXAlignment = UDim2.fromOffset(14, 0), Enum.TextXAlignment.Center
local noteFace = App.professor(note, 100) -- beside a lesson's card

-- The spotlight (SHANNON's pick for the lessons): when a lesson's thing to press is up, the field goes dark under
-- the HUD and the press cards, and a gold ring pulses round it. The presses wait (patient).
local spot = Instance.new("ScreenGui")
spot.Name, spot.ResetOnSpawn, spot.IgnoreGuiInset = "IntroSpot", false, true
spot.DisplayOrder = screen.DisplayOrder - 2 -- under the press cards (DisplayOrder - 1) and the HUD
local dim = Instance.new("Frame")
dim.Size, dim.BackgroundColor3, dim.BackgroundTransparency, dim.BorderSizePixel =
	UDim2.fromScale(1, 1), Color3.fromRGB(8, 4, 18), 1, 0
dim.Parent = spot
spot.Parent = player:WaitForChild("PlayerGui")
local over = Instance.new("ScreenGui")
-- under the top bar like the HUD: AbsolutePosition is in that space for every ScreenGui (seen in Studio)
over.Name, over.ResetOnSpawn, over.IgnoreGuiInset = "IntroRing", false, false
over.DisplayOrder = screen.DisplayOrder + 1
local ring = Instance.new("Frame")
ring.BackgroundTransparency, ring.Visible, ring.AnchorPoint = 1, false, Vector2.new(0.5, 0.5)
Style.round(ring, 18)
local ringEdge = Style.stroke(ring, N.gold, 5)
ring.Parent = over
over.Parent = spot.Parent
-- the field goes `dark` (0 to 1) round a gold ring on `target`, `pad` wider and taller than it (24 when not given)
local function lit(target: (GuiObject | Rect)?, dark: number, pad: number?)
	local goal = if target then 1 - dark else 1
	dim.BackgroundTransparency += (goal - dim.BackgroundTransparency) * 0.15
	ring.Visible = target ~= nil
	if target then
		local box = if typeof(target) == "Rect"
			then target
			else Rect.new(target.AbsolutePosition, target.AbsolutePosition + target.AbsoluteSize)
		local size = Vector2.new(box.Width, box.Height) + Vector2.one * (pad or 24)
		local middle = (box.Min + box.Max) / 2
		ring.Position, ring.Size = UDim2.fromOffset(middle.X, middle.Y), UDim2.fromOffset(size.X, size.Y)
		ringEdge.Transparency = 0.25 + 0.25 * math.sin(os.clock() * 6)
	end
end

local veil: { Frame } = {} -- above the battle (its layer is 25), under the lesson's card and Skip
for k = 1, 4 do
	local f = Instance.new("Frame")
	f.Name, f.Visible, f.Active, f.ZIndex = `IntroVeil{k}`, false, true, 26
	f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel = dim.BackgroundColor3, 0.5, 0
	f.Parent = root
	veil[k] = f
end
-- The veil over everything but `box` (in screen pixels, as AbsolutePosition is); nil: no veil.
local function shade(box: Rect?)
	for _, f in veil do
		f.Visible = box ~= nil
	end
	if box == nil then
		return
	end
	local w, h = root.Size.X.Offset, root.Size.Y.Offset
	local s = root.AbsoluteSize.X / math.max(w, 1) -- the HUD's scale
	-- (in whole design units, as a UDim's offset is: a size rounded apart from its position leaves a bright seam)
	local lo, hi = (box.Min - root.AbsolutePosition) / s, (box.Max - root.AbsolutePosition) / s
	local x0, y0 = math.floor(lo.X) - 8, math.floor(lo.Y) - 8
	local x1, y1 = math.ceil(hi.X) + 8, math.ceil(hi.Y) + 8
	veil[1].Position, veil[1].Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(w, math.max(y0, 0))
	veil[2].Position, veil[2].Size = UDim2.fromOffset(0, y1), UDim2.fromOffset(w, math.max(h - y1, 0))
	veil[3].Position, veil[3].Size = UDim2.fromOffset(0, y0), UDim2.fromOffset(math.max(x0, 0), y1 - y0)
	veil[4].Position, veil[4].Size = UDim2.fromOffset(x1, y0), UDim2.fromOffset(math.max(w - x1, 0), y1 - y0)
end
-- The box round `list`'s visible pieces.
local function boxOf(list: { Instance? }): Rect?
	local lo: Vector2?, hi: Vector2? = nil, nil
	for _, g in list do
		if g and g:IsA("GuiObject") and g.Visible then
			local a, z = g.AbsolutePosition, g.AbsolutePosition + g.AbsoluteSize
			lo = if lo then Vector2.new(math.min(lo.X, a.X), math.min(lo.Y, a.Y)) else a
			hi = if hi then Vector2.new(math.max(hi.X, z.X), math.max(hi.Y, z.Y)) else z
		end
	end
	return if lo and hi then Rect.new(lo, hi) else nil
end
-- The lessons (decisions 0167 J and 0170): the battle's lessons come in StationIntro.LESSONS' order: one card that
-- says one thing, the one control it is about left on (HudRumble asks `S.teach`; a veil dims the rest of the screen
-- and takes its clicks), and the battle waits. What each card says: `says` is up through the lesson, with the one
-- thing to do now under it (STEP); `press` is up while its press is on the stage.
local SAYS: { [string]: { says: string?, press: string? } } = {
	moves = { says = "Your turn! Give every animal a move." },
	tap = { press = "TAP! Press when the ring hits the gold." },
	stop = { press = "STOP! Press when the fire reaches the gold." },
	combo = { press = "COMBO! Press the three arrows in order." },
	mash = { press = "MASH! Press as fast as you can." },
	dodge = { press = "The Legion hits back! DODGE: press the arrow when the ring hits the gold." },
	hand = { says = "New: power cards!" },
	card = { says = "A ★ card costs 2 stamina. Big moves cost stamina too: the first is free." },
	chain = { says = "Every press that is not a Miss adds 1 to your chain. This card fires at 3." },
	guard = { says = "Guard: half damage, and the hits come here. Attackers Parry and Utility animals Rest." },
	item = { says = "Items are free. An animal uses one on top of its move or Guard." },
	heavy = { says = "Strong moves cost stamina and give something up. Each tile says what." },
	rumble = { says = "Great presses and cards fill the RUMBLE! meter. It is full: the whole team charges!" },
}
local STEP = {
	attack = "Pick ATTACK.",
	move = "Pick the first move.",
	foe = "Pick a foe to hit.",
	same = "Hit the same foe.",
	next = "Now the next animal: pick its picture, or press ›.",
	nextTap = "Now the next animal: pick its picture.", -- the phone layout has no ‹ ›
	done = "Everyone is ready. Press DONE.",
	go = "Press GO!",
	cards = "Pick CARDS.",
	star = "Pick the red Attack ★ card.",
	team = "Pick the %s.",
	guardTab = "Pick GUARD.",
	guard = "Pick the shield.",
	items = "Pick ITEMS.",
	pods = "Pick the Acacia Pods.",
	ally = "Pick who gets them.",
	strong = "Pick a stronger move.",
	rumble = "Press RUMBLE!",
}
local FREE = "Now you choose! Give every animal a move, then press GO." -- once every lesson is taught
local LESSON_WAIT = 120 -- seconds one lesson may hold the battle: then it is skipped, the rest still come

local function unteach()
	S.teach, teach = nil, nil
	note.Visible, ring.Visible = false, false
	shade(nil)
end

local function actOf(R: any, i: number): any
	for _, x in R.plan.acts do
		if x.unit == i then
			return x
		end
	end
	return nil
end
local function planned(a: any): boolean
	return a ~= nil and (a.kind == "guard" or (a.move ~= nil and a.target ~= nil))
end
local function foeIds(v: any, only: number?): { string }
	local out = {}
	for _, o in v.options do
		if string.sub(o.id, 1, 4) == "foe:" and (only == nil or o.id == `foe:{only}`) then
			table.insert(out, o.id)
		end
	end
	return out
end
-- A lesson's rails: the ids of what is left on now and the words for it; nil once the lesson is done.
-- Every standing animal in turn: ATTACK, the lightest move, its foe (`same`: the first animal's), ›; then DONE and GO.
local function everyone(v: any, R: any, same: boolean?): ({ string }, string)
	local left = 0
	for i, u in R.b.team do
		left += if u.hp > 0 and not planned(actOf(R, i)) then 1 else 0
	end
	if left == 0 then
		return { if v.content == "home" then "go" else "home" }, if v.content == "home" then STEP.go else STEP.done
	elseif planned(actOf(R, R.unit)) then
		local list = { "next" } -- › or the picture of any animal still without a move (QA sweep, PLAY-5)
		for i, u in R.b.team do
			if u.hp > 0 and not planned(actOf(R, i)) then
				table.insert(list, `team:{i}`)
			end
		end
		return list, if R.phone then STEP.nextTap else STEP.next
	elseif v.content == "foe" then
		local to: number? = nil
		for _, x in if same then R.plan.acts else {} do
			if x.target then
				to = x.target
				break
			end
		end
		local list = foeIds(v, to)
		if to == nil or #list == 0 then
			return foeIds(v, nil), STEP.foe
		end
		return list, STEP.same
	elseif v.content == "moves" then
		return { "move:1" }, STEP.move
	end
	return { "tab:moves" }, STEP.attack
end
-- The way to animal `i`'s menu from another's: its picture; nil when shown.
local function switchTo(R: any, i: number): ({ string }?, string?)
	if R.unit == i then
		return nil
	end
	return { `team:{i}` }, string.format(STEP.team, R.b.team[i].name)
end
-- The shown animal's Attack ★ card: CARDS, then that card (no lesson when it cannot be played).
local function cardRail(v: any, R: any): ({ string }?, string?)
	local a = actOf(R, R.unit)
	for _, c in R.b.hand do
		if c.suit == "attack" and c.stars == 1 and not (a and a.card == c.id) then
			if v.content ~= "cards" then
				for _, t in v.tabs do
					if t.key == "cards" and not t.off then
						return { "tab:cards" }, STEP.cards
					end
				end
				return nil
			end
			for _, o in v.options do
				if o.id == `card:{c.id}` and o.off == nil then
					return { o.id }, STEP.star
				end
			end
		end
	end
	return nil
end
local RAILS: { [string]: (v: any, R: any) -> ({ string }?, string?) } = {
	moves = function(v, R) -- the lightest moves, so the battle lasts until the card
		return everyone(v, R)
	end,
	hand = function(v)
		if v.content == "cards" then
			return nil
		end
		return { "tab:cards" }, STEP.cards
	end,
	card = cardRail,
	chain = function(v, R)
		return everyone(v, R, true)
	end,
	-- the Tortoise guards, then takes the Pods; the Jackal uses a move that costs stamina; then RUMBLE!
	guard = function(v, R)
		local a = actOf(R, 2)
		if a and a.kind == "guard" then
			return nil
		end
		local list, step = switchTo(R, 2)
		if list then
			return list, step
		elseif v.content == "guard" then
			return { "guard" }, STEP.guard
		end
		return { "tab:guard" }, STEP.guardTab
	end,
	item = function(v, R)
		for _, a in R.plan.acts do
			if a.item then
				return nil
			end
		end
		if v.content == "ally" then
			local list = {}
			for _, o in v.options do
				table.insert(list, o.id)
			end
			return list, STEP.ally
		elseif v.content == "items" then
			return { "item:1" }, STEP.pods
		end
		return { "tab:items" }, STEP.items
	end,
	heavy = function(v, R)
		local a = actOf(R, 1)
		if a and a.kind == "move" and (a.move or 0) > 1 and a.target then
			return nil
		end
		local list, step = switchTo(R, 1)
		if list then
			return list, step
		elseif v.content == "foe" then
			return foeIds(v, nil), STEP.foe
		elseif v.content == "moves" then
			return { "move:2", "move:3", "move:4" }, STEP.strong
		end
		return { "tab:moves" }, STEP.attack
	end,
	rumble = function(_, R)
		if R.plan.rumble or R.b.rumble < RumbleData.FULL then
			return nil
		end
		return { "rumble" }, STEP.rumble
	end,
}
local function deny()
	Style.sound("denied")
end
-- HudRumble's `S.teach` for the intro's battle: see its header.
local function teachOf(): any
	local lessons = StationIntro.LESSONS
	local T: any = { title = WORDS.title, at = 1, since = os.clock() }
	T.next = function()
		T.at += 1
		T.went, T.pressing, T.since = false, nil, os.clock()
	end
	-- the planning view `v` is about to be drawn: everything but the lesson's control is switched off
	T.plan = function(v: any, R: any)
		T.R, T.allowed, T.step = R, nil, nil
		while true do
			local id = lessons[T.at]
			if id == nil then -- every lesson taught: nothing is switched off
				return
			end
			local rail = RAILS[id]
			local list, step = nil, nil
			if rail and not T.went then
				list, step = rail(v, R)
			end
			if list then
				T.allowed, T.step = list, step
				local function off(what: string): boolean
					return table.find(list, what) == nil
				end
				for _, t in v.tabs do
					t.fn = if off(`tab:{t.key}`) then deny else t.fn
				end
				for _, group in { v.team, v.options, v.side or {} } do
					for _, o in group do
						o.fn = if off(o.id) then deny else o.fn
					end
				end
				v.prev = if v.prev and off("prev") then deny else v.prev
				v.next = if v.next and off("next") then deny else v.next
				v.home = if off("home") then deny else v.home
				local go = v.go.fn
				v.go.fn = if off("go")
					then deny
					else function()
						T.next()
						go()
					end
				R.at = list[1] or R.at -- the keys' cursor starts on it
				return
			end
			T.next() -- done (or a press whose turn never came)
		end
	end
	T.may = function(what: string): boolean
		return T.allowed == nil or table.find(T.allowed, what) ~= nil
	end
	T.press = function(kind: string): boolean
		if lessons[T.at] ~= kind then
			return false
		end
		T.pressing = kind
		return true
	end
	T.pressed = function(kind: string)
		if T.pressing == kind then -- (not one already skipped for taking too long)
			T.next()
		end
	end
	return T
end

-- What the lesson points at: the options left on, or a touch screen's PRESS button or arrows (with keys the press is
-- the stage itself, and the card sits under it).
local function spotOfLesson(T: any, layer: Instance): Rect?
	local list: { Instance? } = {}
	if T.pressing then
		local qte = layer:FindFirstChild("Qte")
		local pressBtn = if qte then qte:FindFirstChild("PRESS", true) else nil
		if qte and pressBtn and Style.touch() then
			if T.pressing == "combo" or T.pressing == "dodge" then
				for _, g in (pressBtn.Parent :: Instance):GetChildren() do
					table.insert(list, if g ~= pressBtn then g else nil)
				end
			else
				list = { pressBtn }
			end
		end
	else
		for _, o in T.R.opts do
			if table.find(T.allowed, o.id) then
				table.insert(list, o.gui)
			end
		end
	end
	return boxOf(list)
end
-- Every frame of a taught battle: the card, the veil and the ring.
local shown = ""
local function teachFrame()
	local T = teach
	if os.clock() - T.since > LESSON_WAIT and StationIntro.LESSONS[T.at] then -- (nobody is held by a lesson)
		T.next()
		App.rumbleDraw()
		return
	end
	local R = T.R
	local layer = root:FindFirstChild("Rumble")
	local id = StationIntro.LESSONS[T.at]
	local text: string? = nil
	local veiled = false
	if layer == nil or not (layer :: GuiObject).Visible then
		text = nil
	elseif T.pressing then
		text = SAYS[T.pressing].press
	elseif R and R.b and R.step == "plan" then
		if T.allowed then
			local words = SAYS[id].says or ""
			text = if T.step then `<font color="#{C.muted:ToHex()}">{words}</font>\n{T.step}` else words
			veiled = true
		elseif id == nil then
			text = FREE
		end
	end
	note.Visible = text ~= nil
	if text == nil or layer == nil then
		ring.Visible = false
		shade(nil)
		return
	end
	local small = Style.compact(root.Size.Y.Offset)
	local w = math.min(if small then 440 else 620, root.Size.X.Offset - 24)
	local inner = w - 28
	local key = `{w} {text}`
	if key ~= shown then
		shown = key
		-- the keys' press is dropped for a moment (HudRumble's `nav`): a second quick Space cannot answer a card nobody
		-- has read (QA sweep, PLAY-2, RUM-21)
		T.quiet = os.clock() + 0.6
		noteText.RichText, noteText.Text, noteText.TextSize = true, text, if small then 14 else 17
		local plain = string.gsub(text, "<[^>]+>", "")
		local h = TextService:GetTextSize(plain, noteText.TextSize, noteText.Font, Vector2.new(inner, 1000)).Y
		note.Size = UDim2.fromOffset(w, math.max(h + 18, 44))
		noteText.Size = UDim2.new(0, inner, 1, 0)
	end
	local box = if T.pressing or veiled then spotOfLesson(T, layer) else nil
	-- the card: under the stage pill while planning (the menu has the bottom), under the stage for a press
	note.Position = if T.pressing
		then UDim2.new(0.5, 0, 1, -note.Size.Y.Offset - 14)
		else UDim2.new(0.5, 0, 0, if small then 48 else 60)
	if noteFace then -- level with the card's top when it is up, with its foot when it is at the bottom
		local down = if T.pressing then 1 else 0
		noteFace.AnchorPoint, noteFace.Position = Vector2.new(1, down), UDim2.new(0, -6, down, 0)
		noteFace.ZIndex = 28
	end
	shade(if veiled then box or Rect.new(root.AbsolutePosition, root.AbsolutePosition) else nil)
	lit(box, 0, 6) -- (inside the veil's 8-unit gap, so the ring covers no words beside its control: QA sweep, PLAY-15)
end

-- Who sees what: the purses hide in the battle and before the tour.
local function layout()
	local playerPills = root:FindFirstChild("Player") :: GuiObject?
	if playerPills then
		playerPills.Visible = (not S.intro or S.tourNav == true) and S.rumbleOver == nil
	end
	Hud.navShown()
end
Hud.introLayout = layout

-- The camera while the Professor talks: round the ranch, then on the castle, drifting. `looking` is the shot it is on.
local glide: Tween? = nil
local looking: number? = nil
local function lookBack()
	if not looking then
		return
	end
	looking = nil
	if glide then
		glide:Cancel()
	end
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
end

-- The ranch's shots, from its middle (its gate is at -Z): where the camera starts, where it drifts to, and what it
-- looks at. Each looks a little under its subject, so the subject stands over the bubble. (The big tree in the
-- meadow, east of the middle, is between most places and what they look at: keep a shot's line clear of it.)
local SHOTS = {
	{ Vector3.new(-40, 85, -220), Vector3.new(-15, 65, -180), Vector3.new(0, -20, 0) }, -- the ranch, over its gate
	{ Vector3.new(46, 30, 4), Vector3.new(36, 25, -4), Vector3.new(40, -4, -46) }, -- the egg stall and the Hatchery
	{ Vector3.new(-24, 38, 12), Vector3.new(-16, 33, 4), Vector3.new(-42, -8, -56) }, -- the meadow and the Barn
}

-- Shot `n`'s start, end and target in the world; nil for a ranch not yet known.
local function shotOf(n: number): (Vector3?, Vector3?, Vector3?)
	if n > TOUR then
		local from, at = StationIntro.CASTLE_FROM, StationIntro.CASTLE_AT
		local a, b = Vector3.new(from[1], from[2], from[3]), Vector3.new(at[1], at[2], at[3])
		return a:Lerp(b, -0.35) + Vector3.new(0, 30, 0), a, b
	end
	local ranch = player:GetAttribute("RanchAt") :: Vector3?
	if ranch == nil then
		return nil
	elseif n == TOUR then -- the training ground, from the homestead's side
		local g = ValleyMap.GROUNDS[GROUND]
		local middle = ranch + Vector3.new(g.x, g.h, g.z)
		local out = Vector3.new(g.x, 0, g.z).Unit
		return middle - out * 170 + Vector3.new(0, 90, 0),
			middle - out * 135 + Vector3.new(0, 68, 0),
			middle - Vector3.new(0, 18, 0)
	end
	local s = SHOTS[n]
	return ranch + s[1], ranch + s[2], ranch + s[3]
end

local function lookAt(n: number)
	looking = n
	task.spawn(function()
		if n >= TOUR then -- far off: streamed in first
			request:InvokeServer("intro", "look", if n == TOUR then GROUND else 0)
		end
		local from, to, at = shotOf(n)
		local camera = Workspace.CurrentCamera
		if looking ~= n or camera == nil or from == nil or to == nil or at == nil then
			return
		end
		if glide then
			glide:Cancel()
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(from, at)
		local tween = TweenService:Create(
			camera,
			TweenInfo.new(14, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
			{ CFrame = CFrame.lookAt(to, at) }
		)
		glide = tween
		tween:Play()
	end)
end

local page = 1
local shownAt = math.huge -- when the words came up: one press answers one card
local function bubble(n: number)
	page, shownAt = n, os.clock()
	says.Text = if owed then LESSON_BUBBLE else BUBBLES[n]
	local stands = if n <= TOUR and S.profile then StationIntro.ranchNow(S.profile)[n] else nil
	now.Visible, now.Text = stands ~= nil, `   {stands or ""}   `
	nextBtn.Text = if n < #BUBBLES then WORDS.next else WORDS.battle
	bubbleDots(1)
end
local function open()
	bubble(1)
	offer.Visible = true
end

-- The Professor's battle starts, from his last bubble.
local function begin()
	offer.Visible = false
	lookBack()
	if not StationConfig.WHEEL_OPEN then -- (the Wheel's lesson teaches on its own stage: HudWheelStage)
		teach = teachOf() -- before the battle's first message: its first draw asks S.teach
		S.teach = teach
	end
	note.ZIndex, skip.ZIndex = 27, 28 -- over the battle's layer (25) and the veil (26)
	S.lesson = StationConfig.WHEEL_OPEN -- (the Wheel's stage comes, and may close, while the request is still answered)
	local ok, code = request:InvokeServer("intro", "fight", 0)
	if not ok then
		S.lesson = false
		unteach()
		if code == "passed" then -- no arena for too long: the battle is counted as won
			Hud.tour()
			return
		end
		open()
		bubble(#BUBBLES)
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
		return
	end
	if not StationConfig.WHEEL_OPEN then
		S.lesson = true
	elseif not S.lesson then -- (the stage closed before the request returned: lessonClosed has asked again)
		return
	end
	S.music("boss")
	layout()
end
local function advance()
	if not offer.Visible or covered() or os.clock() - shownAt < 0.6 then
		return
	end
	shownAt = os.clock()
	if page < #BUBBLES then
		Style.sound("press")
		bubble(page + 1)
	else
		begin()
	end
end
nextBtn.Activated:Connect(advance)

-- Leaving a replay asks once, as a battle's LEAVE does (QA sweep, RUM-7): SURE? for a few seconds.
local sureAt = -math.huge
local function leaveReplay()
	if not skip.Visible then
		return
	end
	local asked = os.clock()
	if asked - sureAt > 4 then
		sureAt, skip.Text = asked, WORDS.sure
		task.delay(4, function()
			if sureAt == asked then
				skip.Text = WORDS.leave
			end
		end)
		return
	end
	sureAt, skip.Text = -math.huge, WORDS.leave
	local fighting = S.lesson == true
	S.lesson = false -- before the server answers: the cleared fight's "intro" message then does nothing
	local ok, code = request:InvokeServer("intro", "skip", 0)
	if not ok then
		S.lesson = fighting
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
		return
	end
	unteach()
	lookBack()
	lit(nil, 0)
	replaying, owed, S.intro, offer.Visible = false, false, false, false
	if fighting then
		S.music(nil)
		request:InvokeServer("home")
	end
	layout()
end
skip.Activated:Connect(leaveReplay)

UserInputService.InputBegan:Connect(function(input)
	local key = input.KeyCode
	if UserInputService:GetFocusedTextBox() ~= nil then
		return
	end
	if key == Enum.KeyCode.Space or key == Enum.KeyCode.Return or key == Enum.KeyCode.ButtonA then
		advance()
	elseif key == Enum.KeyCode.ButtonSelect and not (StationConfig.WHEEL_OPEN and S.lesson) then -- (the Wheel's stage has Select)
		leaveReplay()
	end
end)

-- A player who finished the intro on the card combat is owed the Wheel's lesson once (the save's `lesson`): the Professor
-- offers it as the replay's last bubble, which "Leave replay" backs out of (the player is asked again next session).
local function offerLesson()
	offered, owed, replaying, S.intro = true, true, true, true
	show(nil)
	open()
	bubble(#BUBBLES)
	layout()
end

-- The save arrived or changed: a new player meets the Professor, or carries on at their step (HudTour).
function Hud.intro()
	if S.profile == nil then
		return
	end
	local step = StationIntro.step(S.profile)
	if step and not S.intro then
		S.intro = true
		show(nil)
		if step == "battle" then
			open()
		else
			Hud.tour()
		end
	elseif S.intro and offer.Visible and not replaying and step ~= "battle" then -- won elsewhere (another server)
		offer.Visible = false
		lookBack()
		if step then
			Hud.tour()
		else
			S.intro = false
		end
	end
	if StationConfig.WHEEL_OPEN and step == nil and not offered and not S.intro and not S.fighting then
		local calm = S.openName == nil and not S.fishing and os.clock() >= (S.hatchFree or 0) and not covered()
		if calm and StationIntro.lessonOwed(S.profile) then -- (a later save message asks again if something was on)
			offerLesson()
		end
	end
	layout()
end

-- The Professor's battle is won: his legends fade, and the player goes home to carry on.
function Hud.introWon()
	if not S.lesson then -- a replay left during the fight
		return
	end
	S.lesson = false
	unteach()
	lit(nil, 0)
	dim.BackgroundTransparency, ring.Visible = 1, false
	S.music("win")
	Style.sound("claim")
	task.spawn(function()
		task.wait(1.2)
		local folder = Workspace:FindFirstChild(
			player:GetAttribute("Rumble") or player:GetAttribute("FightFolder") or `WaveShow{player.UserId}`
		)
		for _, m in (if folder then folder:GetDescendants() else {}) do
			if m:IsA("Model") and m:GetAttribute("Side") == 1 then
				for _, part in m:GetDescendants() do
					if part:IsA("BasePart") then
						TweenService:Create(part, TweenInfo.new(0.8), { Transparency = 1 }):Play()
					end
				end
				task.wait(0.4)
			end
		end
		task.wait(0.6)
		S.music(nil)
		request:InvokeServer("home") -- clears the field and brings the player back to the ranch
		if replaying then
			replaying, S.intro = false, false
			layout()
			Style.toast(screen, WORDS.replayed, nil, "info")
		else
			Hud.tour()
		end
	end)
end

-- The Wheel's lesson is won (decision 0199, P13d; HudWheelStage says so first): the player goes home to carry on, as after
-- the card battle. The server saved the win (or gave nothing to a replay) when it judged the last input.
function Hud.lessonWon()
	if not S.lesson then -- an admin's test of the lesson, or a replay left during the fight
		return
	end
	S.lesson = false
	S.music("win")
	Style.sound("claim")
	task.spawn(function()
		task.wait(2.5)
		S.music(nil)
		if not request:InvokeServer("home") then -- closes the stage and brings the player back to the ranch
			request:InvokeServer("rumble_leave") -- (no ranch to go to yet: the stage closes all the same)
		end
		if replaying then
			local was = owed
			replaying, owed, S.intro = false, false, false
			layout()
			Style.toast(screen, if was then WORDS.lessoned else WORDS.replayed, nil, "info")
		else
			Hud.tour()
		end
	end)
end

-- The stage closed (LEAVE, or an idle clock) before the lesson was won: the Professor asks again from his last bubble,
-- as after a battle that would not start. A replay's "Leave replay" is there too.
function Hud.lessonClosed()
	if not S.lesson then -- (won, so it is going home, or not the intro's)
		return
	end
	S.music(nil)
	S.lesson = false
	open()
	bubble(#BUBBLES)
	Hud.intro() -- (a win the server saved all the same, with the stage closed before it was told: on to the tutorial)
end

RunService.Heartbeat:Connect(function()
	skip.Visible = replaying and (offer.Visible or S.lesson == true)
	skipPad.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	space.Visible = not Style.touch() and UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad
	if offer.Visible then
		offer.Size = UDim2.fromOffset(math.min(620, root.Size.X.Offset - 24), 204)
		team.Visible = page == #BUBBLES and offer.Size.X.Offset >= 480 -- (beside the button only where it fits)
		if speaker then -- smaller on a phone; he wags while a new line is being read
			local tall = if Style.compact(root.Size.Y.Offset) then 128 else 170
			speaker.Size = UDim2.fromOffset(math.floor(tall * PICTURE), tall)
			speaker.Rotation = math.sin(os.clock() * 11) * 3 * math.clamp(1 - (os.clock() - shownAt) / 1.6, 0, 1)
		end
		if covered() then
			shownAt = os.clock() -- (the words count from when they can be seen)
		else
			local n = math.min(page, TOUR + 1) -- (the castle's two bubbles share its shot)
			if looking ~= n then
				lookAt(n)
			end
		end
	end
	if S.lesson and teach then
		teachFrame()
	elseif dim.BackgroundTransparency < 1 then
		lit(nil, 0)
	end
end)

-- A player sees the intro again (the Sound panel's "Replay the intro"; QA sweep, RUM-7): the Professor and his
-- battle. The server gives nothing a second time.
function Hud.replayIntro()
	if S.intro or S.fighting or S.profile == nil or StationIntro.step(S.profile) ~= nil then
		return
	end
	replaying, S.intro = true, true
	show(nil)
	open()
	layout()
end

return nil
