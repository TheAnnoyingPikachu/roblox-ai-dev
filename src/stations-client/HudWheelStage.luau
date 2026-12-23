--!strict
-- The Wheel Duel stage preview (decision 0199, P4) and its round (P5): the team and a region's foes standing in a free
-- arena as a battle stands them, the camera on them (`WheelStage`), a name over each, a LEAVE and, from P5, a round of
-- Wheel Duel on the stage (`WheelRound`): PLAY ROUND for the person's own screens along the bottom (`WheelPlay`, P5b) or
-- WATCH BOT for a bot's play, while this says what is happening and how charged each animal's power bar is. Admins open it from the admin menu's Spawn tab ("Stage Preview", or "Boss
-- Preview" for a region's boss and two guards). The server stands the models (`Rumble.wheel`, the `wheel_stage`
-- request) and sends "wheel" on the Fx event; nothing here pays, saves or reaches a run. The Wheel campaign (P10b,
-- `wheel_campaign`) stands the same stage a level at a time: the stage message adds `campaign` (the run), the answer
-- to the input that ends a fight adds `done` (what it came to and what it paid), and the button after the round is
-- NEXT LEVEL (`wheel_next`); only the person plays it, the server judges and pays. The daily bounty and the weekly tower
-- (P12d, `wheel_bounty` and `wheel_tower`) stand the same stage with a `kind` in `campaign`: their header is the twist or
-- the floor, their result has no stars or banked share (neither counts), and the button is the next floor, a new climb
-- or another try at an unwon bounty. LEAVE is `rumble_leave`, and an idle preview ends as an idle battle does. One part of the HUD: Hud.client.luau loads the parts in order, and
-- HudApp holds what they share.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Style = require(script.Parent:WaitForChild("Style"))
local Kit = require(script.Parent:WaitForChild("WheelHudKit"))
local WheelPlay = require(script.Parent:WaitForChild("WheelPlay"))
local WheelRound = require(script.Parent:WaitForChild("WheelRound"))
local WheelStage = require(script.Parent:WaitForChild("WheelStage"))
local ReelCards = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ReelCards"))
local RumbleData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RumbleData"))
local StationRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StationRules"))
local WheelLesson = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WheelLesson"))
local WheelShow = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WheelShow"))
local WheelMode = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WheelMode"))
local remotes = ReplicatedStorage:WaitForChild("StationsRemotes")
local request = remotes:WaitForChild("Request") :: RemoteFunction
local fx = remotes:WaitForChild("Fx") :: RemoteEvent
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local Hud = App.Hud
local screen = App.screen

local N = Style.N

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.Enabled = "WheelStagePreview", false, true, false
gui.DisplayOrder, gui.ZIndexBehavior = screen.DisplayOrder + 1, Enum.ZIndexBehavior.Sibling
gui.Parent = screen.Parent
local function label(size: number, y: number, h: number, colour: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Size, t.AnchorPoint, t.Position = UDim2.fromOffset(520, h), Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, y)
	t.BackgroundTransparency, t.Font, t.TextSize = 1, Enum.Font.FredokaOne, size
	t.TextColor3, t.Text = colour, ""
	Style.outline(t)
	t.Parent = gui
	return t
end
local line, small = label(28, 50, 36, N.gold), label(18, 86, 24, N.muted) -- what the round is doing now

-- The intro's lesson (decision 0199, P13d): what to do at the step the round has reached. Every word of it is here, one
-- for each of `WheelLesson.STEPS` (a spec holds the two together). A step shows the first time its phase asks the person
-- and stays up while that phase goes on; the next phase puts its own up, or none.
local LESSON_WORDS: { [string]: string } = {
	reels = "Tap to stop the move reel, then the effect reel. Where they land is what your animal does.",
	lock = "Not happy with the roll? Redraw the move or the card (once a round), or lock it in.",
	order = "Drag the plays into the order you want them to happen.",
	aim = "Choose who each play hits.",
	qte = "Press the buttons as they show, on the beat: the better the timing, the harder the hit.",
	parry = "The Legion strikes! Press in time to parry and take less of the blow.",
	special = "An animal's power is full: unleash its special, or spin as usual.",
}
local noteBox = Style.glass(gui, UDim2.fromOffset(520, 64))
noteBox.AnchorPoint, noteBox.Visible = Vector2.new(0.5, 0), false
Style.pad(noteBox, 8)
local noteText = Style.text(noteBox, "", 18, N.text, UDim2.fromScale(1, 1))
noteText.TextXAlignment = Enum.TextXAlignment.Center
local taught: { [string]: boolean } = {} -- the steps shown on this stage
local notePhase: string? = nil -- the phase the prompt on show belongs to

