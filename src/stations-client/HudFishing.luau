--!strict
-- The Fishing Hole's minigame, played out on the pond (decisions 0159 and 0189): throw from the end of the jetty, wait
-- for something to come to the float, strike, fight it with the rod, and open what jumps out onto the planks. The
-- server takes the bait and rolls the catch at `fish_cast` and pays it at `fish_land`; this times the rest and draws it
-- through FishingScene. The fight's rules are `FishingRules.hook` and `fight`.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishingRules = require(Shared:WaitForChild("FishingRules"))
local Format = require(ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Format"))
local Style = require(script.Parent:WaitForChild("Style"))
local Scene = require(script.Parent:WaitForChild("FishingScene"))
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local C = App.C
local Hud = App.Hud
local send = App.send
local root = App.root
local rewardWords = App.rewardWords
local iconsOf = App.iconsOf
local player = Players.LocalPlayer

local V = Vector3.new
local UP = Vector3.yAxis
local NEAR = 6 -- studs from the jetty's end at which a fought catch comes up
local GRACE = 0.15 -- a strike this late still counts: the screen showed the bite a frame or two after it came
local FLIGHT, LEAP = 0.75, 0.75 -- seconds the float flies, and the catch jumps
local rng = Random.new()

local function roll(): number
	return rng:NextNumber()
end

type Phase =
	"aim"
	| "draw"
	| "fly"
	| "wait"
	| "bite"
	| "fight"
	| "lost"
	| "surface"
	| "leap"
	| "landed"
	| "opening"
	| "card"
local phase: Phase? = nil
local at = 0 -- os.clock when the phase started
local spot: BasePart? = nil -- the prompt's part at the end of the jetty
local out, side = 18, 0 -- where the throw goes: studs beyond the jetty's end, and to the right
local castFrom, floatAt = V(0, 0, 0), V(0, 0, 0)
local biteAt: number? = nil -- os.clock of the bite; nil until the server has answered the cast
local nibbles: { number } = {}
local tier, power = 1, 100
local reel = FishingRules.reel(100, 1)
local fight: FishingRules.Fight? = nil
local far, angle = 18, 0 -- where the fought catch is, from the jetty's end
local lean, pointerHeld, reelKey, keyLean, stickLean, downX, pointerX = 0, false, false, 0, 0, 0, 0
local ticked = 0
local prize: Scene.Catch? = nil
local prizeFrom, landAt = V(0, 0, 0), CFrame.identity
local caught: { k: number, items: any }? = nil
local camAt = CFrame.identity
local kept: { walk: number, jump: number, height: number }? = nil

-- The words -------------------------------------------------------------------------------------------------------------
local banner = Style.panel(root, UDim2.fromOffset(460, 104))
banner.Name, banner.Visible = "Fishing", false
banner.AnchorPoint, banner.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 10)
local function line(parent: Instance, y: number, size: number, colour: Color3, tall: number): TextLabel
	local l = Style.text(parent, "", size, colour, UDim2.new(1, -24, 0, tall))
	l.Position, l.TextXAlignment = UDim2.fromOffset(12, y), Enum.TextXAlignment.Center
	return l
end
local title = line(banner, 8, 26, C.text, 32)
local hint = line(banner, 42, 16, C.text, 36)
local bait = line(banner, 80, 13, C.muted, 18)

local stop = Style.button(root, "Stop fishing", function()
	Hud.stopFishing()
end, "ghost", UDim2.fromOffset(170, 52))
stop.AnchorPoint, stop.Position, stop.Visible = Vector2.new(1, 1), UDim2.new(1, -16, 1, -16), false

local card = Style.panel(root, UDim2.fromOffset(360, 270))
card.Name, card.Visible = "Catch", false
card.AnchorPoint, card.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -14)
local picture = Instance.new("ImageLabel")
picture.BackgroundTransparency, picture.Size, picture.ScaleType = 1, UDim2.fromOffset(96, 96), Enum.ScaleType.Fit
picture.AnchorPoint, picture.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 10)
picture.Parent = card
local name = line(card, 110, 26, C.text, 32)
local got = line(card, 144, 16, C.muted, 44)
local row = Instance.new("Frame")
row.BackgroundTransparency, row.Size, row.Position = 1, UDim2.new(1, -24, 0, 56), UDim2.new(0, 12, 1, -68)
row.Parent = card
local rowList = Instance.new("UIListLayout")
rowList.FillDirection, rowList.Padding = Enum.FillDirection.Horizontal, UDim.new(0, 10)
rowList.HorizontalAlignment = Enum.HorizontalAlignment.Center
rowList.Parent = row

