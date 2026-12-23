--!strict
-- The Wheel Duel stage (decision 0199, P4): the camera, the glow and the name pills over the 3D arena, copied and
-- trimmed from HudRumble's, with none of the card combat's state behind it. `enter` takes the arena the server stood
-- (`Rumble.wheel`'s message: its folder, its centre and how many animals and foes stand there), waits for the models
-- to stream, and takes the home shot; `leave` gives the camera, the character and the touch controls back. P5 puts
-- the reels on top and `focus`es the acting animal; nothing here draws a button.
-- It reads the models by their attributes, as HudRumble does: `Side` (1 the team, 2 the Legion), `RumbleSlot`, a `Hit`
-- part to aim at, and `StageName` for the pill over each.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local StarterPlayer = game:GetService("StarterPlayer")

local Style = require(script.Parent:WaitForChild("Style"))
local C, N = Style.C, Style.N

local WheelStage = {}

local FOV = 48 -- (SHANNON, 2026-12-06: "zoom out from the animals slightly")
-- The home shot: from the side of the line to the Legion, HOME_YAW round and HOME_PITCH down, so the Legion stands on
-- the left and the team on the right with nobody behind anybody. As close as it can stand with every Hit of both sides
-- inside the rect (x from, x to, y from, y to, down, of the screen: what the HUD leaves free), and in the screen's
-- middle as far as that allows. The reels' HUD (P5) sets its own with `enter`'s `rect`.
local HOME_YAW, HOME_PITCH = -math.rad(64), math.rad(26)
local HOME_RECT = { 0.05, 0.95, 0.14, 0.8 }
local PHONE_RECT = { 0.1, 0.9, 0.3, 0.76 } -- (the level and coins chips take the top left)
local STEP = "WheelStage"

type State = {
	folder: string,
	centre: CFrame,
	rect: { number }?,
	base: CFrame?, -- the camera's home, which the sway moves round
	still: number, -- os.clock() when the sway may begin
	tween: Tween?,
	fov: number,
	live: boolean,
	calm: boolean, -- no sway, no bobbing, no flash or shake (WheelShow.calm, P14c)
	pills: { BillboardGui },
}
local R: State = {
	folder = "",
	centre = CFrame.new(),
	rect = nil,
	base = nil,
	still = 0,
	tween = nil,
	fov = 70,
	live = false,
	calm = false,
	pills = {},
}

local function phone(): boolean -- the phone layout: a touch screen, or one too short for the desk (Style.compact)
	local cam = Workspace.CurrentCamera
	return cam ~= nil and Style.compact(cam.ViewportSize.Y)
end

-- The character stands still while the stage is up (the server stands it out of shot); `still` false gives its speeds back.
local function hold(still: boolean): Humanoid?
	local character = Players.LocalPlayer.Character
	local h = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if h and still and h.WalkSpeed ~= 0 then
		h.WalkSpeed, h.JumpPower, h.JumpHeight = 0, 0, 0
	elseif h and not still then
		h.WalkSpeed, h.JumpPower, h.JumpHeight =
			StarterPlayer.CharacterWalkSpeed, StarterPlayer.CharacterJumpPower, StarterPlayer.CharacterJumpHeight
	end
	return h
end

-- The standing model of `slot` on `side`, if it has streamed in.
function WheelStage.model(side: number, slot: number): Model?
	local f = Workspace:FindFirstChild(R.folder)
	for _, m in if f then f:GetChildren() else {} do
		if m:GetAttribute("Side") == side and m:GetAttribute("RumbleSlot") == slot then
			return m :: Model
		end
	end
	return nil
end

-- How many models of `side` stand here with their Hit (so the fit can be taken).
local function here(side: number): number
	local f, n = Workspace:FindFirstChild(R.folder), 0
	for _, m in if f then f:GetChildren() else {} do
		n += if m:GetAttribute("Side") == side and m:FindFirstChild("Hit") then 1 else 0
	end
	return n
end

-- The home shot: HudRumble's `view`, with the corners of every Hit of both sides inside the rect.
local function view(): CFrame?
	local c, cam = R.centre, Workspace.CurrentCamera
	if cam == nil then
		return nil
	end
	local pts = { c.Position }
	local f = Workspace:FindFirstChild(R.folder)
	for _, m in if f then f:GetChildren() else {} do
		local hit, side = m:FindFirstChild("Hit") :: BasePart?, m:GetAttribute("Side")
		if hit and (side == 1 or side == 2) then
			for i = 0, 7 do
				local corner = Vector3.new(i % 2 * 2 - 1, i // 2 % 2 * 2 - 1, i // 4 * 2 - 1)
				table.insert(pts, hit.CFrame * (corner * hit.Size / 2))
			end
		end
	end
	local yaw, pitch = HOME_YAW, HOME_PITCH
	local rect = R.rect or (if phone() then PHONE_RECT else HOME_RECT)
	local look = c:VectorToWorldSpace(
		Vector3.new(math.cos(yaw) * math.cos(pitch), -math.sin(pitch), -math.sin(yaw) * math.cos(pitch))
	)
	local rot = CFrame.lookAt(Vector3.zero, look)
	local right, up = rot.RightVector, rot.UpVector
	local tanV = math.tan(math.rad(FOV) / 2)
	local tanH = tanV * cam.ViewportSize.X / math.max(1, cam.ViewportSize.Y)
	local x0, x1 = (2 * rect[1] - 1) * tanH, (2 * rect[2] - 1) * tanH
	local y0, y1 = (1 - 2 * rect[4]) * tanV, (1 - 2 * rect[3]) * tanV
	-- standing w back, each point allows the eye's right and up shifts an interval: the least w where they all meet,
	-- the eye as near as that lets it to where the fight is in the screen's middle (`slo`, `shi`)
	local function fit(w: number): Vector3?
		local ulo, uhi, vlo, vhi = -math.huge, math.huge, -math.huge, math.huge
		local slo, shi = -math.huge, math.huge
		for k, p in pts do
			local q = p - pts[1]
			local x, y, z = q:Dot(right), q:Dot(up), q:Dot(look) + w
			if z < 1 then
				return nil
			end
			ulo, uhi = math.max(ulo, x - x1 * z), math.min(uhi, x - x0 * z)
			vlo, vhi = math.max(vlo, y - y1 * z), math.min(vhi, y - y0 * z)
			if k > 1 then -- (the first is the battle's centre, not a body)
				slo, shi = math.max(slo, x - tanH * z), math.min(shi, x + tanH * z)
			end
		end
		if ulo > uhi or vlo > vhi then
			return nil
		end
		return pts[1] + right * math.clamp((slo + shi) / 2, ulo, uhi) + up * (vlo + vhi) / 2 - look * w
	end
	local near, far = 0, 4000
	for _ = 1, 30 do
		local w = (near + far) / 2
		if fit(w) then
			far = w
		else
			near = w
		end
	end
	local eye = fit(far) :: Vector3
	return CFrame.lookAt(eye, eye + look)
end

-- The camera home, over `seconds` or at once. A move still under way is dropped first, or a cut made under it was
-- carried off to that move's end (seen in Studio, 2026-12-13).
function WheelStage.home(seconds: number?)
	local cam, want = Workspace.CurrentCamera, view()
	if cam == nil or want == nil then
		return
	end
	R.base, R.still = want, os.clock() + (seconds or 0) + 0.6 -- (the sway waits for the move to land)
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = FOV
	if R.tween then
		R.tween:Cancel()
		R.tween = nil
	end
	if seconds == nil then
		cam.CFrame = want
		return
	end
	R.tween = TweenService:Create(cam, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { CFrame = want })
	R.tween:Play()
end

-- A name pill over each model (the health bar over it is Creatures.client's).
local function label()
	for _, g in R.pills do
		g:Destroy()
	end
	R.pills = {}
	local small = phone() -- (a phone's pills are smaller, or six of them cover the stage)
	local f = Workspace:FindFirstChild(R.folder)
	for _, m in if f then f:GetChildren() else {} do
		local hit, name, side =
			m:FindFirstChild("Hit") :: BasePart?, m:GetAttribute("StageName"), m:GetAttribute("Side")
		if hit and type(name) == "string" then
			local g = Instance.new("BillboardGui")
			g.Name, g.Adornee, g.LightInfluence = "StagePill", hit, 0 -- (not AlwaysOnTop: Studio drew none that way)
			-- on the health bar's anchor, lifted by its own height so it stands just over the bar at any distance
			g.Size, g.StudsOffset =
				if small then UDim2.fromOffset(104, 18) else UDim2.fromOffset(150, 24),
				Vector3.new(0, hit.Size.Y / 2 + 1.2, 0)
			g.SizeOffset = Vector2.new(0, -0.8)
			local t = Instance.new("TextLabel")
			t.Size, t.BackgroundColor3, t.BackgroundTransparency = UDim2.fromScale(1, 1), N.glass, 0.25
			t.Text, t.Font, t.TextSize = name, Enum.Font.FredokaOne, if small then 12 else 16
			t.TextColor3 = if side == 1 then N.gold else C.bad
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = t
			t.Parent = g
			g.MaxDistance = 400
			g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") -- (a billboard in the model is not drawn: Creatures.client's note)
			m.Destroying:Once(function()
				g:Destroy()
			end)
			table.insert(R.pills, g)
		end
	end
end

-- The camera is the stage's while it is up: anything else that takes it (a respawn) gives it back, and while nothing
-- moves it the camera sways a little round what it looks at, so a stage waiting is not a still picture (off with
-- reduced motion). Bound just after the camera's own step and unbound by `leave`.
local function step()
	local cam, base = Workspace.CurrentCamera, R.base
	if cam == nil or not R.live then
		return
	end
	hold(true)
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		WheelStage.home()
		return
	end
	if base == nil or WheelStage.calm() then
		return
	end
	local t = os.clock() - R.still
	if t <= 0 then
		return
	end
	local much = math.min(1, t / 3)
	local pivot = base.Position + base.LookVector * (R.centre.Position - base.Position).Magnitude
	local turn = math.sin(t * 0.32) * math.rad(2.2) * much
	cam.CFrame = CFrame.new(pivot + Vector3.new(0, math.sin(t * 0.55) * 0.25 * much, 0))
		* CFrame.Angles(0, turn, 0)
		* CFrame.new(-pivot)
		* base
end

function WheelStage.active(): boolean
	return R.live
end

-- Whether the stage is calm now (WheelShow.calm, P14c). Every effect on it that sways, bobs, pulses, flashes or shakes asks
-- this first; the owner of the stage (HudWheelStage) sets it as a stage opens, from the player's setting.
function WheelStage.calm(): boolean
	return R.calm or GuiService.ReducedMotionEnabled
end

function WheelStage.setCalm(on: boolean)
	R.calm = on
end

-- Take the camera for the arena `f` names, waiting up to five seconds for its models (`f.team` and `f.foes` of them)
-- to stream in, as the home shot is fitted to them. `rect` is the part of the screen the HUD leaves free.
function WheelStage.enter(f: { folder: string, centre: CFrame, team: number, foes: number, rect: { number }? })
	local cam = Workspace.CurrentCamera
	if not R.live then
		R.fov = if cam then cam.FieldOfView else 70
		R.live = true
		GuiService.TouchControlsEnabled = false
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, step)
	end
	R.folder, R.centre, R.rect = f.folder, f.centre, f.rect
	WheelStage.home()
	task.spawn(function()
		local folder, waited = f.folder, 0
		while R.live and R.folder == folder and waited < 5 and (here(1) < f.team or here(2) < f.foes) do
			waited += task.wait(0.1)
		end
		if R.live and R.folder == folder then
			label()
			WheelStage.home(if waited > 0 then 0.3 else nil)
		end
	end)
end

-- The camera, the character and the touch controls back as they were. Safe to call when it is not up.
function WheelStage.leave()
	if not R.live then
		return
	end
	R.live, R.base = false, nil
	RunService:UnbindFromRenderStep(STEP)
	if R.tween then
		R.tween:Cancel()
		R.tween = nil
	end
	for _, g in R.pills do
		g:Destroy()
	end
	R.pills = {}
	GuiService.TouchControlsEnabled = true
	local h = hold(false)
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = R.fov
		if h then -- after a reset the subject was the dead character's: the picture stayed on the arena
			cam.CameraSubject = h
		end
	end
end

return WheelStage
