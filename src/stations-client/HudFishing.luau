--!strict
-- The Fishing Hole's minigame (decision 0159): cast from the end of the jetty, hook the bite, reel the catch in on the
-- reel bar, see what came up. The server takes the bait and rolls the catch at `fish_cast` and pays it at `fish_land`;
-- this draws and times the rest (the bobber, the line, the bar), display only.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local GuiService = game:GetService("GuiService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishingRules = require(Shared:WaitForChild("FishingRules"))
local Format = require(ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Format"))
local Style = require(script.Parent:WaitForChild("Style"))
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local C = App.C
local Hud = App.Hud
local send = App.send
local root = App.root
local rewardWords = App.rewardWords
local iconsOf = App.iconsOf
local player = Players.LocalPlayer

local BAR = 300 -- the reel bar's height, design units
local RISE, SINK = 2.4, 2.0 -- how hard the zone is pushed up while held, and pulled down when not (bars a second, squared)
local OUT = 14 -- how far beyond the jetty's end the line lands
local GRACE = 0.15 -- a hook this late still counts: the screen showed the bite a frame or two after it came
local SKY = Color3.fromRGB(96, 170, 214)

type Phase = "cast" | "wait" | "bite" | "reel" | "done"
local phase: Phase? = nil
local spot: BasePart? = nil -- the prompt's part at the end of the jetty
local at = 0 -- os.clock when the phase started
local biteIn, tier, power = 0, 1, 100
local reel = FishingRules.reel(100, 1)
local zoneY, zoneV, catchY, catchTo, turnAt, meter = 0, 0, 0.5, 0.5, 0, FishingRules.START
local held = false
local rng = Random.new()
local world: Folder? = nil -- the bobber and the line, on this client only
local bob: BasePart? = nil
local kept: { walk: number, jump: number, height: number }? = nil

-- The panel, right of the middle (at the foot of the left side on a phone) ----------------------------------------------
local panel = Style.panel(root, UDim2.fromOffset(380, 470))
panel.Name, panel.Visible = "Fishing", false
local shrink = Instance.new("UIScale") -- a phone is lower than the panel (QA sweep, HUD-23: its title was off the top)
shrink.Parent = panel
local title = Style.text(panel, "Fishing Hole", 24, C.text, UDim2.new(1, -40, 0, 30))
title.Position = UDim2.fromOffset(20, 14)
local bait = Style.small(panel, "", 15, C.muted, UDim2.new(1, -40, 0, 20))
bait.Position = UDim2.fromOffset(20, 46)
local body = Instance.new("Frame")
body.BackgroundTransparency, body.Size, body.Position = 1, UDim2.new(1, -40, 0, 340), UDim2.fromOffset(20, 74)
body.Parent = panel
local foot = Instance.new("Frame")
foot.BackgroundTransparency, foot.Size, foot.Position = 1, UDim2.new(1, -40, 0, 44), UDim2.new(0, 20, 1, -58)
foot.Parent = panel
local footRow = Instance.new("UIListLayout")
footRow.FillDirection, footRow.Padding = Enum.FillDirection.Horizontal, UDim.new(0, 10)
footRow.HorizontalAlignment = Enum.HorizontalAlignment.Right
footRow.Parent = foot

-- the words in the middle (waiting, the bite, what came up)
local say = Style.text(body, "", 22, C.text, UDim2.new(1, 0, 0, 60))
say.TextXAlignment, say.Position = Enum.TextXAlignment.Center, UDim2.fromOffset(0, 210)
local hint = Style.small(body, "", 15, C.muted, UDim2.new(1, 0, 0, 60))
hint.TextXAlignment, hint.Position = Enum.TextXAlignment.Center, UDim2.fromOffset(0, 270)
-- the bite's "!"
local alarm = Style.frame(body, UDim2.fromOffset(150, 150), C.accent)
alarm.AnchorPoint, alarm.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 30)
Style.round(alarm, 75)
Style.stroke(alarm, C.ink, 4)
local mark = Style.text(alarm, "!", 110, C.ink, UDim2.fromScale(1, 1))
mark.TextXAlignment = Enum.TextXAlignment.Center
-- the catch that came up
local picture = Instance.new("ImageLabel")
picture.BackgroundTransparency, picture.Size = 1, UDim2.fromOffset(150, 150)
picture.AnchorPoint, picture.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 40)
picture.ScaleType = Enum.ScaleType.Fit
picture.Parent = body