local function say(head: string, sub: string, hot: Color3?)
	title.Text, hint.Text = head, sub
	Style.paint(banner, hot or C.panel)
end

local function baitLeft(): number
	return if S.profile then FishingRules.bait(S.profile, Workspace:GetServerTimeNow()) else 0
end

local function baitText()
	if S.profile == nil then
		return
	end
	local most = FishingRules.bucket(FishingRules.power(S.profile))
	local next = FishingRules.nextBait(S.profile, Workspace:GetServerTimeNow())
	bait.Text = `Bait {baitLeft()} / {most}` .. if next then `   (one more in {Format.left(next)})` else "   (full)"
end

local splashSound = Instance.new("Sound")
splashSound.Name, splashSound.SoundId, splashSound.Volume = "FishingSplash", "rbxasset://sounds/impact_water.mp3", 0.6
splashSound.SoundGroup = Style.group("Effects")
splashSound.Parent = SoundService

local function splash(speed: number)
	splashSound.PlaybackSpeed = speed
	SoundService:PlayLocalSound(splashSound)
end

-- The player ------------------------------------------------------------------------------------------------------------
local function humanoid(): Humanoid?
	local character = player.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

local function body(): BasePart?
	local character = player.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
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

local function hand(): Vector3?
	local character = player.Character
	if character == nil then
		return nil
	end
	local part = character:FindFirstChild("RightHand") :: BasePart?
	if part then
		return part.Position
	end
	local arm = character:FindFirstChild("Right Arm") :: BasePart?
	return if arm then (arm.CFrame * CFrame.new(0, -0.9, 0)).Position else nil
end

local function hideBody(hidden: boolean)
	local character = player.Character
	if character then
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				(d :: any).LocalTransparencyModifier = if hidden then 1 else 0
			end
		end
	end
end

-- the rod arm, raised while they fish
RunService.PreSimulation:Connect(function()
	local character = player.Character
	if phase == nil or character == nil then
		return
	end
	local joint = character:FindFirstChild("RightShoulder", true)
	if joint then
		(joint :: any).Transform = CFrame.Angles(math.rad(75), 0, 0)
		return
	end
	local old = character:FindFirstChild("Right Shoulder", true)
	if old then
		(old :: any).Transform = CFrame.Angles(0, 0, math.rad(75))
	end
end)

-- Starting and stopping ---------------------------------------------------------------------------------------------------
local context = Instance.new("InputContext")
context.Name, context.Priority, context.Sink, context.Enabled = "Fishing", 3000, true, false

local function setPhase(next: Phase)
	phase, at = next, os.clock()
	card.Visible = next == "card"
	stop.Visible = next ~= "card"
end

local function aimAgain()
	if prize then
		prize = nil
		local s = spot
		if s then -- a fresh scene takes the last catch away with it
			Scene.start(s, s:GetAttribute("Water") :: number)
		end
	end
	fight, caught, biteAt, lean = nil, nil, nil, 0
	hideBody(false)
	Scene.biter(nil, nil, 0)
	setPhase("aim")
	baitText()
	if baitLeft() <= 0 then
		say("Out of bait", "One comes back every 10 minutes.")
	elseif Style.touch() then
		say("Throw your line", "Touch the water, hold, then let go.")
	else
		say("Throw your line", "Point at the water, hold, then let go. (Or A / D and Space.)")
	end
end

-- Stop fishing: everything of it goes, and the player and the camera are given back.
function Hud.stopFishing()
	if phase == nil then
		return
	end
	phase = nil
	RunService:UnbindFromRenderStep("Fishing")
	context.Enabled = false
	banner.Visible, card.Visible, stop.Visible = false, false, false
	Scene.stop()
	prize, fight, caught = nil, nil, nil
	hideBody(false)
	hold(false)
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
	ProximityPromptService.Enabled = true
	GuiService.TouchControlsEnabled = S.openName == nil and not S.fighting
	S.fishing = false
	Hud.navShown()
end

local function lost(why: string)
	Style.sound("denied")
	Scene.splash(floatAt, 26, 14)
	Scene.biter(nil, nil, 0)
	fight = nil
	setPhase("lost")
	say("It got away", why, C.bad)
	baitText()
end

