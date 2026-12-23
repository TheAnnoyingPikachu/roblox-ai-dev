--!strict
-- A person's turn at a Wheel Duel round (decision 0199, P5b): the deck along the bottom of the screen that the player's
-- own inputs come from, in a bot's place. `WheelRound` plays each batch of events on the stage and then `ask`s for the
-- next input; `ask` opens the screen for the phase the run waits in (the reels, the order board, the aim rings, a QTE),
-- yields until the person has answered, and returns the input to send (`WheelRound` sends it, and the server's judge
-- takes it: nothing here pays, saves or judges). A QTE is `WheelQte` run by `WheelJudge.host`, in whole ticks of its own
-- clock, and drawn by `WheelQteView`, with its seed from `WheelShow.qteSeed` kept in this one place; what is sent is
-- the presses it took, by tick, and not the hits, which the judge scores itself. Every key goes through `onKey`, so
-- the gamepad pass (P14) has one place to move to the Input Action System.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WheelJudge = require(Shared:WaitForChild("WheelJudge"))
local WheelQte = require(Shared:WaitForChild("WheelQte"))
local WheelShow = require(Shared:WaitForChild("WheelShow"))
local Style = require(script.Parent:WaitForChild("Style"))
local Kit = require(script.Parent:WaitForChild("WheelHudKit"))
local WheelPlanView = require(script.Parent:WaitForChild("WheelPlanView"))
local WheelQteView = require(script.Parent:WaitForChild("WheelQteView"))
local WheelReelsView = require(script.Parent:WaitForChild("WheelReelsView"))