local play: TextButton
local watch: TextButton
local again: TextButton

-- the round line along the top: the fight, the round, whose roll, the chain
local pill, setPill = Kit.roundLine(gui)
pill.Position = UDim2.new(0.5, 0, 0, 8)
local pillFit = Instance.new("UIScale")
pillFit.Parent = pill

-- the chips along the foot of the deck, one a team animal (the deck is `WheelPlay`'s, below)
local deck = WheelPlay.new(gui) -- the player's own screens, along the bottom while a round runs
local CHIP_X, CHIP_W = { 19, 262, 506, 750 }, 231 -- the boards' four across, at the deck's own scale
local chips: { Kit.Chip } = {}
local lastShown: any = nil
local lastStatus: WheelRound.Status = { fight = 1, round = 0, chain = 0, label = "", active = 0, offer = false }
local CREAM, GOLD = Color3.fromRGB(255, 246, 220), Color3.fromRGB(255, 210, 60)

local function refresh()
	local st = lastStatus
	local parts: { Kit.Part } = { { text = `FIGHT {st.fight}`, colour = CREAM } }
	if st.round > 0 then
		table.insert(parts, { text = `ROUND {st.round}`, colour = GOLD })
	end
	if st.label ~= "" then
		table.insert(parts, { text = st.label, colour = Color3.fromRGB(106, 208, 255) })
	end
	table.insert(parts, { text = `CHAIN {math.floor(st.chain * 100 + 0.5)}%`, colour = Color3.fromRGB(217, 207, 232) })
	setPill(parts)
	for i, c in chips do
		local u = if lastShown then lastShown.me[i] else nil
		if u then
			local mine = st.active == i
			c.set({ hp = u.hp, maxHp = u.maxHp, pw = u.pw, down = u.down, active = mine, offer = mine and st.offer })
		end
	end
end

-- The deck takes the foot of the screen, the round line the top, and the lines of the round sit under it.
local function tighten()
	local cam = Workspace.CurrentCamera
	local s = if cam then WheelPlay.scale(cam.ViewportSize) else 1
	local tight = Style.compact(screen.AbsoluteSize.Y)
	pillFit.Scale = s
	local top = 8 + 33 * s + 6
	line.TextSize, line.Position = if tight then 22 else 28, UDim2.new(0.5, 0, 0, top)
	small.TextSize, small.Position = if tight then 15 else 18, UDim2.new(0.5, 0, 0, top + (if tight then 26 else 36))
	local lift = (Kit.CHIP_H + 6) * s + 18 -- (the buttons sit over the chips, not on them)
	play.Position, watch.Position = UDim2.new(0.5, 6, 1, -lift), UDim2.new(0.5, -6, 1, -lift)
	again.Position = UDim2.new(0.5, 0, 1, -lift)
	noteBox.Position = UDim2.new(0.5, 0, 0, top + (if tight then 52 else 70))
end

local function build(fighters: { any })
	for _, c in chips do
		c.root:Destroy()
	end
	chips = {}
	for i, f in fighters do
		chips[i] = Kit.chip(deck.chips, f.class, CHIP_X[i] or 0, CHIP_W)
		local u = { hp = f.have or f.hp, maxHp = f.hp, pw = f.charge or 0, down = false }
		lastShown = lastShown or { me = {} }
		lastShown.me[i] = u
	end
	refresh()
end

-- A chip's name and portrait come from its model, which streams in a moment after the stage is stood.
local function dress()
	for _ = 1, 20 do
		local bare = 0
		for i, c in chips do
			local m = WheelStage.model(1, i)
			local sp, va = if m then m:GetAttribute("Species") else nil, if m then m:GetAttribute("Variant") else nil
			if m and type(sp) == "string" then
				c.face(
					tostring(m:GetAttribute("StageName") or sp),
					StationRules.assetOf(sp, if type(va) == "string" then va else nil)
				)
			else
				bare += 1
			end
		end
		if bare == 0 then
			return
		end
		task.wait(0.25)
	end
end

local last = { stage = 1, n = 3, boss = 0 } -- the request that stood this stage, for AGAIN
local show: any, seed = nil, 0 -- the last "wheel" message's sheet and seed
local info: any, done: any = nil, nil -- a Wheel campaign level's run (the stage message's `campaign`), and what its fight came to (the answer's `done`)
local againAsk = "wheel_next" -- what the button after a campaign fight asks for: the next level, or a new climb

-- What a campaign fight came to: the title, the line under it and what the button says.
local function verdict(d: any): (string, string, string)
	local parts = {}
	local note = d.note
	if d.kind == "next" or d.kind == "cleared" then
		table.insert(parts, `{d.stars} STAR{if d.stars == 1 then "" else "S"}`)
	end
	if note and note.banked then
		table.insert(parts, if note.banked.already then "already banked today" else `+{note.banked.coins} coins`)
	end
	local settled = note and note.settled
	if settled then
		local names = {}
		for _, id in settled.cards do
			table.insert(names, ReelCards.name(id))
		end
		table.insert(
			parts,
			`region pay +{settled.coins} coins` .. (if #names > 0 then `, cards: {table.concat(names, ", ")}` else "")
		)
	end
	local pay = table.concat(parts, "  ·  ")
	if d.kind == "next" then
		return `LEVEL {d.level} WON`, pay, "NEXT LEVEL"
	elseif d.kind == "cleared" then
		return "REGION CLEARED", pay, "PLAY AGAIN"
	elseif d.kind == "retry" then
		return "THE BOSS WON THIS ONE", "your team is rested: one more go", "TRY THE BOSS AGAIN"
	end
	return "DEFEAT", "the run starts again at level 1", "START AGAIN"
end

-- What a bounty or a climb came to (P12d): no stars and no banked share, because neither counts. The button is nil when
-- there is nothing to press (a won bounty is claimed for the day: LEAVE is the way out); the last is the request it asks.
local function modeVerdict(d: any, kind: string, floor: number): (string, string, string?, string?)
	local note = d.note
	if kind == "bounty" then
		if d.kind ~= "cleared" then
			return "BOUNTY LOST", "Nothing is lost: today's bounty is still there to try", "TRY AGAIN", "wheel_bounty"
		end
		local p = note and note.bounty
		if p == nil then
			return "BOUNTY WON", "Today's bounty was claimed already", nil, nil
		end
		local parts = { `+{p.coins} coins`, `+{p.xp} XP` }
		if p.train and p.train > 0 then
			table.insert(parts, `training {p.train // 60} min sooner`)
		end
		if p.card then
			table.insert(parts, "a power card")
		end
		return "BOUNTY WON", table.concat(parts, " · "), nil, nil
	end
	local t = note and note.tower
	local pay = if t
		then `best this week: floor {t.best}` .. (if t.coins > 0 then `  ·  {t.coins} coins this climb` else "")
		else ""
	if d.kind == "next" then
		return `FLOOR {floor} CLEARED`, pay, "NEXT FLOOR", "wheel_next"
	elseif d.kind == "cleared" then
		return "TOP OF THE TOWER!", pay, "CLIMB AGAIN", "wheel_tower"
	end
	return `THE CLIMB ENDS ON FLOOR {floor}`, pay, "CLIMB AGAIN", "wheel_tower"
end

local leave: TextButton
local sure = false -- LEAVE has been pressed once on a level that is still on, and asks again
local function close()
	if not gui.Enabled then
		return
	end
	sure, leave.Text = false, "LEAVE"
	WheelRound.stop()
	noteBox.Visible = false
	gui.Enabled = false
	WheelStage.leave()
	S.fighting = false
	Hud.navShown()
	if info and info.kind == "lesson" and done then
		Hud.lessonWon() -- (the win was judged while its last moves were still playing: it counts)
	elseif Hud.lessonClosed then -- (the intro's lesson, closed before it was won: the Professor asks again)
		Hud.lessonClosed()
	end
end

-- LEAVE. Backing out of a campaign level that is still on ends the run (the card battle's LEAVE asks first, QA sweep PLAY-42),
-- and out of the intro's lesson loses it, so those ask once: the button reads SURE? and the next press leaves. A result on
-- the screen (the run is kept between levels), a bounty, a climb and an admin's preview leave at once.
local leaving = false
local function leaveNow()
	local kind = if info then info.kind or "campaign" else nil
	if (kind == "campaign" or kind == "lesson") and done == nil and not sure then
		sure, leave.Text = true, "SURE?"
		Style.toast(
			screen,
			if kind == "lesson"
				then "Leaving ends the lesson: the Professor starts it again."
				else "Leaving ends this run: it goes back to level 1. Coins and XP are kept.",
			5,
			"info"
		)
		task.delay(5, function()
			if sure then
				sure, leave.Text = false, "LEAVE"
			end
		end)
		return
	elseif leaving then
		return
	end
	leaving = true
	request:InvokeServer("rumble_leave") -- (the server's closed message comes too: close is safe twice)
	leaving = false
	close()
end
leave = Style.button(gui, "LEAVE", leaveNow, "ghost", UDim2.fromOffset(120, 44))
leave.AnchorPoint, leave.Position, leave.ZIndex = Vector2.new(1, 0), UDim2.new(1, -14, 0, 10), 50 -- (over the deck)

local watchHooks: WheelRound.Hooks = {
	caption = function(a, b)
		line.Text, small.Text = a, b or ""
	end,
	shown = function(s)
		lastShown = s
		refresh()
	end,
	status = function(st)
		lastStatus = st
		refresh()
	end,
	finished = function(result) -- (a round that could not play keeps its own caption)
		noteBox.Visible, notePhase = false, nil
		if info then -- (a campaign level: the server's word on it, which came with the answer that ended it)
			local kind = info.kind or "campaign"
			if kind == "lesson" then -- (it cannot be lost: the win, then HudIntro takes the player home to carry on)
				if done then
					line.Text, small.Text, again.Visible = "LESSON WON", "Well done! You know the Wheel", false
					Hud.lessonWon()
				else
					small.Text = "The lesson stopped: LEAVE, and the Professor starts it again"
				end
				return
			end
			if done then
				local button: string?
				againAsk = "wheel_next"
				if kind == "campaign" then
					line.Text, small.Text, again.Text = verdict(done)
					button = again.Text
				else
					local title, sub, text, ask = modeVerdict(done, kind, info.floor or 0)
					line.Text, small.Text, button = title, sub, text
					if text then
						again.Text, againAsk = text, ask or "wheel_next"
					end
				end
				again.Visible = button ~= nil
			elseif kind == "campaign" then -- (the server stopped answering: its level is still on, and LEAVE would give the run up)
				small.Text = "LEAVE gives this level and the run up; wait 3 minutes and the run is kept"
			else
				small.Text = "The server stopped answering: LEAVE ends it"
			end
			return
		end
		if result == "won" or result == "lost" then
			line.Text, small.Text =
				if result == "won" then "ROUND WON" else "ROUND LOST", "AGAIN stands the stage afresh"
		end
		again.Visible = true
	end,
}
-- The person is about to be asked in `phase`: the lesson's prompt for it, once.
local function asking(phase: string)
	if info == nil or info.kind ~= "lesson" then
		return
	end
	local id = WheelLesson.step(phase, taught)
	if id then
		taught[id] = true
		notePhase, noteText.Text, noteBox.Visible = phase, LESSON_WORDS[id] or "", true
	elseif notePhase ~= phase then
		notePhase, noteBox.Visible = nil, false
	end
end
local playHooks: WheelRound.Hooks = {
	asking = asking,
	caption = watchHooks.caption,
	shown = watchHooks.shown,
	finished = watchHooks.finished,
	status = watchHooks.status,
	play = deck,
}

local function begin(hooks: WheelRound.Hooks)
	if show then
		play.Visible, watch.Visible = false, false
		WheelRound.begin(show, seed, hooks)
	end
end
play = Style.button(gui, "PLAY ROUND", function()
	begin(playHooks)
end, "primary", UDim2.fromOffset(200, 44))
play.AnchorPoint, play.Position, play.Visible = Vector2.new(0, 1), UDim2.new(0.5, 6, 1, -18), false
watch = Style.button(gui, "WATCH BOT", function()
	begin(watchHooks)
end, "night", UDim2.fromOffset(170, 44))
watch.AnchorPoint, watch.Position, watch.Visible = Vector2.new(1, 1), UDim2.new(0.5, -6, 1, -18), false
local function againNow()
	again.Visible = false
	if info then -- (a campaign: the level after this one, or the region again; a climb's next floor or a new climb)
		local ok, code = request:InvokeServer(againAsk)
		if not ok then
			again.Visible = true
			Style.toast(screen, App.REFUSED[code] or `Can't do that ({code})`, nil, "bad")
		end
		return
	end
	request:InvokeServer("wheel_stage", last.stage, last.n, last.boss) -- (stands it afresh: the models are whole again)
end
again = Style.button(gui, "AGAIN", againNow, "primary", UDim2.fromOffset(250, 44))
again.AnchorPoint, again.Position, again.Visible = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -18), false
-- (the pad has A and Select for these, below: the engine's own selection of a button would fire it as well, or in its place)
leave.Selectable, play.Selectable, watch.Selectable, again.Selectable = false, false, false, false

-- A pad's way through the stage (P14a): A takes the button on offer (the round, or what follows it) and Select leaves, as the
-- Professor's bubbles do. During a round the deck's own binding takes A and the rest (it sinks them: `processed`), so only
-- Select reaches this, and a pad player who wants out is not caught.
local padHint = Style.small(gui, "", 16, N.muted, UDim2.fromOffset(240, 44))
padHint.TextXAlignment, padHint.AnchorPoint = Enum.TextXAlignment.Right, Vector2.new(1, 0)
padHint.Position, padHint.Visible = UDim2.new(1, -14, 0, 58), false
local askedAt = math.huge -- when the button on offer came up: a press made in the verdict's first moments (a mashed A) is not for it
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not gui.Enabled then
		return
	elseif input.KeyCode == Enum.KeyCode.ButtonSelect then
		leaveNow() -- (not held to `processed`: the deck does not bind it, and it must always get a player out)
	elseif input.KeyCode == Enum.KeyCode.ButtonA and not processed and os.clock() - askedAt > 0.6 then
		if again.Visible then
			againNow()
		elseif play.Visible then
			begin(playHooks)
		end
	end
end)
RunService.Heartbeat:Connect(function()
	local ask = if gui.Enabled
		then (if again.Visible then again.Text elseif play.Visible then play.Text else nil)
		else nil
	if ask == nil then
		askedAt = math.huge
	elseif askedAt == math.huge then
		askedAt = os.clock()
	end
	local pad = gui.Enabled and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	padHint.Visible = pad
	if pad then
		padHint.Text = (if ask then `A  {ask}\n` else "") .. "SELECT  LEAVE"
	end
end)

local viewCam = Workspace.CurrentCamera
if viewCam then
	viewCam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		if gui.Enabled then
			tighten() -- (the deck refits itself; the round line, the captions and the buttons follow it)
		end
	end)
end

fx.OnClientEvent:Connect(function(kind: string, payload: any)
	if kind ~= "wheel" then
		return
	elseif payload.answer then -- (the judge's answer to a person's input: the round takes it)
		if payload.answer.done then
			done = payload.answer.done
		end
		WheelRound.answer(payload.answer.seq, payload.answer.applied)
		return
	end
	if payload.closed then
		close()
		if payload.why == "idle" then
			Style.toast(screen, "No move for five minutes, so the stage preview ended.", nil, "info")
		elseif payload.why == "late" then
			local mode = if info then info.kind or "campaign" else "campaign"
			Style.toast(
				screen,
				if mode == "campaign"
					then "Too slow: the stage closed. Your run is kept as this level began, for an hour."
					elseif mode == "bounty" then "Too slow: the stage closed. Today's bounty is still open."
					elseif
						mode == "lesson"
					then "Too slow: the stage closed. The lesson starts again from the Professor."
					else "Too slow: the stage closed and the climb ended. The floors you won still count.",
				nil,
				"info"
			)
		end
		return
	end
	WheelRound.stop()
	tighten()
	line.Text, small.Text = "", ""
	show, seed = payload.show, payload.seed
	info, done = payload.campaign, nil
	taught, notePhase, noteBox.Visible = {}, nil, false
	sure, leave.Text = false, "LEAVE"
	againAsk = "wheel_next"
	if info and info.kind == "bounty" then
		local twist = RumbleData.TWISTS[info.twist]
		line.Text = `DAILY BOUNTY  ·  {if twist then twist.name else tostring(info.twist)}`
		small.Text = WheelMode.about(info.twist)
	elseif info and info.kind == "lesson" then
		line.Text = "THE PROFESSOR'S LESSON"
		small.Text = "Your borrowed team can't be beaten: learn the Wheel"
	elseif info and info.kind == "tower" then
		line.Text = `WEEKLY TOWER  ·  FLOOR {info.floor}`
		small.Text = `region {info.stage}  ·  {info.level} of {info.levels}  ·  a loss ends the climb`
	elseif info then
		line.Text = `REGION {info.stage}  ·  LEVEL {info.level} OF {info.levels}`
		small.Text = if info.retry
			then "the boss again: your last go"
			elseif info.resumed then "your run, where you left it"
			else ""
	end
	lastShown = nil
	lastStatus = { fight = 1, round = 0, chain = 0, label = "", active = 0, offer = false }
	build(if show then show.fighters else {})
	task.spawn(dress)
	again.Text = "AGAIN" -- (a campaign result's own wording is not for the next stage)
	play.Visible, watch.Visible, again.Visible = show ~= nil, show ~= nil and info == nil, false -- (a campaign level is the person's: no bot)
	gui.Enabled = true
	S.fighting = true
	Hud.navShown()
	local cam = Workspace.CurrentCamera
	if cam then
		payload.rect = WheelPlay.rect(cam.ViewportSize) -- (the stage keeps clear of the deck the round draws)
	end
	WheelStage.setCalm(WheelShow.calm(S.profile, GuiService.ReducedMotionEnabled)) -- (the player's setting, as it is as the stage opens)
	WheelStage.enter(payload)
	if info and info.kind == "lesson" then -- (the lesson is the person's and starts itself: no button between the Professor and it)
		begin(playHooks)
	end
end)

local function start(boss: number)
	if S.fighting then
		Style.toast(screen, "Leave the battle first.", 3, "bad")
		return
	end
	App.show(nil)
	last = { stage = 1, n = 3, boss = boss }
	local ok, code = request:InvokeServer("wheel_stage", last.stage, last.n, last.boss)
	if not ok then
		Style.toast(screen, App.REFUSED[code] or `Can't do that ({code})`, nil, "bad")
	end
end

local function startCampaign(stage: number, fresh: number)
	if S.fighting then
		Style.toast(screen, "Leave the battle first.", 3, "bad")
		return
	end
	App.show(nil)
	local ok, code = request:InvokeServer("wheel_campaign", stage, fresh)
	if not ok then
		Style.toast(screen, App.REFUSED[code] or `Can't do that ({code})`, nil, "bad")
	end
end

local function startAside(ask: string)
	if S.fighting then
		Style.toast(screen, "Leave the battle first.", 3, "bad")
		return
	end
	App.show(nil)
	local ok, code = request:InvokeServer(ask)
	if not ok then
		Style.toast(screen, App.REFUSED[code] or `Can't do that ({code})`, nil, "bad")
	end
end

-- the admin test's way in: the admin menu's Spawn tab
if App.adminTests then
	for _, ask in
		{
			{ "Wheel Bounty (today's)", "wheel_bounty" },
			{ "Wheel Tower (a climb)", "wheel_tower" },
			{ "Wheel Lesson (the intro's)", "wheel_lesson" },
		}
	do
		Style.button(App.adminTests, ask[1], function()
			startAside(ask[2])
		end, "primary", UDim2.new(1, 0, 0, 44)).LayoutOrder =
			-1
	end
	local runs: { { name: string, stage: number, fresh: number } } = {
		{ name = "Wheel Campaign: region 1", stage = 1, fresh = 0 },
		{ name = "Wheel Campaign: region 1, new run", stage = 1, fresh = 1 },
		{ name = "Wheel Campaign: region 5", stage = 5, fresh = 0 },
		{ name = "Wheel Campaign: region 10", stage = 10, fresh = 0 },
	}
	for _, c in runs do
		Style.button(App.adminTests, c.name, function()
			startCampaign(c.stage, c.fresh)
		end, "primary", UDim2.new(1, 0, 0, 44)).LayoutOrder =
			-1
	end
	for _, kind in { { "Stage Preview", 0 }, { "Boss Preview", 1 } } do
		Style.button(App.adminTests, kind[1] :: string, function()
			start(kind[2] :: number)
		end, "primary", UDim2.new(1, 0, 0, 44)).LayoutOrder =
			-1
	end
end

return nil