-- Input -------------------------------------------------------------------------------------------------------------------
local function strike()
	local p = phase
	if p == "aim" then
		if baitLeft() > 0 then
			setPhase("draw")
			say("Let go to throw", "")
		end
	elseif p == "wait" then
		local now = os.clock()
		for _, t in nibbles do
			if math.abs(now - t) < 0.45 then
				lost("Too soon: you scared it off.")
				return
			end
		end
	elseif p == "bite" then
		fight = FishingRules.hook(reel, roll)
		far, angle = math.sqrt(out * out + side * side), math.atan2(side, out)
		setPhase("fight")
		Style.sound("press")
	elseif p == "landed" then
		setPhase("opening")
		say("", "")
		Style.sound("hatch_egg")
	end
end

local function release()
	if phase == "draw" then
		local s = spot
		if s == nil then
			return
		end
		floatAt = Scene.spot(out, side) + V(0, 0.2, 0)
		setPhase("fly")
		say("...", "")
		Style.sound("press", 1.3)
		biteAt, nibbles = nil, {}
		task.spawn(function()
			if not send("fish_cast") and (phase == "fly" or phase == "wait") then
				aimAgain()
			end
		end)
	end
end

local function down(x: number)
	pointerHeld, downX, pointerX = true, x, x
	strike()
end

local function action(actionName: string, keys: { Enum.KeyCode }, pressed: () -> (), released: (() -> ())?): InputAction
	local a = Instance.new("InputAction")
	a.Name = actionName
	for _, key in keys do
		local b = Instance.new("InputBinding")
		b.KeyCode = key
		b.Parent = a
	end
	a.Pressed:Connect(pressed)
	if released then
		a.Released:Connect(released)
	end
	a.Parent = context
	return a
end
local K = Enum.KeyCode
action("Reel", { K.Space, K.ButtonA, K.ButtonR2 }, function()
	reelKey = true
	strike()
end, function()
	reelKey = false
	release()
end)
action("Left", { K.A, K.DPadLeft }, function()
	keyLean = -1
end, function()
	keyLean = if keyLean == -1 then 0 else keyLean
end)
action("Right", { K.D, K.DPadRight }, function()
	keyLean = 1
end, function()
	keyLean = if keyLean == 1 then 0 else keyLean
end)
action("Leave", { K.ButtonB }, function()
	Hud.stopFishing()
end)
local steer = Instance.new("InputAction")
steer.Name, steer.Type = "Steer", Enum.InputActionType.Direction2D
local thumb = Instance.new("InputBinding")
thumb.KeyCode, thumb.Parent = K.Thumbstick1, steer
steer.StateChanged:Connect(function(value: Vector2)
	stickLean = if math.abs(value.X) > 0.2 then value.X else 0
end)
steer.Parent = context
context.Parent = ReplicatedStorage

local function aimAt(position: Vector3)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local ray = camera:ScreenPointToRay(position.X, position.Y)
	local drop = Scene.water() - ray.Origin.Y
	if ray.Direction.Y >= -0.02 then
		return
	end
	local o, s = Scene.toSpot(ray.Origin + ray.Direction * (drop / ray.Direction.Y))
	out, side = math.clamp(o, 9, 30), math.clamp(s, -13, 13)
end

local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

UserInputService.InputBegan:Connect(function(input, processed)
	if phase ~= nil and not processed and isPointer(input) then
		if phase == "aim" then
			aimAt(input.Position)
		end
		down(input.Position.X)
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if
		phase ~= nil
		and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch)
	then
		pointerX = input.Position.X
		if phase == "aim" or phase == "draw" then
			aimAt(input.Position)
		end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if isPointer(input) and pointerHeld then
		pointerHeld = false
		release()
	end
end)

-- The catch's card --------------------------------------------------------------------------------------------------------
local function showCard()
	local c = caught
	if c == nil then
		return
	end
	local entry = FishingRules.CATCHES[c.k]
	name.Text = if entry then entry.name else "A catch!"
	got.Text = `You got: {rewardWords(c.items)}`
	picture.Image = iconsOf(c.items) or ""
	for _, child in row:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local done = Style.button(row, "Done", function()
		Hud.stopFishing()
	end, "ghost", UDim2.fromOffset(150, 52))
	local more: TextButton? = nil
	if baitLeft() > 0 then
		more = Style.button(row, "Cast again", aimAgain, "primary", UDim2.fromOffset(170, 52))
	end
	setPhase("card")
	say("Nice catch", "")
	Style.sound("claim")
	baitText()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = more or done
	end
end

