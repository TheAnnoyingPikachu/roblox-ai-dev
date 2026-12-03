--!strict
-- The intro (decisions 0116 and 0158, the Intro boards): the Professor's offer, his three battles on loan with the
-- lessons in each, the card between them, and the goodbye, where the starter eggs hatch the player's own team.
-- Shown to a save that has not done it; the server ends it (the last battle won, or skipped).
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationIntro = require(Shared:WaitForChild("StationIntro"))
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
local BATTLES = #StationIntro.FIGHTS
local battle = 1 -- the Professor's battle being fought, or next
local teaching: { [string]: boolean } = {} -- the lessons of the battle being fought

-- The offer: one card and one button. Nothing else is on screen until the intro is over.
local offer = Style.panel(root, UDim2.fromOffset(640, 356))
offer.Name, offer.Visible, offer.ZIndex = "IntroOffer", false, 9
offer.AnchorPoint, offer.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.52)
do
	Style.small(offer, "THE PROFESSOR", 13, C.muted, UDim2.fromOffset(200, 16)).Position = UDim2.fromOffset(24, 18)
	local loan = Style.chip(offer, `ON LOAN · {BATTLES} BATTLES`, C.accent)
	loan.AnchorPoint, loan.Position = Vector2.new(1, 0), UDim2.new(1, -22, 0, 14)
	local says = Style.text(
		offer,
		`The Legion is at the castle. Take my team for {BATTLES} battles, then I'll give you eggs for your own.`,
		21,
		C.text
	)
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
local toBattle = Style.button(offer, "To battle", function() end, "good", UDim2.fromOffset(280, 60))
toBattle.AnchorPoint, toBattle.Position, toBattle.TextSize = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -22), 26
Style.radius(toBattle, 18)
local space = Style.key(toBattle, "Space")
space.AnchorPoint, space.Position = Vector2.new(1, 0.5), UDim2.new(1, -14, 0.5, 0)
local skip = Style.button(root, "Skip intro", function() end, "ghost", UDim2.fromOffset(120, 40))
skip.Name, skip.Visible, skip.ZIndex, skip.TextSize = "IntroSkip", false, 9, 15
-- shown at once and through the lessons (SHANNON, 2026-11-25: "add a tutorial skip"): top right, under the
-- fight's knockout badge and above the messages (the level pill has the top left in a fight)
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
local nextBattle = Style.button(between, "Next battle", function() end, "good", UDim2.fromOffset(260, 56))
nextBattle.AnchorPoint, nextBattle.Position, nextBattle.TextSize = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -22), 24
Style.radius(nextBattle, 18)
local nextKey = Style.key(nextBattle, "Space")
nextKey.AnchorPoint, nextKey.Position = Vector2.new(1, 0.5), UDim2.new(1, -14, 0.5, 0)

-- The goodbye: the win is loud, the goodbye is short, and the Professor's eggs hatch the player's own team.
local bye = Style.panel(root, UDim2.fromOffset(560, 262))
bye.Name, bye.Visible, bye.ZIndex = "IntroBye", false, 9
bye.AnchorPoint, bye.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
do
	local title = Style.text(bye, "The Legion is beaten!", 32, C.text, UDim2.new(1, -48, 0, 40))
	title.Position, title.TextXAlignment = UDim2.fromOffset(24, 18), Enum.TextXAlignment.Center
	local says = Style.text(
		bye,
		"The Professor's team heads home. These eggs are for a team of your own.",
		17,
		C.muted,
		UDim2.new(1, -48, 0, 24)
	)
	says.Position, says.TextXAlignment = UDim2.fromOffset(24, 62), Enum.TextXAlignment.Center
	local gift = Style.card(bye, UDim2.new(1, -48, 0, 70), C.accent)
	gift.Position = UDim2.fromOffset(24, 100)
	Style.icon(gift, "egg", 50).Position = UDim2.fromOffset(12, 10)
	local what = Style.text(
		gift,
		`{StationIntro.EGGS} Starter Eggs and {StationIntro.COINS} coins`,
		19,
		C.text,
		UDim2.new(1, -84, 0, 24)
	)
	what.Position = UDim2.fromOffset(72, 12)
	Style.small(
		gift,
		"Any animal can hatch, and one is rare or better. They hatch right now.",
		13,
		C.muted,
		UDim2.new(1, -84, 0, 18)
	).Position =
		UDim2.fromOffset(72, 38)
end
local home = Style.button(bye, "Hatch my team", function() end, "primary", UDim2.fromOffset(260, 52))
home.AnchorPoint, home.Position, home.TextSize = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -20), 22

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
-- the field goes `dark` (0 to 1) round a gold ring on `target`
local function lit(target: (GuiObject | Rect)?, dark: number)
	local goal = if target then 1 - dark else 1
	dim.BackgroundTransparency += (goal - dim.BackgroundTransparency) * 0.15
	ring.Visible = target ~= nil
	if target then
		local box = if typeof(target) == "Rect"
			then target
			else Rect.new(target.AbsolutePosition, target.AbsolutePosition + target.AbsoluteSize)
		local size = Vector2.new(box.Width, box.Height) + Vector2.new(24, 24)
		local middle = (box.Min + box.Max) / 2
		ring.Position, ring.Size = UDim2.fromOffset(middle.X, middle.Y), UDim2.fromOffset(size.X, size.Y)
		ringEdge.Transparency = 0.25 + 0.25 * math.sin(os.clock() * 6)
	end