local KEYS = "WheelPlayKeys"
local VIEWS_H = 220 -- the reels, order board and aim rings
local CHIPS = Kit.CHIP_H + 6 -- the team's chips under them
local DECK = Vector2.new(1000, VIEWS_H + CHIPS) -- the deck's design size, scaled to fit the screen
local MARGIN = 6
local QTE = Vector2.new(560, 340) -- WheelQteView's own size
local KEY_ACTION = {
	[Enum.KeyCode.Space] = "go",
	[Enum.KeyCode.Return] = "go",
	[Enum.KeyCode.ButtonA] = "go",
	[Enum.KeyCode.One] = "1",
	[Enum.KeyCode.Two] = "2",
	[Enum.KeyCode.Three] = "3",
	[Enum.KeyCode.Four] = "4",
	[Enum.KeyCode.R] = "r",
	[Enum.KeyCode.ButtonX] = "r",
	[Enum.KeyCode.C] = "c",
	[Enum.KeyCode.ButtonY] = "c",
	[Enum.KeyCode.S] = "s",
	[Enum.KeyCode.ButtonB] = "s",
	[Enum.KeyCode.Left] = "left",
	[Enum.KeyCode.Right] = "right",
	[Enum.KeyCode.DPadLeft] = "left", -- (the pad's way round the order board and the targets, P14a)
	[Enum.KeyCode.DPadRight] = "right",
	[Enum.KeyCode.ButtonL1] = "prev",
	[Enum.KeyCode.ButtonR1] = "next",
} :: { [Enum.KeyCode]: string }
local QTE_DIR = {
	[Enum.KeyCode.Up] = "U",
	[Enum.KeyCode.W] = "U",
	[Enum.KeyCode.DPadUp] = "U",
	[Enum.KeyCode.Right] = "R",
	[Enum.KeyCode.D] = "R",
	[Enum.KeyCode.DPadRight] = "R",
	[Enum.KeyCode.Down] = "D",
	[Enum.KeyCode.S] = "D",
	[Enum.KeyCode.DPadDown] = "D",
	[Enum.KeyCode.Left] = "L",
	[Enum.KeyCode.A] = "L",
	[Enum.KeyCode.DPadLeft] = "L",
} :: { [Enum.KeyCode]: string }
local BOUND: { Enum.KeyCode } = {}
for code in KEY_ACTION do
	table.insert(BOUND, code)
end
for code in QTE_DIR do
	if not table.find(BOUND, code) then
		table.insert(BOUND, code)
	end
end

export type Play = {
	ask: (run: any, name: (side: string, i: number) -> string) -> any?,
	clear: () -> (),
	start: () -> (),
	stop: () -> (),
	chips: Frame, -- the strip along the foot of the deck that the HUD puts the team's chips in
}

local WheelPlay = {}

local function scaleFor(v: Vector2): number
	return math.min(v.X / 1000, v.Y / (DECK.Y + 340), 1.4) -- (340 of the height stays for the stage)
end
WheelPlay.scale = scaleFor -- the HUD's round line grows with the deck

-- What of the screen the stage may use when the deck is up: x from, x to, y from, y to, as fractions of the view.
function WheelPlay.rect(v: Vector2): { number }
	local bottom = math.max(0.5, 1 - (DECK.Y + MARGIN) * scaleFor(v) / v.Y - 0.02)
	return if Style.compact(v.Y) then { 0.1, 0.9, 0.3, bottom } else { 0.05, 0.95, 0.14, bottom }
end

-- `gui` is the preview's own screen: the deck, the rings over the models and the QTE all go on it.
function WheelPlay.new(gui: ScreenGui): Play
	local pending: thread? = nil
	local nameOf: (side: string, i: number) -> string = function(_, i)
		return tostring(i)
	end
	local function name(side: string, i: number): string
		return nameOf(side, i)
	end
	local running = false
	local active = "" -- "reels" | "plan" | "qte" | ""

	-- (a touch screen's swipe zone, P14d: the whole screen, behind everything, taking the QTE's presses wherever the thumb is;
	-- only while a QTE is up. A button over it, the box itself and the HUD's own buttons take their own touches first)
	local zone = Instance.new("TextButton")
	zone.Name, zone.Size, zone.BackgroundTransparency, zone.Text = "SwipeZone", UDim2.fromScale(1, 1), 1, ""
	zone.AutoButtonColor, zone.ZIndex, zone.Visible, zone.Selectable = false, -5, false, false
	zone.Parent = gui
	local overlay = Instance.new("Frame") -- (the rings over the models: the whole screen, no taps of its own)
	overlay.Name, overlay.Size, overlay.BackgroundTransparency = "Rings", UDim2.fromScale(1, 1), 1
	overlay.Parent = gui
	local deck = Instance.new("Frame")
	deck.Name, deck.Size, deck.BackgroundTransparency = "Deck", UDim2.fromOffset(DECK.X, DECK.Y), 1
	deck.AnchorPoint, deck.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -MARGIN)
	deck.Parent = gui
	local fit = Instance.new("UIScale")
	fit.Parent = deck
	local chips = Instance.new("Frame")
	chips.Name, chips.Position, chips.Size =
		"Chips", UDim2.fromOffset(0, VIEWS_H + 6), UDim2.fromOffset(DECK.X, Kit.CHIP_H)
	chips.BackgroundTransparency = 1
	chips.Parent = deck
	local holder = Instance.new("Frame")
	holder.Name, holder.Size, holder.BackgroundTransparency = "Qte", UDim2.fromOffset(QTE.X, QTE.Y), 1
	holder.AnchorPoint, holder.Position, holder.Visible = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -MARGIN), false
	holder.Parent = gui
	local qteFit = Instance.new("UIScale")
	qteFit.Parent = holder

	local function refit()
		local cam = Workspace.CurrentCamera
		if cam then
			local v = cam.ViewportSize
			fit.Scale = scaleFor(v)
			holder.Position = UDim2.new(0.5, 0, 1, -(MARGIN + CHIPS * fit.Scale)) -- (over the chips, not on them)
			qteFit.Scale = math.min(v.X * 0.9 / QTE.X, v.Y * 0.5 / QTE.Y, 1.3)
		end
	end
	refit()

	-- A reel stop pressed while the answer to the one before is on its way (the other reel, a round trip later): kept, and
	-- given to the next `ask` of the reels, so it is not lost. Any other press made then changes nothing and is dropped.
	local queued: any = nil
	local function submit(input: any)
		local th = pending
		if th then
			pending = nil
			task.spawn(th, input)
		elseif input and input.t == "stop" then
			queued = input
		end
	end

	local reels = WheelReelsView.new(deck, submit, name)
	local plan = WheelPlanView.new(deck, overlay, submit, name)

	-- the QTE
	local host: WheelJudge.Host? = nil
	local qKind = "qte"
	local sent = false
	local presses: WheelQteView.Input = {
		tap = function()
			if host then
				WheelJudge.press(host, "tap")
			end
		end,
		release = function()
			if host then
				WheelJudge.press(host, "release")
			end
		end,
		dir = function(d: string)
			if host then
				WheelJudge.press(host, d)
			end
		end,
	}
	local view = WheelQteView.new(holder, presses)
	WheelQteView.bind(zone, presses)

	local function show(which: string)
		if which ~= "reels" then
			reels.close()
		end
		if which ~= "plan" then
			plan.close()
		end
		if which ~= "qte" then
			view.hide()
			holder.Visible, host = false, nil
		end
		zone.Visible = which == "qte" and Style.touch()
		active = which
	end

	local function onKey(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
		local code = input.KeyCode
		local now = os.clock()
		if active == "qte" then
			local h = host
			if h == nil then
				return Enum.ContextActionResult.Sink
			elseif code == Enum.KeyCode.Space or code == Enum.KeyCode.Return or code == Enum.KeyCode.ButtonA then
				WheelJudge.press(h, if state == Enum.UserInputState.Begin then "tap" else "release")
			elseif state == Enum.UserInputState.Begin and QTE_DIR[code] then
				WheelJudge.press(h, QTE_DIR[code])
			end
		elseif state == Enum.UserInputState.Begin and KEY_ACTION[code] then
			local k = KEY_ACTION[code]
			if active == "reels" then
				reels.key(k, now)
			elseif active == "plan" then
				plan.key(k, now)
			end
		end
		return Enum.ContextActionResult.Sink
	end

	RunService.RenderStepped:Connect(function(dt: number)
		if not running then
			return
		end
		local now = os.clock()
		reels.step(now)
		plan.step(now)
		local h = host
		if h then
			WheelJudge.advance(h, dt)
			view.draw()
			if h.q.done and h.q.doneT > 0.22 and not sent then
				sent = true
				local log = h.log
				show("") -- (the batch the answer brings plays on the bare stage)
				submit({ t = qKind, log = log })
			end
		end
	end)
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
	end

	local function ask(run: any, names: (side: string, i: number) -> string): any?
		if pending then
			submit(nil) -- (a stale wait is ended, not left to hang)
		end
		nameOf = names
		local ph, now = run.phase, os.clock()
		local waiting = queued
		queued = nil
		if ph == "choose" or ph == "spin" or ph == "landed" then
			show("reels")
			reels.open(run, ph, now)
			if waiting and ph == "spin" then -- (the stop is the first's follower: its time kept inside what the rules take now)
				return { t = "stop", at = WheelShow.tapAt(waiting.at, run) }
			end
		elseif ph == "order" then
			show("plan")
			plan.openOrder(run, now)
		elseif ph == "aim" then
			show("plan")
			plan.openAim(run, now)
		elseif ph == "qte" or ph == "parry" then
			show("qte")
			qKind, sent = ph, false
			local spec = run.qte
			local started = WheelQte.start(spec.kind, spec.n, WheelShow.qteSeed(run), spec.wm, spec.sl)
			host = WheelJudge.host(started)
			holder.Visible = true
			view.show(started)
		else
			return nil
		end
		pending = coroutine.running()
		return coroutine.yield()
	end

	return {
		chips = chips,
		ask = ask,
		clear = function()
			show("")
		end,
		start = function()
			refit()
			running, queued = true, nil
			ContextActionService:BindActionAtPriority(
				KEYS,
				onKey,
				false,
				Enum.ContextActionPriority.High.Value + 10,
				unpack(BOUND)
			)
		end,
		stop = function()
			running = false
			ContextActionService:UnbindAction(KEYS)
			submit(nil)
			show("")
		end,
	}
end

return WheelPlay