-- the reel: the water's bar with the player's zone and the catch in it, and the meter beside it
local bar = Style.frame(body, UDim2.fromOffset(70, BAR), SKY)
bar.Position = UDim2.fromOffset(40, 10)
Style.round(bar, 12)
Style.stroke(bar, C.ink, 3)
local zone = Style.frame(bar, UDim2.fromOffset(62, 60), Color3.fromRGB(170, 236, 150))
zone.AnchorPoint = Vector2.new(0.5, 1)
Style.round(zone, 9)
Style.stroke(zone, C.ink, 3)
local fish = Style.frame(bar, UDim2.fromOffset(40, 28), C.accent)
fish.AnchorPoint, fish.ZIndex = Vector2.new(0.5, 0.5), 3
Style.round(fish, 8)
Style.stroke(fish, C.ink, 2)
local fishMark = Style.text(fish, "?", 18, C.ink, UDim2.fromScale(1, 1))
fishMark.TextXAlignment, fishMark.ZIndex = Enum.TextXAlignment.Center, 4
local gauge = Style.frame(body, UDim2.fromOffset(26, BAR), C.card)
gauge.Position = UDim2.fromOffset(128, 10)
Style.round(gauge, 9)
Style.stroke(gauge, C.ink, 3)
local fill = Style.frame(gauge, UDim2.fromScale(1, 0), C.good)
fill.AnchorPoint, fill.Position = Vector2.new(0, 1), UDim2.fromScale(0, 1)
Style.round(fill, 9)
local how = Style.text(body, "", 17, C.text, UDim2.fromOffset(150, 200))
how.Position = UDim2.fromOffset(172, 14)
local dots = Style.small(body, "", 15, C.muted, UDim2.fromOffset(150, 40))
dots.Position = UDim2.fromOffset(172, 230)
local reelParts = { bar, gauge, how, dots }

local function show(which: { [Instance]: boolean })
	for _, p in { say, hint, alarm, picture, bar, gauge, how, dots } :: { GuiObject } do
		p.Visible = which[p] == true
	end
end

local function baitText()
	if S.profile == nil then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local have, most = FishingRules.bait(S.profile, now), FishingRules.bucket(FishingRules.power(S.profile))
	local next = FishingRules.nextBait(S.profile, now)
	bait.Text = `Bait {have} / {most}` .. if next then `   (one more in {Format.left(next)})` else "   (full)"
end

-- The bobber and the line ------------------------------------------------------------------------------------------
local function hand(): BasePart?
	local character = player.Character
	if character == nil then
		return nil
	end
	return (
		character:FindFirstChild("RightHand")
		or character:FindFirstChild("Right Arm")
		or character:FindFirstChild("HumanoidRootPart")
	) :: BasePart?
end

local function dropLine()
	if world then
		world:Destroy()
	end
	world, bob = nil, nil
end

local function throwLine()
	dropLine()
	local s, from = spot, hand()
	if s == nil or from == nil then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "FishingLine"
	local water = s:GetAttribute("Water")
	local land = (s.CFrame * CFrame.new(0, 0, -OUT)).Position
	local ball = Instance.new("Part")
	ball.Shape, ball.Size, ball.Color = Enum.PartType.Ball, Vector3.new(0.9, 0.9, 0.9), Color3.fromRGB(226, 80, 80)
	ball.Anchored, ball.CanCollide, ball.CanQuery, ball.CastShadow = true, false, false, false
	ball.Position = Vector3.new(land.X, (if typeof(water) == "number" then water else land.Y - 4) + 0.15, land.Z)
	ball.Parent = folder
	local top = ball:Clone()
	top.Size, top.Color, top.Material = Vector3.new(0.6, 0.6, 0.6), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic
	top.Position = ball.Position + Vector3.new(0, 0.35, 0)
	top.Name = "Top"
	top.Parent = ball
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = from, ball
	a1.Position = Vector3.new(0, 0.5, 0)
	local line = Instance.new("Beam")
	line.Attachment0, line.Attachment1 = a0, a1
	line.Width0, line.Width1, line.FaceCamera = 0.06, 0.06, true
	line.Color, line.Transparency = ColorSequence.new(Color3.new(1, 1, 1)), NumberSequence.new(0.1)
	line.CurveSize0, line.Segments = -2, 12
	line.Parent = ball
	folder.Parent = Workspace
	-- the hand's attachment is not in the folder: take it away with it
	folder.Destroying:Connect(function()
		a0:Destroy()
	end)
	world, bob = folder, ball
end

-- Holding the player still while they fish, and giving it back ----------------------------------------------------------
local function humanoid(): Humanoid?
	local character = player.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

