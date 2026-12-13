--!strict
-- The intro (decisions 0116, 0158 and 0170, the Intro boards): the welcome card, the Professor's team card, his three
-- battles on loan with the lessons in each, the card between them, and the goodbye. Then HudTour walks the player to
-- the starter eggs and round the ranch. A first-time player cannot skip it; one who has finished may see it again
-- from the Sound panel ("Replay the intro") and may leave that replay.
-- For whoever plays Rumble Turns (decision 0167 J) the three battles are Rumble battles with lessons of their own:
-- "The new intro" below.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RumbleRules = require(Shared:WaitForChild("RumbleRules"))
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationIntro = require(Shared:WaitForChild("StationIntro"))
local StationProgress = require(Shared:WaitForChild("StationProgress"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local Style = require(script.Parent:WaitForChild("Style"))
local remotes = ReplicatedStorage:WaitForChild("StationsRemotes")
local request = remotes:WaitForChild("Request") :: RemoteFunction
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local C = App.C
local ROLE_NAME = App.ROLE_NAME
local RARITY_COLOUR = App.RARITY_COLOUR
local REFUSED = App.REFUSED
local Hud = App.Hud
local screen = App.screen
local root = App.root
local show = App.show
local N = Style.N
local player = Players.LocalPlayer

local TAPS = 10 -- strikes the first lesson asks for
-- the starter eggs by the name their hatch scene and the egg list give them (QA sweep, PLAY-21: "Starter Eggs" here)
local EGG_NAME = (StationConfig.egg(StationIntro.EGG) :: StationConfig.Egg).name
local BATTLES = #StationIntro.FIGHTS
local battle = 1 -- the Professor's battle being fought, or next
local teaching: { [string]: boolean } = {} -- the lessons of the battle being fought
local upAt = 0 -- os.clock() when the card that is up came up: a press meant for the screen before does not answer it

-- The words on the intro's cards, to edit here (decision 0170 lists them; the lessons' words are SAYS, STEP, FREE
-- and LESSONS below, and the walk's and the tour's are in HudTour).
local WORDS = {
	game = "Jungle Rumble!",
	professor = "THE PROFESSOR",
	welcome = "The Legion is at the castle! Come with me and I'll show you how to stop it.",
	start = "Let's go",
	loan = `ON LOAN · {BATTLES} BATTLES`,
	team = "A team has three classes: Attack hits hard, Defence takes the hits, Utility heals. Borrow mine!",
	fight = "To battle",
	leave = "Leave replay",
	sure = "SURE?",
	won = "Battle %d of %d won!",
	next = "Next: %s",
	nextButton = "Next battle",
	beaten = "The Legion is beaten!",
	home = "The Professor's team heads home. These eggs are for a team of your own.",
	eggs = "One of each class, one rare or better. Your nests are waiting.",
	walk = "Walk to my eggs",
	ranch = "Show me the ranch", -- (a replay: no eggs to walk to)
	replayed = "A replay: the eggs, the coins and the cards were given the first time",
}

-- The welcome: the whole screen, one button. A TextButton with no words, so nothing behind it can be pressed.
local welcome = Instance.new("TextButton")
welcome.Name, welcome.Text, welcome.AutoButtonColor, welcome.Visible = "IntroWelcome", "", false, false
welcome.Size, welcome.BackgroundColor3, welcome.BorderSizePixel, welcome.ZIndex =
	UDim2.fromScale(1, 1), Style.C.night, 0, 29
welcome.Parent = root
local startButton: TextButton
do
	local card = Style.panel(welcome, UDim2.fromOffset(600, 290))
	card.AnchorPoint, card.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	for _, line in
		{
			{ WORDS.game, 44, C.text, 18, 54 },
			{ WORDS.professor, 14, C.muted, 80, 18 },
			{ WORDS.welcome, 21, C.text, 106, 76 },
		}
	do
		local text = Style.text(card, line[1], line[2], line[3], UDim2.new(1, -48, 0, line[5]))
		text.Position, text.TextXAlignment = UDim2.fromOffset(24, line[4]), Enum.TextXAlignment.Center
	end
	startButton = Style.button(card, WORDS.start, function() end, "good", UDim2.fromOffset(280, 60))
	startButton.AnchorPoint, startButton.Position, startButton.TextSize =
		Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -22), 26
	Style.radius(startButton, 18)
	local key = Style.key(startButton, "Space")
	key.AnchorPoint, key.Position = Vector2.new(1, 0.5), UDim2.new(1, -14, 0.5, 0)
end