-- Every frame -----------------------------------------------------------------------------------------------------------
local function fightStep(dt: number, now: number): (boolean, number)
	local f = fight :: FishingRules.Fight
	local drag = if pointerHeld
		then math.clamp((pointerX - downX) / math.min(180, root.Size.X.Offset * 0.18), -1, 1)
		else 0
	local want = if keyLean ~= 0 then keyLean elseif stickLean ~= 0 then stickLean else drag
	lean += (want - lean) * math.min(1, dt * 9)
	local reeling = pointerHeld or reelKey
	local how = FishingRules.fight(f, reel, dt, reeling, lean, roll)
	local against = math.max(0, -lean * f.dir)
	angle = math.clamp(angle + f.dir * dt * (if f.run then 0.25 else 0.08) * (1 - 0.6 * against), -0.65, 0.65)
	far = math.clamp(
		NEAR + (math.sqrt(out * out + side * side) - NEAR) * (1 - f.progress) / (1 - FishingRules.START),
		NEAR,
		34
	)
	local where = Scene.spot(far * math.cos(angle), far * math.sin(angle))
	floatAt = where - V(0, if f.run then 0.7 else 0.3, 0)
	Scene.biter(tier, where, 1, Scene.spot(1, f.dir * 1.5) - Scene.spot(0, 0))
	if rng:NextNumber() < dt * (if f.run then 14 else 3) then
		Scene.splash(where, if f.run then 4 else 2, if f.run then 12 else 7)
	end
	if rng:NextNumber() < dt * (if f.run then 4 else 1.2) then
		Scene.ripple(where, if f.run then 1.8 else 1)
	end
	if reeling and not f.run and now - ticked > 0.22 then
		ticked = now
		Style.sound("hatch_tick", 1.3)
	end
	if how == "landed" then
		prizeFrom = where
		Scene.splash(where, 70, 24)
		Scene.ripple(where, 5)
		splash(0.8)
		fight = nil
		setPhase("surface")
		say("Here it comes!", "")
		task.spawn(function()
			if not send("fish_land") and phase == "surface" then
				lost("It slipped the hook.")
			end
		end)
	elseif how == "snapped" then
		lost("The line snapped. Let go when it runs.")
	elseif how == "away" then
		lost("It took your line. Reel while it rests.")
	elseif biteAt and now - biteAt > FishingRules.MAX_REEL - 3 then
		lost("It tired you out.")
	elseif f.tension > 0.72 then
		say("LET GO!", "The line is about to snap.", C.bad)
	elseif f.run then
		say("It's running", "Let go and let it take line.", C.bad)
	else
		local way = if f.dir > 0 then "◀ left" else "right ▶"
		local keys = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		say("REEL!", if keys then `Hold, and drag {way} against it.` else `Hold, and pull {way} against it.`, C.accent)
	end
	return f.run, f.tension
end