end

local shieldsAt = player:GetAttribute("ShieldAt")
local done: { [string]: boolean } = {}

-- Who sees what: the offer until the fight starts, the lessons during it, nothing once the intro is done.
local function layout()
	local playerPills = root:FindFirstChild("Player") :: GuiObject?
	if playerPills then
		playerPills.Visible = not S.intro or S.lesson == true
	end
	Hud.navShown()
end

-- The Professor's battle `battle` starts, from the offer or the card between battles.
local function begin()
	local card = if offer.Visible then offer elseif between.Visible then between else nil
	if card == nil then
		return
	end
	card.Visible, skip.Visible = false, false
	local ok, code = request:InvokeServer("intro", "fight", battle)
	if not ok then
		card.Visible = true
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
		return
	end
	S.strikes, S.fired, S.lesson = 0, {}, true
	shieldsAt = player:GetAttribute("ShieldAt")
	which.Text = `Battle {battle} of {BATTLES}`
	teaching = StationIntro.FIGHTS[battle].setup.lessons or {}
	for id, chip in chips do
		chip.Visible = teaching[id] == true
	end
	steps.Visible, note.Visible = true, true
	S.music("boss")
	layout()
end
toBattle.Activated:Connect(begin)
nextBattle.Activated:Connect(begin)
-- (not the event's own "used": after a battle the fight still holds Space for its presses, PressPops.listen)
UserInputService.InputBegan:Connect(function(input)
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	if input.KeyCode == Enum.KeyCode.Space and not typing and (offer.Visible or between.Visible) then
		begin()
	end
end)
-- The Professor's eggs hatch here and now, one scene after another (the server only opens one that is due; the
-- save with them may come in a moment after the intro ends).
local function hatchStarters()
	task.spawn(function()
		for _ = 1, StationIntro.EGGS do
			local opened = false
			for _ = 1, 40 do -- (an egg is due five seconds after the intro ends: a few tries at most)
				while os.clock() < S.hatchFree do
					task.wait(0.1)
				end
				local k = nil
				for j, e in if S.profile then S.profile.eggs else {} do
					if e.quick and e.since then
						k = j
						break
					end
				end
				if k then
					S.hatchFree = os.clock() + 2 -- until "hatched" says how long its scene shows
					opened = request:InvokeServer("open", k)
					if opened then
						break
					end
					S.hatchFree = 0
				end
				task.wait(0.5)
			end
			if not opened then
				return
			end
			task.wait(1) -- the save's change, with the egg gone, comes in meanwhile
		end
	end)
end
skip.Activated:Connect(function()
	local fighting = S.lesson == true
	S.lesson = false -- before the server answers: the cleared fight's "intro" message then shows no goodbye
	local ok, code = request:InvokeServer("intro", "skip", 1)
	if not ok then
		S.lesson = fighting
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
		return
	end
	if fighting or between.Visible then -- out of the borrowed battles: the lessons go and the field is cleared
		steps.Visible, note.Visible, between.Visible = false, false, false
		lit(nil, 0)
		S.intro = false
		S.music(nil)
		request:InvokeServer("home")
		layout()
	end
	hatchStarters() -- a skip gives the eggs too
end)
home.Activated:Connect(function()
	bye.Visible = false
	S.intro = false
	S.music(nil)
	request:InvokeServer("home") -- clears the field and walks nobody anywhere: they never left the ranch
	layout()
	hatchStarters()
end)

-- The save arrived or changed: show the offer to a save that has not done the intro.
function Hud.intro()
	local due = S.profile ~= nil and not S.profile.intro
	if due and not S.intro then
		S.intro = true
		offer.Visible = true
		show(nil)
	elseif not due and S.intro and not bye.Visible and not S.lesson then -- skipped, or done elsewhere
		S.intro = false
		offer.Visible, skip.Visible, between.Visible = false, false, false
	end
	layout()
end

-- The Professor's battle `k` is won: the lessons go; the card for the next battle comes, or after the last the
-- goodbye.
function Hud.introWon(k: number?)
	if not S.lesson then -- skipped during the fight: no goodbye
		return
	end
	S.lesson = false
	steps.Visible, note.Visible = false, false
	lit(nil, 0)
	dim.BackgroundTransparency, ring.Visible = 1, false
	if (k or BATTLES) < BATTLES then
		battle = (k :: number) + 1
		wonText.Text = `Battle {k} of {BATTLES} won!`
		nextText.Text = `Next: {StationIntro.FIGHTS[battle].teaches}`
		Style.sound("claim")
		between.Visible = true
		layout()
		return
	end
	task.spawn(function() -- the legends go home: they fade one by one (the IntroOwn board)
		task.wait(1.2)
		local folder = workspace:FindFirstChild(player:GetAttribute("FightFolder") or `WaveShow{player.UserId}`)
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
	bye.Visible = true
	layout()
end

RunService.Heartbeat:Connect(function()
	skip.Visible = offer.Visible or between.Visible or S.lesson == true
	if not S.lesson then
		if dim.BackgroundTransparency < 1 then
			lit(nil, 0)
		end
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

return nil