-- The team card (decision 0170: the three classes): one card and one button.
local offer = Style.panel(root, UDim2.fromOffset(640, 356))
offer.Name, offer.Visible, offer.ZIndex = "IntroOffer", false, 9
offer.AnchorPoint, offer.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.52)
do
	Style.small(offer, WORDS.professor, 13, C.muted, UDim2.fromOffset(200, 16)).Position = UDim2.fromOffset(24, 18)
	local loan = Style.chip(offer, WORDS.loan, C.accent)
	loan.AnchorPoint, loan.Position = Vector2.new(1, 0), UDim2.new(1, -22, 0, 14)
	local says = Style.text(offer, WORDS.team, 21, C.text)
	says.Position, says.Size, says.AutomaticSize =
		UDim2.fromOffset(24, 40), UDim2.new(1, -48, 0, 62), Enum.AutomaticSize.None
	local team = Instance.new("Frame")
	team.BackgroundTransparency = 1
	team.Position, team.Size = UDim2.fromOffset(24, 108), UDim2.new(1, -48, 0, 150)
	Style.list(team, 12, true)
	team.Parent = offer
	for k, a in StationIntro.TEAM do
		local va = StationConfig.variant(a.s, a.v) :: any
		local card = Style.card(team, UDim2.fromOffset(139, 146), RARITY_COLOUR[va.rarity])
		card.LayoutOrder = k
		local view = Portrait.new(
			card,
			StationRules.assetOf(a.s, a.v),
			{ size = UDim2.fromOffset(84, 84), background = C.cardHi }
		)
		view.AnchorPoint, view.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 8)
		Style.round(view, 12)
		local name = Style.text(card, va.name, 15, C.text, UDim2.new(1, -8, 0, 18))
		name.Position, name.TextXAlignment = UDim2.fromOffset(4, 96), Enum.TextXAlignment.Center
		local role = Style.small(
			card,
			string.upper(ROLE_NAME[StationRules.role({ s = a.s, v = a.v } :: any)] or ""),
			12,
			C.muted
		)
		role.Size, role.AutomaticSize = UDim2.new(1, -8, 0, 16), Enum.AutomaticSize.None
		role.Position, role.TextXAlignment = UDim2.fromOffset(4, 118), Enum.TextXAlignment.Center
	end
end
local toBattle = Style.button(offer, WORDS.fight, function() end, "good", UDim2.fromOffset(280, 60))
toBattle.AnchorPoint, toBattle.Position, toBattle.TextSize = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -22), 26
Style.radius(toBattle, 18)
local space = Style.key(toBattle, "Space")
space.AnchorPoint, space.Position = Vector2.new(1, 0.5), UDim2.new(1, -14, 0.5, 0)
local skip = Style.button(root, WORDS.leave, function() end, "ghost", UDim2.fromOffset(120, 40))
skip.Name, skip.Visible, skip.ZIndex, skip.TextSize = "IntroSkip", false, 31, 15
-- a replay's way out only (decision 0170), over every card and veil: top right, under the fight's knockout badge
-- and above the messages (the level pill has the top left in a fight)
skip.AnchorPoint, skip.Position = Vector2.new(1, 0), UDim2.new(1, -16, 0, 78)

-- The lessons, during the borrowed fight: six steps along the top and one paper note that says the one thing
-- to do. The fight stands still for each until it is done (the server's `Lesson`; SHANNON, 2026-12-03:
-- "freezing the fight to let them learn"), and cannot be lost.
local steps = Instance.new("Frame")
steps.Name, steps.BackgroundTransparency, steps.Visible, steps.ZIndex = "IntroSteps", 1, false, 7
steps.AnchorPoint, steps.Position, steps.Size =
	Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 128), UDim2.fromOffset(700, 30)
local stepList = Style.list(steps, 8, true)
stepList.HorizontalAlignment = Enum.HorizontalAlignment.Center
steps.Parent = root
local LESSONS = { -- `id`: the server's Lesson (a press is its kind, BattleRules.pressOf)
	{
		id = "tap",
		name = "Click",
		says = "Click an enemy: the one you click takes the hit",
		phone = "Tap an enemy: the one you tap takes the hit",
	},
	{
		id = "ring",
		name = "Hold",
		says = "A power attack is ready: hold its key until the ring is full",
		phone = "A power attack is ready: hold the card until the ring is full",
	},
	{
		id = "needle",
		name = "Stop",
		says = "Press its key as the needle crosses the green",
		phone = "Tap the card as the needle crosses the green",
	},
	{
		id = "chain",
		name = "Chain",
		says = "Press the keys in the order shown",
		phone = "Tap the arrows in the order shown",
	},
	{
		id = "mash",
		name = "Titan",
		says = "The Titan's finisher: mash its key until the bar is full",
		phone = "The Titan's finisher: mash its card until the bar is full",
	},
	{
		id = "shield",
		name = "Shield",
		says = "A big attack is coming: press F to raise the shield",
		phone = "A big attack is coming: tap the shield",
	},
}
local lessonOf: { [string]: any } = {}
for _, lesson in LESSONS do
	lessonOf[lesson.id] = lesson
end
local chips: { [string]: TextLabel } = {}
local which = Style.chip(steps, "", N.gold, Color3.fromRGB(42, 22, 64)) -- "Battle 1 of 3", before its lessons
which.LayoutOrder = 0
for k, lesson in LESSONS do
	local chip = Style.chip(steps, `{k}  {lesson.name}`, N.glass, N.text)
	chip.LayoutOrder, chip.BackgroundTransparency = k, 0.1
	local edge = chip:FindFirstChildOfClass("UIStroke") :: UIStroke
	edge.Color = N.edge
	chips[lesson.id] = chip