local function step(dt: number)
	local s, me, camera, h = spot, body(), Workspace.CurrentCamera, humanoid()
	if
		phase == nil
		or s == nil
		or s.Parent == nil
		or me == nil
		or camera == nil
		or h == nil
		or h.Health <= 0
		or (me.Position - s.Position).Magnitude > 30
		or S.fighting
		or S.openName ~= nil
	then
		Hud.stopFishing() -- the ranch was rebuilt, the player died or was moved away, or a menu opened
		return
	end
	local now = os.clock()
	local since = now - at
	Scene.update(dt)
	local look = s.CFrame.LookVector
	local right = s.CFrame.RightVector
	local rodBend, sag, strain, drawn, running = 0.06, 0, 0, 0, false

	if phase == "aim" or phase == "draw" then
		if keyLean ~= 0 or stickLean ~= 0 then
			side = math.clamp(side + (if keyLean ~= 0 then keyLean else stickLean) * dt * 10, -13, 13)
		end
		if phase == "draw" then
			drawn = math.min(1, since / 0.35)
		end
	elseif phase == "fly" then
		drawn = -math.sin(math.min(1, since / 0.3) * math.pi) * 0.6
		sag = -1.5
		if since >= FLIGHT then
			Scene.splash(floatAt, 16, 9)
			Scene.ripple(floatAt, 1.6)
			splash(1.4)
			setPhase("wait")
			say("Something is coming to look", "Strike only when the float goes right under.")
		end
	elseif phase == "wait" then
		sag = 2.2
		local bite = biteAt
		if bite then
			for _, t in nibbles do
				if now >= t and now - dt < t then
					Scene.ripple(floatAt, 1.1)
					say("A nibble...", "Not yet.")
				end
			end
			Scene.biter(tier, floatAt, math.clamp(1 - (bite - now) / 3, 0, 1))
			if now >= bite then
				setPhase("bite")
				Scene.splash(floatAt, 34, 16)
				Scene.ripple(floatAt, 3)
				splash(1)
				say("STRIKE!", if Style.touch() then "Tap now!" else "Click or press Space now!", C.accent)
			end
		end
	elseif phase == "bite" then
		rodBend, sag = 0.55, 0.3
		Scene.biter(tier, floatAt, 1)
		if since > FishingRules.HOOK + GRACE then
			lost("Too slow: strike as the float goes under.")
		end
	elseif phase == "fight" then
		local tension
		running, tension = fightStep(dt, now)
		strain = math.clamp((tension - 0.35) / 0.5, 0, 1)
		rodBend = 0.3 + 0.75 * tension + (if running then 0.1 * math.sin(now * 28) else 0)
		sag = 2 * (1 - tension) * (if pointerHeld or reelKey then 0.3 else 1)
	elseif phase == "lost" then
		if since > 1.8 then
			aimAgain()
		end
	elseif phase == "surface" then
		Scene.biter(tier, prizeFrom, 1)
		local c = caught
		if c and since >= 0.15 then
			local entry = FishingRules.CATCHES[c.k]
			local made = Scene.catch(if entry then entry.id else "", c.items.eggs and c.items.eggs[1])
			prize = made
			landAt = CFrame.lookAt(
				V(s.Position.X, s.Position.Y - 2.5 + made.height / 2, s.Position.Z) - look * 4,
				V(s.Position.X, s.Position.Y - 2.5 + made.height / 2, s.Position.Z) - look * 8 -- its back to the water: +Z, its front, faces the camera
			)
			Scene.biter(nil, nil, 0)
			setPhase("leap")
		elseif since > 6 then
			lost("It slipped the hook.")
		end
	elseif phase == "leap" then
		local made = prize :: Scene.Catch
		local t = math.min(1, since / LEAP)
		local where = prizeFrom:Lerp(landAt.Position, t) + UP * math.sin(t * math.pi) * 14
		made.draw(CFrame.new(where) * landAt.Rotation * CFrame.Angles(t * math.pi * 2, t * math.pi * 2, 0))
		if rng:NextNumber() < dt * 45 then
			Scene.splash(where, 2, 4)
		end
		if t >= 1 then
			made.draw(landAt)
			setPhase("landed")
			Scene.splash(landAt.Position, 30, 10, Color3.fromRGB(255, 243, 176))
			splash(1.6)
			Style.sound("hatch_land")
			say("It's on the jetty", if Style.touch() then "Tap to open it." else "Click to open it.", C.accent)
		end
	elseif phase == "landed" then
		if since > 4 then
			strike()
		end
	elseif phase == "opening" then
		local made = prize :: Scene.Catch
		made.open(math.clamp((since - 0.45) / 0.55, 0, 1))
		if since >= 0.45 and since - dt < 0.45 then
			Scene.splash(landAt.Position + V(0, 0.8, 0), 60, 17, Color3.fromRGB(255, 226, 122))
			Style.sound(if tier >= 4 then "hatch_epic" else "train_done")
		end
		if since > 1.5 then
			showCard()
		end
	end

	-- the rod, the float and the line
	local landed = phase == "leap" or phase == "landed" or phase == "opening" or phase == "card"
	hideBody(phase == "landed" or phase == "opening" or phase == "card")
	local from = hand() or me.Position
	local dir = (
		right * (0.12 + (if phase == "fight" then lean * 0.75 else 0))
		+ UP * (0.62 + drawn * 0.25)
		+ look * (0.75 - drawn * 1.45)
	).Unit
	local pull = if phase == "aim" or phase == "draw" then from + look * 4 else floatAt
	local tip = Scene.rod(from, dir, rodBend, pull, not landed)
	local shown = floatAt
	if phase == "aim" or phase == "draw" then
		shown = tip - UP * 2 + right * math.sin(now * 2) * 0.15
		castFrom = tip
	elseif phase == "fly" then
		local t = math.min(1, since / FLIGHT)
		shown = castFrom:Lerp(floatAt, t) + UP * math.sin(t * math.pi) * 8
	elseif phase == "wait" then
		local dip = 0
		for _, t in nibbles do
			if now >= t and now < t + 0.35 then
				dip = 0.4
			end
		end
		shown = floatAt + UP * (0.08 * math.sin(now * 3) - dip)
	elseif phase == "bite" then
		shown = floatAt - UP * 0.9
	end
	Scene.float(shown, sag, strain, phase ~= "surface" and phase ~= "lost" and not landed)
	Scene.aim(
		if phase == "aim" or phase == "draw" then Scene.spot(out, side) else nil,
		if phase == "draw" then 1 + 0.2 * math.sin(now * 12) else 1
	)

	-- the camera: behind their shoulder, turning with the fight, then in close on what came up
	local view = camera.ViewportSize
	local back = if view.X < view.Y then 1.5 else 1
	local eye = me.Position - look * 11 * back + right * 5 + UP * 4.5
	local target = me.Position + look * 13 - UP * 1.6 -- (the rod's tip stays under the banner)
	if phase == "fight" or phase == "surface" then
		local turn = CFrame.Angles(0, -angle * 0.85, 0)
		local ahead, beside = turn:VectorToWorldSpace(look), turn:VectorToWorldSpace(right)
		eye = me.Position - ahead * 11 * back + beside * 5 + UP * 4.5
		local point = if phase == "surface" then prizeFrom else floatAt
		target = me.Position:Lerp(point, 0.65) - UP * 1
		if running then
			eye += V(rng:NextNumber(-0.08, 0.08), rng:NextNumber(-0.08, 0.08), 0)
		end
	elseif phase == "leap" then
		eye = me.Position - look * 8 * back + right * 7 + UP * 4
		local t = math.min(1, since / LEAP)
		target = prizeFrom:Lerp(landAt.Position, t) + UP * math.sin(t * math.pi) * 14
	elseif landed then
		eye = landAt.Position + right * 4.5 * back + UP * 2.6 + look * 6.5 * back
		target = landAt.Position + UP * (if phase == "card" then -1.1 else 0.3)
	end
	camAt = camAt:Lerp(CFrame.lookAt(eye, target), 1 - math.exp(-dt * (if phase == "leap" then 9 else 4.5)))
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = camAt
end

-- Fish from the jetty's end `from` (the prompt's part): the rod comes out and the camera swings behind.
function Hud.fish(from: BasePart?)
	local me, camera = body(), Workspace.CurrentCamera
	if from == nil or phase ~= nil or me == nil or camera == nil or typeof(from:GetAttribute("Water")) ~= "number" then
		return
	end
	spot = from
	S.fishing = true
	App.show(nil)
	Hud.navShown()
	GuiService.TouchControlsEnabled = false -- (nobody walks while fishing)
	ProximityPromptService.Enabled = false
	hold(true)
	local look = from.CFrame.LookVector * V(1, 0, 1)
	me.CFrame = CFrame.lookAlong(V(from.Position.X, me.Position.Y, from.Position.Z), look)
	Scene.start(from, from:GetAttribute("Water") :: number)
	out, side, angle = 18, 0, 0
	pointerHeld, reelKey, keyLean, stickLean = false, false, 0, 0
	camAt = camera.CFrame
	context.Enabled = true
	banner.Visible = true
	banner.Size = UDim2.fromOffset(math.min(460, root.Size.X.Offset - 40), 104)
	aimAgain()
	RunService:BindToRenderStep("Fishing", Enum.RenderPriority.Camera.Value + 1, step)
end

-- The server's `fish` message: a cast's bite time and how hard it fights, or what was landed.
function Hud.fishFx(payload: any)
	if payload.caught then
		if phase == "surface" then
			caught = { k = payload.caught, items = payload.items }
		else -- (they stopped as it was landing: it is theirs all the same)
			Style.toast(App.screen, `You got: {rewardWords(payload.items)}`, nil, "good")
		end
		return
	end
	if phase ~= "fly" and phase ~= "wait" then
		return
	end
	tier, power = payload.tier or 1, payload.power or 100
	reel = FishingRules.reel(power, tier)
	local now = os.clock()
	local bite = math.max(now + (payload.bite or 3), now + FLIGHT + 1)
	biteAt = bite
	nibbles = if bite - now > 3.4 then { bite - 2.4, bite - 1.3 } else { bite - 1.3 }
	baitText()
end

-- the bait count ticks while they fish
task.spawn(function()
	while true do
		task.wait(1)
		if phase ~= nil then
			baitText()
		end
	end
end)

return nil