local function hold(still: boolean)
	local h = humanoid()
	if h == nil then
		return
	end
	if still and kept == nil then
		kept = { walk = h.WalkSpeed, jump = h.JumpPower, height = h.JumpHeight }
		h.WalkSpeed, h.JumpPower, h.JumpHeight = 0, 0, 0
	elseif not still and kept then
		h.WalkSpeed, h.JumpPower, h.JumpHeight = kept.walk, kept.jump, kept.height
		kept = nil
	end
end

-- The phases -----------------------------------------------------------------------------------------------------------
local function buttons(list: { { string } })
	for _, child in foot:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for _, b in list do
		local kind, label = b[1], b[2]
		Style.button(foot, label, function()
			if label == "Cast again" then
				Hud.fish(spot)
			else
				Hud.stopFishing()
			end
		end, kind, UDim2.new(0, if #list == 1 then 140 else 150, 1, 0))
	end
end

local function done(text: string, sub: string, image: string?)
	phase, at, held = "done", os.clock(), false
	dropLine()
	hold(false)
	say.Text, hint.Text = text, sub
	picture.Image = image or ""
	show({ [say] = true, [hint] = true, [picture] = image ~= nil })
	local can = S.profile ~= nil and FishingRules.bait(S.profile, Workspace:GetServerTimeNow()) > 0
	buttons(if can then { { "ghost", "Done" }, { "primary", "Cast again" } } else { { "primary", "Done" } })
end

local function lost(why: string)
	Style.sound("denied")
	done("It got away!", why, nil)
end

-- Stop fishing: the panel goes, the line comes in and the player can walk again.
function Hud.stopFishing()
	phase, held = nil, false
	panel.Visible = false
	GuiService.TouchControlsEnabled = S.openName == nil and not S.fighting
	dropLine()
	hold(false)
end

-- Cast from the jetty's end `at` (the prompt's part); the answer, a `fish` message, starts the wait.
function Hud.fish(from: BasePart?)
	if from == nil or (phase ~= nil and phase ~= "done") then
		return
	end
	spot, phase, at = from, "cast", os.clock()
	local small = Style.compact(root.Size.Y.Offset)
	panel.AnchorPoint = if small then Vector2.new(0, 1) else Vector2.new(1, 0.5)
	panel.Position = if small then UDim2.new(0, 12, 1, -8) else UDim2.new(1, -24, 0.5, 0) -- (the bobber in sight)
	shrink.Scale = math.min(1, (root.Size.Y.Offset - 16) / 470)
	foot.Size = UDim2.new(1, -40, 0, if small then 56 else 44) -- (the buttons stay a thumb high, shrunk as they are)
	foot.Position = UDim2.new(0, 20, 1, if small then -64 else -58)
	panel.Visible = true
	GuiService.TouchControlsEnabled = false -- (nobody walks while fishing, and the stick lay on the panel)
	baitText()
	say.Text, hint.Text = "Casting...", ""
	show({ [say] = true })
	buttons({ { "ghost", "Stop" } })
	if not send("fish_cast") then
		Hud.stopFishing()
	end
end

-- The server's `fish` message: a cast's bite time and how hard it fights, or what was landed.
function Hud.fishFx(payload: any)
	if payload.caught then
		local k = payload.caught :: number
		local catch = FishingRules.CATCHES[k]
		Style.sound("claim")
		local image = iconsOf(payload.items)
		done(if catch then catch.name else "A catch!", `You got: {rewardWords(payload.items)}`, image)
		return
	end
	if phase ~= "cast" then
		return
	end
	biteIn, tier, power = payload.bite or 3, payload.tier or 1, payload.power or 100
	reel = FishingRules.reel(power, tier)
	phase, at = "wait", os.clock()
	hold(true)
	throwLine()
	say.Text, hint.Text = "Waiting for a bite...", "Watch the bobber"
	show({ [say] = true, [hint] = true })
	baitText()
end

local function hook()
	phase, at = "reel", os.clock()
	zoneY, zoneV, meter = 0.5 - reel.zone / 2, 0, FishingRules.START -- the zone starts round the catch
	catchY, catchTo, turnAt = 0.5, rng:NextNumber(0.1, 0.9), 0
	zone.Size = UDim2.fromOffset(62, math.floor(reel.zone * BAR))
	fishMark.Text = "?"
	how.Text = if Style.touch()
		then "Hold the screen: the green zone rises. Let go: it sinks.\n\nKeep it on the catch."
		else "Hold the mouse or Space: the green zone rises. Let go: it sinks.\n\nKeep it on the catch."
	dots.Text = `Fights: {string.rep("●", tier)}{string.rep("○", 5 - tier)}`
	local which: { [Instance]: boolean } = {}
	for _, p in reelParts do
		which[p] = true
	end
	show(which)
	Style.sound("press")
end

-- Input: a press hooks the bite, holding reels -----------------------------------------------------------------------------
local function press(down: boolean)
	held = down
	if down and phase == "bite" then
		hook()
	end
end

-- a click or a touch anywhere, even on the panel
local function pointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end
UserInputService.InputBegan:Connect(function(input)
	if phase ~= nil and pointer(input) then
		press(true)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if pointer(input) then
		press(false)
	end
end)
-- Space (or a pad's A or right trigger) while the line is out: taken here, so it never jumps
ContextActionService:BindActionAtPriority(
	"FishingHold",
	function(_, state: Enum.UserInputState): Enum.ContextActionResult
		if phase ~= "wait" and phase ~= "bite" and phase ~= "reel" then
			return Enum.ContextActionResult.Pass
		end
		press(state == Enum.UserInputState.Begin)
		return Enum.ContextActionResult.Sink
	end,
	false,
	3000,
	Enum.KeyCode.Space,
	Enum.KeyCode.ButtonA,
	Enum.KeyCode.ButtonR2
)

-- Every frame: the bobber, the bite's window, the reel -------------------------------------------------------------------
RunService.RenderStepped:Connect(function(dt: number)
	if phase == nil then
		return
	end
	local now = os.clock()
	local s = spot
	local character = player.Character
	local me = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if s == nil or s.Parent == nil or me == nil or (me.Position - s.Position).Magnitude > 30 then
		Hud.stopFishing() -- the ranch was rebuilt, the player died or was moved away
		return
	end
	local b = bob
	if b then
		local base = b:GetAttribute("Rest") :: number? or b.Position.Y
		b:SetAttribute("Rest", base)
		local dip = if phase == "bite" then -0.55 + 0.15 * math.sin(now * 30) else 0.1 * math.sin(now * 2.6)
		b.Position = Vector3.new(b.Position.X, base + dip, b.Position.Z);
		(b:FindFirstChild("Top") :: BasePart).Position = b.Position + Vector3.new(0, 0.35, 0)
	end
	if phase == "wait" and now - at >= biteIn then
		phase, at = "bite", now
		say.Text, hint.Text = "", if Style.touch() then "Tap to hook it!" else "Click or press Space to hook it!"
		show({ [alarm] = true, [hint] = true })
		Style.sound("hatch_land")
	elseif phase == "bite" and now - at > FishingRules.HOOK + GRACE then
		lost("Too slow: hook it the moment the bobber dips.")
	elseif phase == "reel" then
		zoneV = math.clamp(zoneV + (if held then RISE else -SINK) * dt, -1.6, 1.6)
		zoneY += zoneV * dt
		if zoneY <= 0 or zoneY >= 1 - reel.zone then
			zoneY, zoneV = math.clamp(zoneY, 0, 1 - reel.zone), -zoneV * 0.3
		end
		if now >= turnAt then -- the catch darts to a new depth now and then
			catchTo = math.clamp(catchY + rng:NextNumber(-0.6, 0.6), 0.05, 0.95)
			turnAt = now + rng:NextNumber(reel.turn * 0.4, reel.turn)
		end
		local step = reel.speed * dt
		catchY += math.clamp(catchTo - catchY, -step, step)
		local on = catchY >= zoneY and catchY <= zoneY + reel.zone
		meter = math.clamp(meter + (if on then dt / reel.fill else -dt / reel.lose), 0, 1)
		zone.Position = UDim2.new(0.5, 0, 1, -math.floor(zoneY * BAR))
		fish.Position = UDim2.new(0.5, 0, 1, -math.floor(catchY * BAR))
		fill.Size = UDim2.fromScale(1, meter)
		Style.paint(fill, if on then C.good else C.bad)
		if meter >= 1 then
			phase = "cast" -- (waiting for the server's answer)
			say.Text, hint.Text = "Landing it...", ""
			show({ [say] = true })
			task.spawn(function()
				if not send("fish_land") then
					lost("It slipped the hook.")
				end
			end)
		elseif meter <= 0 then
			lost("Keep the green zone on the catch to fill the bar.")
		end
	end
end)

-- the bait count ticks while the panel is open
task.spawn(function()
	while true do
		task.wait(1)
		if panel.Visible then
			baitText()
		end
	end
end)

return nil