end
local note = Style.pill(root, UDim2.fromOffset(560, 54), 16)
note.Name, note.Visible, note.ZIndex = "IntroNote", false, 7
note.AnchorPoint, note.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 168) -- under the steps, clear of the press cards
local noteText = Style.text(note, "", 17, C.text, UDim2.new(1, -28, 1, 0))
noteText.Position, noteText.TextXAlignment = UDim2.fromOffset(14, 0), Enum.TextXAlignment.Center

-- Between the battles: one card, the next battle's lesson and one button.
local between = Style.panel(root, UDim2.fromOffset(480, 200))
between.Name, between.Visible, between.ZIndex = "IntroNext", false, 9
between.AnchorPoint, between.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
local wonText = Style.text(between, "", 30, C.text, UDim2.new(1, -48, 0, 38))
wonText.Position, wonText.TextXAlignment = UDim2.fromOffset(24, 18), Enum.TextXAlignment.Center
local nextText = Style.text(between, "", 17, C.muted, UDim2.new(1, -48, 0, 24))
nextText.Position, nextText.TextXAlignment = UDim2.fromOffset(24, 62), Enum.TextXAlignment.Center
local nextBattle = Style.button(between, WORDS.nextButton, function() end, "good", UDim2.fromOffset(260, 56))
nextBattle.AnchorPoint, nextBattle.Position, nextBattle.TextSize = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -22), 24
Style.radius(nextBattle, 18)
local nextKey = Style.key(nextBattle, "Space")
nextKey.AnchorPoint, nextKey.Position = Vector2.new(1, 0.5), UDim2.new(1, -14, 0.5, 0)

-- The goodbye: the win is loud, the goodbye is short, and the Professor's eggs hatch the player's own team.
local bye = Style.panel(root, UDim2.fromOffset(560, 262))
bye.Name, bye.Visible, bye.ZIndex = "IntroBye", false, 9
bye.AnchorPoint, bye.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
local giftCards: () -> () -- the gift also names the starter cards (the new intro: its players have used cards)
do
	local title = Style.text(bye, WORDS.beaten, 32, C.text, UDim2.new(1, -48, 0, 40))
	title.Position, title.TextXAlignment = UDim2.fromOffset(24, 18), Enum.TextXAlignment.Center
	-- (wide: at a phone's scale the line ran a word over, and lost it)
	local says = Style.text(bye, WORDS.home, 17, C.muted, UDim2.new(1, -24, 0, 24))
	says.Position, says.TextXAlignment = UDim2.fromOffset(12, 62), Enum.TextXAlignment.Center
	local gift = Style.card(bye, UDim2.new(1, -48, 0, 70), C.accent)
	gift.Position = UDim2.fromOffset(24, 100)
	Style.icon(gift, "egg", 50).Position = UDim2.fromOffset(12, 10)
	local what = Style.text(
		gift,
		`{StationIntro.EGGS} {EGG_NAME}s and {StationIntro.COINS} coins`,
		19,
		C.text,
		UDim2.new(1, -84, 0, 24)
	)
	what.Position = UDim2.fromOffset(72, 12)
	Style.small(gift, WORDS.eggs, 13, C.muted, UDim2.new(1, -84, 0, 18)).Position = UDim2.fromOffset(72, 38)
	giftCards = function()
		local n, kinds = 0, {}
		for _, kind in RumbleRules.CARD_KINDS do
			local own = StationProgress.STARTER_CARDS[kind]
			local suit = ({ a = "Attack", d = "Defence", u = "Utility" })[string.sub(kind, 1, 1)]
			if own and suit then
				n += own
				table.insert(kinds, `{own} {suit} {string.rep("★", tonumber(string.sub(kind, 2)) or 1)}`)
			end
		end
		what.Text = `{StationIntro.EGGS} {EGG_NAME}s, {StationIntro.COINS} coins and {n} power cards`
		bye.Size, gift.Size = UDim2.fromOffset(560, 300), UDim2.new(1, -48, 0, 108)
		if gift:FindFirstChild("Cards") == nil then
			-- (the lessons only played an Attack card: one line for what the other six are, QA sweep PLAY-19)
			for k, words in
				{
					`Your cards: {table.concat(kinds, ", ")}.`,
					"Each is a power attack for an animal of its class.",
				}
			do
				local line = Style.small(gift, words, 13, C.muted, UDim2.new(1, -84, 0, 18))
				line.Name, line.Position = if k == 1 then "Cards" else "CardsDo", UDim2.fromOffset(72, 40 + k * 18)
			end
		end
	end
end
local home = Style.button(bye, WORDS.walk, function() end, "primary", UDim2.fromOffset(260, 52))
home.AnchorPoint, home.Position, home.TextSize = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -20), 22
do
	local key = Style.key(home, "Space")
	key.AnchorPoint, key.Position = Vector2.new(1, 0.5), UDim2.new(1, -14, 0.5, 0)
end

-- The spotlight (SHANNON's pick for the lessons): when a lesson's thing to press is up, the field goes dark under
-- the HUD and the press cards, and a gold ring pulses round it. The fight goes on; the presses wait (patient).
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
-- the foe nearest the player's team, which the click lesson rings
local function firstFoe(): BasePart?
	local folder = workspace:FindFirstChild(player:GetAttribute("FightFolder") or `WaveShow{player.UserId}`)
	local mid, n, best, far = Vector3.zero, 0, nil, math.huge
	for _, m in if folder then folder:GetChildren() else {} do
		local hit = m:FindFirstChild("Hit")
		if m:IsA("Model") and m:GetAttribute("Side") == 1 and hit and hit:IsA("BasePart") then
			mid, n = mid + hit.Position, n + 1
		end
	end
	for _, m in if folder and n > 0 then folder:GetChildren() else {} do
		local hit, hp = m:FindFirstChild("Hit"), m:GetAttribute("Hp")
		if m:IsA("Model") and m:GetAttribute("Side") == 2 and hit and hit:IsA("BasePart") and (hp or 0) > 0 then
			local d = (hit.Position - mid / n).Magnitude
			if d < far then
				best, far = hit, d
			end
		end
	end
	return best
end

-- what the lesson `id` points at, when it is up: the gold press card it teaches, the shield, or (the click
-- lesson) the nearest foe, as a box on the screen
local function spotOf(id: string): (GuiObject | Rect)?
	if id == "tap" then
		local hit, camera = firstFoe(), workspace.CurrentCamera
		if hit == nil or camera == nil then
			return nil
		end
		local top = camera:WorldToViewportPoint(hit.Position + Vector3.new(0, hit.Size.Y / 2, 0))
		local bottom = camera:WorldToViewportPoint(hit.Position - Vector3.new(0, hit.Size.Y / 2, 0))
		local inset = GuiService:GetGuiInset() -- the viewport's point in the HUD's space
		local side = math.max(90, math.abs(bottom.Y - top.Y) * 1.3)
		local middle = Vector2.new((top.X + bottom.X) / 2, (top.Y + bottom.Y) / 2) - inset
		return Rect.new(middle - Vector2.new(side, side) / 2, middle + Vector2.new(side, side) / 2)
	elseif id == "ring" or id == "needle" or id == "chain" or id == "mash" then
		local clicks = player.PlayerGui:FindFirstChild("StationsClicks")
		for _, c in (if clicks then clicks:GetChildren() else {}) do
			if c:IsA("GuiObject") and c.Visible and c:GetAttribute("PressKind") == id then
				return c
			end
		end
	elseif id == "shield" then
		local s = root:FindFirstChild("Shield", true)
		return if s and s:IsA("GuiObject") and s.Visible then s else nil
	end
	return nil
end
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

local shieldsAt = player:GetAttribute("ShieldAt")
local done: { [string]: boolean } = {}

-- The new intro (decision 0167 J) --------------------------------------------------------------------------------
-- For whoever plays Rumble Turns the Professor's three battles are Rumble battles (StationIntro.RUMBLE). Their
-- lessons come in that list's order: one card that says one thing, the one control it is about left on (HudRumble
-- asks `S.teach`; a veil dims the rest of the screen and takes its clicks), and the battle waits.
local function rumbles(): boolean
	return StationConfig.RUMBLE_OPEN or player:GetAttribute("Admin") == true
end
local teach: any = nil -- S.teach, while one of its battles is on
local STUCK = 120 -- seconds on one lesson before every control comes back: an unskippable battle must not trap

-- What each lesson's card says (decision 0167, "Built: the intro", lists them for SHANNON to edit). `says` is up
-- through the lesson, with the one thing to do now under it (STEP); `press` is up while its press is on the stage.
local SAYS: { [string]: { says: string?, press: string? } } = {
	moves = { says = "Your turn! Every animal needs a move." },
	tap = { press = "TAP! Press when the ring hits the gold." },
	stop = { press = "STOP! Press when the fire reaches the gold." },
	combo = { press = "COMBO! Press the three arrows in order." },
	mash = { press = "MASH! Press as fast as you can." },
	heavy = { says = "Bigger moves hit harder. They need more presses." },
	hand = { says = "New: power cards!" },
	stamina = { says = "A card costs stamina. This bar is your stamina." },
	card = { says = "A ★ card costs 2 stamina." },
	chain = { says = "Every press that is not a Miss adds 1 to your chain. This card fires at chain 3." },
	stars = { says = "A ★★ card is stronger. It costs 4 and fires at chain 6." },
	wasted = { says = "A chain that is too short wastes the card. Bigger moves have more presses." },
	dodge = {
		says = "New: the Legion hits back! First, your turn.",
		press = "DODGE! Press the arrow when the ring hits the gold.",
	},
	dodge_stop = { press = "BLOCK! %s when the ring hits the gold." }, -- (%s: the device's press, `pressWord`)
	guard = { says = "The %s will hit the %s very hard!" },
	guarded = { says = "The %s is on guard: the %s's hit will do half. Now the others." }, -- (the guard lesson's)
	charge = { says = "Great and Perfect presses and cards fill the RUMBLE! meter. Now it is full!" },
	rumble = { says = "RUMBLE! Your whole team charges at once." },
}
local STEP = {
	attack = "Pick ATTACK.",
	move = "Pick the first move.",
	second = "Pick the second move.",
	bigger = "Pick a bigger move.",
	foe = "Pick a foe to hit.",
	same = "Hit the same foe.",
	that = "Hit the %s.",
	next = "Now the next animal: pick its picture, or press ›.",
	done = "Everyone is ready. Press DONE.",
	go = "Press GO!",
	cards = "Pick CARDS.",
	star1 = "Pick the red Attack ★ card.",
	star2 = "Pick the red Attack ★★ card.",
	back = "Press BACK.",
	team = "Pick the %s.",
	guardTab = "Pick GUARD.",
	guard = "Pick the shield. A guarded animal takes half the damage.",
	rumble = "Press RUMBLE!",
}
-- once a battle's lessons are done, while it goes on
local FREE = {
	"Now you choose! Give every animal a move, then press GO.",
	"Give every animal a move, then press GO.",
	"Give the others a move, press GO, then mash!",
}
-- what a lesson that only tells points at, by its name in the Rumble HUD
local TELLS = { stamina = "Cells", charge = "Charge" } :: { [string]: string }

local okBtn = Style.button(note, "OK", function()
	if teach and teach.ok then
		teach.ok()
	end
end, "good", UDim2.fromOffset(96, 40))
okBtn.Name, okBtn.Visible = "Ok", false
okBtn.AnchorPoint, okBtn.Position = Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, 0)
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
local function unteach()
	S.teach, teach = nil, nil
	note.Visible, okBtn.Visible, ring.Visible = false, false, false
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
-- Every standing animal in turn: ATTACK, a move of `moves`, its foe (`aim`: a foe's number, "same" as the first
-- animal's, or any), ›; then DONE and GO.
local function everyone(v: any, R: any, moves: { number }, word: string, aim: (number | string)?): ({ string }, string)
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
		return list, STEP.next
	elseif v.content == "foe" then
		local to: number? = if type(aim) == "number" then aim else nil
		for _, x in if aim == "same" then R.plan.acts else {} do
			if x.target then
				to = x.target
				break
			end
		end
		local list = foeIds(v, to)
		if to == nil or #list == 0 then
			return foeIds(v, nil), STEP.foe
		end
		return list, if aim == "same" then STEP.same else string.format(STEP.that, R.b.foes[to].name)
	elseif v.content == "moves" then
		local list = {}
		for _, k in moves do
			table.insert(list, `move:{k}`)
		end
		return list, word
	end
	return { "tab:moves" }, STEP.attack
end
-- The shown animal's Attack card of `stars`: CARDS, then that card (no lesson when it cannot be played).
local function cardRail(v: any, R: any, stars: number): ({ string }?, string?)
	local a = actOf(R, R.unit)
	for _, c in R.b.hand do
		if c.suit == "attack" and c.stars == stars and not (a and a.card == c.id) then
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
					return { o.id }, if stars == 1 then STEP.star1 else STEP.star2
				end
			end
		end
	end
	return nil
end
-- A lesson that only tells: nothing is on but its OK (any press, once the card has been up a moment: `T.quiet`).
local function tells(T: any): ({ string }?, string?)
	T.ok = function()
		T.ok = nil
		T.next()
		App.rumbleDraw()
	end
	return {}, nil
end
local RAILS: { [string]: (T: any, v: any, R: any) -> ({ string }?, string?) } = {
	moves = function(_, v, R) -- the lightest moves, so the battle lasts until `heavy`
		return everyone(v, R, { 1 }, STEP.move, nil)
	end,
	heavy = function(_, v, R)
		local a = actOf(R, R.unit)
		if planned(a) and (a.move or 0) > 1 then
			return nil
		elseif v.content == "foe" then
			return foeIds(v, nil), STEP.foe
		elseif v.content == "moves" then
			return { "move:2", "move:3", "move:4" }, STEP.bigger
		end
		return { "tab:moves" }, STEP.attack
	end,
	hand = function(_, v)
		if v.content == "cards" then
			return nil
		end
		return { "tab:cards" }, STEP.cards
	end,
	stamina = tells,
	card = function(_, v, R)
		return cardRail(v, R, 1)
	end,
	-- four light moves on one foe: a chain of 4 fires the ★, which fells it, and two foes are left for the ★★
	chain = function(_, v, R)
		return everyone(v, R, { 1 }, STEP.move, "same")
	end,
	stars = function(_, v, R)
		return cardRail(v, R, 2)
	end,
	-- each second move: a chain of 7. A healer takes its first: its second is Mend, which heals nothing on a team
	-- that is not hurt (QA sweep, PLAY-16), and its third hits so hard that no foe is left for the card
	wasted = function(_, v, R)
		local u = R.b.team[R.unit]
		local mend = u ~= nil and RumbleRules.MOVES[u.role][2].heal == true
		return everyone(v, R, { if mend then 1 else 2 }, if mend then STEP.move else STEP.second, "same")
	end,
	dodge = function(_, v, R) -- on the foe with a card (the Dark Drake): everyone stands for the Legion's turn
		local to = 2
		for j, f in R.b.foes do
			to = if f.card then j else to
		end
		return everyone(v, R, { 1 }, STEP.move, to)
	end,
	-- the animal the foe's card (Doom Slam) is coming for goes on Guard; then the others get a move and the turn is
	-- played, so the Slam lands on the guard and is seen to (QA sweep, PLAY-18, RUM-19: RUMBLE! is ready the turn
	-- after and no foe falls before it, StationIntro's `ready`)
	guard = function(T, v, R)
		for _, f in R.b.foes do
			local u = R.b.team[f.target]
			if f.hp > 0 and f.card and f.next.name == f.card.name and u and u.hp > 0 then
				local a = actOf(R, f.target)
				T.says = string.format(SAYS.guard.says :: string, f.name, u.name)
				if a and a.kind == "guard" then
					T.says = string.format(SAYS.guarded.says :: string, u.name, f.name)
					return everyone(v, R, { 1 }, STEP.move, nil)
				end
				if R.unit ~= f.target then
					if v.content == "home" then
						return { `team:{f.target}` }, string.format(STEP.team, u.name)
					end
					return { "home" }, STEP.back
				elseif v.content ~= "guard" then
					return { "tab:guard" }, STEP.guardTab
				end
				return { "guard" }, STEP.guard
			end
		end
		return nil
	end,
	charge = function(T, _, R)
		return if R.b.rumble >= RumbleRules.FULL then tells(T) else nil
	end,
	rumble = function(_, _, R)
		if R.plan.rumble or R.b.rumble < RumbleRules.FULL then
			return nil
		end
		return { "rumble" }, STEP.rumble
	end,
}
local function deny()
	Style.sound("denied")
end
-- HudRumble's `S.teach` for the intro's battle `k`: see its header.
local function teachOf(k: number): any
	local lessons = StationIntro.RUMBLE[k].lessons
	local T: any = { title = `Battle {k} of {BATTLES}`, k = k, lessons = lessons, at = 1 }
	T.next = function()
		T.at += 1
		T.went, T.pressing = false, nil
	end
	-- the planning view `v` is about to be drawn: everything but the lesson's control is switched off
	T.plan = function(v: any, R: any)
		T.R, T.ok, T.allowed, T.step, T.says = R, nil, nil, nil, nil
		while true do
			local id = lessons[T.at]
			if id == nil then -- every lesson taught: nothing is switched off
				return
			end
			local rail = RAILS[id]
			local list, step = nil, nil
			if rail and not T.went then
				list, step = rail(T, v, R)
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
						if SAYS[id].press then -- (its press comes with the Legion's turn)
							T.went = true
						else
							T.next()
						end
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
	T.pressed = function(_kind: string)
		T.next()
	end
	return T
end

-- What the lesson points at: the options left on, the piece a telling lesson is about, or a touch screen's PRESS
-- button or arrows (with keys the press is the stage itself, and the card sits under it).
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
	elseif #T.allowed == 0 then
		local piece = layer:FindFirstChild(TELLS[T.lessons[T.at]] or "", true)
		list = { if piece and piece.Name == "Cells" then piece.Parent else piece }
	else
		for _, o in T.R.opts do
			if table.find(T.allowed, o.id) then
				table.insert(list, o.gui)
			end
		end
	end
	return boxOf(list)
end
-- How this device presses, for a press lesson's words (as the ring's middle and the hint have it).
local function pressWord(): string
	return if Style.touch()
		then "Tap PRESS"
		elseif UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "Press A"
		else "Press Space"
end
-- Every frame of a taught battle: the card, the veil and the ring.
local shown = ""
local function teachFrame()
	local T = teach
	if T.at ~= T.seen then
		T.seen, T.since = T.at, os.clock()
	elseif T.lessons[T.at] and os.clock() - T.since > STUCK then
		T.at, T.went, T.pressing = #T.lessons + 1, false, nil
		App.rumbleDraw()
	end
	local R = T.R
	local layer = root:FindFirstChild("Rumble")
	local id = T.lessons[T.at]
	local text: string? = nil
	local veiled = false
	if layer == nil or not (layer :: GuiObject).Visible then
		text = nil
	elseif T.pressing then
		text = string.format(SAYS[T.pressing].press :: string, pressWord())
	elseif R and R.b and R.step == "plan" then
		if T.allowed then
			local says = T.says or SAYS[id].says or ""
			text = if T.step then `<font color="#{C.muted:ToHex()}">{says}</font>\n{T.step}` else says
			veiled = true
		elseif id == nil then
			text = FREE[T.k]
		end
	end
	note.Visible, okBtn.Visible = text ~= nil, text ~= nil and T.ok ~= nil
	if text == nil or layer == nil then
		ring.Visible = false
		shade(nil)
		return
	end
	local small = Style.compact(root.Size.Y.Offset)
	local w = math.min(if small then 440 else 620, root.Size.X.Offset - 24)
	local inner = w - 28 - (if okBtn.Visible then 104 else 0)
	local key = `{w} {inner} {text}`
	if key ~= shown then
		shown = key
		-- the keys' press is dropped for a moment (HudRumble's `nav`), longer for a card that only tells: a mash or a
		-- second quick Space cannot answer a card nobody has read (QA sweep, PLAY-2, RUM-21)
		T.quiet = os.clock() + (if T.ok then 1.5 else 0.6)
		noteText.RichText, noteText.Text, noteText.TextSize = true, text, if small then 14 else 17
		local plain = string.gsub(text, "<[^>]+>", "")
		local h = TextService:GetTextSize(plain, noteText.TextSize, noteText.Font, Vector2.new(inner, 1000)).Y
		note.Size = UDim2.fromOffset(w, math.max(h + 18, if okBtn.Visible then 58 else 44))
		noteText.Size = UDim2.new(0, inner, 1, 0)
	end
	local box = if T.pressing or veiled then spotOfLesson(T, layer) else nil
	-- the card: under the stage pill while planning (the menu has the bottom), under the stage for a press
	note.Position = if T.pressing
		then UDim2.new(0.5, 0, 1, -note.Size.Y.Offset - 14)
		else UDim2.new(0.5, 0, 0, if small then 48 else 60)
	shade(if veiled then box or Rect.new(root.AbsolutePosition, root.AbsolutePosition) else nil)
	lit(box, 0, 6) -- (inside the veil's 8-unit gap, so the ring covers no words beside its control: QA sweep, PLAY-15)
end

-- Who sees what: the offer until the fight starts, the lessons during it, nothing once the intro is done.
local function layout()
	local playerPills = root:FindFirstChild("Player") :: GuiObject?
	if playerPills then
		-- (a Rumble battle's press strip has the top left, and its lessons pay nothing: no purses)
		-- (nor in a campaign battle, where HudRumble hides them: QA sweep, PLAY-33)
		-- (the tutorial's ranch tour shows them: S.tourNav)
		playerPills.Visible = (not S.intro or S.tourNav == true or (S.lesson == true and teach == nil))
			and S.rumbleOver == nil
	end
	-- (in Rumble Turns Skip has LEAVE's corner, which a scripted battle leaves empty: a phone's dial is under the old spot)
	skip.Position = if rumbles() then UDim2.new(1, -12, 0, 12) else UDim2.new(1, -16, 0, 78)
	Hud.navShown()
end

-- The Professor's battle `battle` starts, from the offer or the card between battles.
local function begin()
	local card = if offer.Visible then offer elseif between.Visible then between else nil
	if card == nil then
		return
	end
	card.Visible, skip.Visible = false, false
	if rumbles() then -- before the battle's first message: its first draw asks S.teach
		teach = teachOf(battle)
		S.teach = teach
		-- over the battle's layer (25) and the veil (26)
		note.ZIndex, between.ZIndex, bye.ZIndex = 27, 29, 29
	end
	local ok, code = request:InvokeServer("intro", "fight", battle)
	if code == "passed" then -- it could not be started for a while: the server counted it won (decision 0170)
		S.lesson = true
		Hud.introWon(battle)
		return
	elseif not ok then
		unteach()
		card.Visible = true
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
		return
	end
	S.strikes, S.fired, S.lesson = 0, {}, true
	S.music("boss")
	if teach then -- (teachFrame shows its card)
		layout()
		return
	end
	shieldsAt = player:GetAttribute("ShieldAt")
	which.Text = `Battle {battle} of {BATTLES}`
	teaching = StationIntro.FIGHTS[battle].setup.lessons or {}
	for id, chip in chips do
		chip.Visible = teaching[id] == true
	end
	steps.Visible, note.Visible = true, true
	layout()
end
toBattle.Activated:Connect(begin)
nextBattle.Activated:Connect(begin)
-- From the welcome to the team card.
local function toTeam()
	if welcome.Visible then
		welcome.Visible, offer.Visible, upAt = false, true, os.clock()
	end
end
startButton.Activated:Connect(toTeam)
-- Leaving a replay asks once, as a battle's LEAVE does (QA sweep, RUM-7: one tap ended the whole tutorial): the
-- button reads SURE? for a few seconds, and a second press in that time leaves. Never shown to a first-time player,
-- whom the server refuses too.
local sureAt = -math.huge
skip.Activated:Connect(function()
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
	S.lesson = false -- before the server answers: the cleared fight's "intro" message then shows no goodbye
	local ok, code = request:InvokeServer("intro", "skip", 1)
	if not ok then
		S.lesson = fighting
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
		return
	end
	unteach()
	local out = fighting or between.Visible -- out of the borrowed battles: the lessons go and the field is cleared
	welcome.Visible, offer.Visible, between.Visible, steps.Visible, note.Visible = false, false, false, false, false
	lit(nil, 0)
	Hud.tourEnd()
	if out then
		S.music(nil)
		request:InvokeServer("home")
	end
end)
-- The goodbye's button: home, then the walk to the starter eggs (HudTour).
local function goHome()
	if not bye.Visible then
		return
	end
	bye.Visible = false
	S.music(nil)
	-- clears the field; a Rumble battle was in the arena, and this brings the player back to the ranch
	for _ = 1, 8 do -- (a character that is respawning refuses it: that takes five seconds)
		if request:InvokeServer("home") then
			break
		end
		task.wait(1)
	end
	if S.replaying then
		Style.toast(screen, WORDS.replayed, nil, "info")
	end
	Hud.tour()
end
home.Activated:Connect(goHome)
-- Space, Enter and a gamepad's A answer the card that is up. (Not the event's own "used": after a battle the fight
-- still holds Space for its presses, PressPops.listen. The waits keep the battle's last presses off a card.)
UserInputService.InputBegan:Connect(function(input)
	local key = input.KeyCode
	local cover = player.PlayerGui:FindFirstChild("StationsLoading") :: ScreenGui?
	if UserInputService:GetFocusedTextBox() ~= nil or (cover and cover.Enabled) then
		return
	elseif key ~= Enum.KeyCode.Space and key ~= Enum.KeyCode.Return and key ~= Enum.KeyCode.ButtonA then
		return
	end
	local waited = os.clock() - upAt
	if welcome.Visible and waited > 0.5 then
		toTeam()
	elseif (offer.Visible and waited > 0.5) or (between.Visible and waited > 1) then
		begin()
	elseif bye.Visible and waited > 1.5 then
		goHome()
	end
end)

-- The save arrived or changed. A player who has not finished the tutorial is put at its step (StationIntro.step):
-- the welcome, or, with the battles won, the walk and the tour.
function Hud.intro()
	local step = if S.profile then StationIntro.step(S.profile) else nil
	if step and not S.intro and not (S.toured and step == "ranch") then
		S.intro = true
		show(nil)
		if step == "battles" then
			battle, upAt, welcome.Visible = 1, os.clock(), true
		else
			Hud.tour()
		end
	elseif not step and S.intro and not (S.replaying or bye.Visible or S.lesson) then -- finished, or done elsewhere
		welcome.Visible, offer.Visible, between.Visible = false, false, false
		Hud.tourEnd()
	end
	layout()
end
Hud.introLayout = layout

-- The Professor's battle `k` is won: the lessons go; the card for the next battle comes, or after the last the
-- goodbye.
function Hud.introWon(k: number?)
	if not S.lesson then -- skipped during the fight: no goodbye
		return
	end
	S.lesson = false
	local rumble = teach ~= nil
	unteach()
	steps.Visible, note.Visible = false, false
	lit(nil, 0)
	dim.BackgroundTransparency, ring.Visible = 1, false
	if (k or BATTLES) < BATTLES then
		battle = (k :: number) + 1
		wonText.Text = string.format(WORDS.won, k :: number, BATTLES)
		local fights: any = if rumble then StationIntro.RUMBLE else StationIntro.FIGHTS
		nextText.Text = string.format(WORDS.next, fights[battle].teaches)
		Style.sound("claim")
		upAt = os.clock()
		between.Visible = true
		layout()
		return
	end
	task.spawn(function() -- the legends go home: they fade one by one (the IntroOwn board)
		task.wait(1.2)
		local folder = workspace:FindFirstChild(
			player:GetAttribute("Rumble") or player:GetAttribute("FightFolder") or `WaveShow{player.UserId}`
		)
		for _, m in (if folder then folder:GetDescendants() else {}) do
			if m:IsA("Model") and m:GetAttribute("Side") == 1 then
				for _, part in m:GetDescendants() do
					if part:IsA("BasePart") then
						game:GetService("TweenService"):Create(part, TweenInfo.new(0.8), { Transparency = 1 }):Play()
					end
				end
				task.wait(0.7)
			end
		end
	end)
	S.music("win")
	Style.sound("claim")
	if rumble then
		giftCards()
	end
	home.Text = if S.replaying then WORDS.ranch else WORDS.walk
	upAt = os.clock()
	bye.Visible = true
	layout()
end

RunService.Heartbeat:Connect(function()
	skip.Visible = S.replaying == true
		and (welcome.Visible or offer.Visible or between.Visible or S.lesson == true or S.tourNav == true)
	if not S.lesson then
		if dim.BackgroundTransparency < 1 then
			lit(nil, 0)
		end
		return
	elseif teach then
		teachFrame()
		return
	end
	done.tap = done.tap or (S.strikes or 0) >= TAPS
	for _, press in { "ring", "needle", "chain", "mash" } do
		done[press] = done[press] or (S.fired ~= nil and S.fired[press] == true)
	end
	done.shield = done.shield or player:GetAttribute("ShieldAt") ~= shieldsAt
	for _, lesson in LESSONS do
		local chip = chips[lesson.id]
		chip.BackgroundColor3 = if done[lesson.id] then N.gold else N.glass
		chip.TextColor3 = if done[lesson.id] then Color3.fromRGB(42, 22, 64) else N.text
	end
	-- the lesson the fight stands still for; once it goes on, the clicks are counted up to TAPS
	local held = player:GetAttribute("Lesson")
	local now = if type(held) == "string"
		then lessonOf[held]
		elseif teaching.tap and not done.tap then lessonOf.tap
		else nil
	note.Visible = now ~= nil
	lit(if type(held) == "string" then spotOf(held) else nil, if held == "tap" then 0.25 else 0.45)
	if now then
		local words = if Style.touch() then now.phone else now.says
		local count = if now.id == "tap" then ` ({math.min(S.strikes or 0, TAPS)} of {TAPS})` else ""
		noteText.Text = words .. count .. (if held then "\nThe battle waits for you" else "")
	end
end)

-- A player who has finished sees the tutorial again (the Sound panel's "Replay the intro"; QA sweep, RUM-7: it was
-- an admin test): the welcome, the three battles, the goodbye and the ranch tour. The server gives nothing a second
-- time, and the replay may be left.
function Hud.replayIntro()
	if S.intro or S.fighting or S.profile == nil or not StationIntro.mayLeave(S.profile) then
		return
	end
	S.replaying, S.intro, battle, upAt = true, true, 1, os.clock()
	welcome.Visible = true
	show(nil)
	layout()
end

return nil
