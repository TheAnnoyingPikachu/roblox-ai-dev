--!strict
-- The stage's models as a Wheel Duel round moves them (decision 0199, P5): the one place that writes their attributes
-- and positions on this client, so P7 (the animals' own attack clips) and P6 (a server that animates them) change one
-- file. Nothing here reaches the server: an attribute set on a model the server owns is this client's own until the
-- server sets it too (HudRumble.perform does the same), and `Creatures.client` reacts to it as it does to a battle's:
-- `Hp` and `MaxHp` draw the bar and float a number on every change, `HitAt` shows a hit, `Anim` and `AnimAt` play a clip.
-- A model is found by `WheelStage.model(side, slot)` (side 1 the team, 2 the Legion).

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Style = require(script.Parent:WaitForChild("Style"))
local WheelStage = require(script.Parent:WaitForChild("WheelStage"))
local C, N = Style.C, Style.N

local WheelActors = {}

local STEP = 9 -- an attacker steps up to this far from its target (Rumble.STEP: a battle's own)
local TONE = { gold = N.gold, bad = N.bad, blue = C.info, good = N.good }

local function play(m: Model, clip: string)
	m:SetAttribute("Anim", clip)
	m:SetAttribute("AnimAt", Workspace:GetServerTimeNow())
end

-- `m`'s Hp set to `hp`: Creatures.client draws the bar and floats the change.
local function setHp(m: Model, hp: number)
	m:SetAttribute("Hp", math.clamp(hp, 0, (m:GetAttribute("MaxHp") :: number?) or hp))
end

-- A strike of `amount` lands on a model that stands at `hp` after it: its bar falls, its number floats, its hit shows
-- (a power hit's number is gold and bigger), and it falls when the blow knocks it out.
function WheelActors.hit(side: number, slot: number, amount: number, big: boolean, ko: boolean, hp: number)
	local m = WheelStage.model(side, slot)
	if m == nil then
		return
	end
	if amount > 0 then
		m:SetAttribute("HitPower", if big then 1 else 0)
		m:SetAttribute("HitDmg", amount)
		m:SetAttribute("HitAt", Workspace:GetServerTimeNow())
	end
	setHp(m, hp)
	if ko then
		play(m, "die")
	end
end

function WheelActors.heal(side: number, slot: number, hp: number)
	local m = WheelStage.model(side, slot)
	if m then
		setHp(m, hp)
	end
end

-- A fallen team animal stands up at `hp`.
function WheelActors.revive(slot: number, hp: number)
	local m = WheelStage.model(1, slot)
	if m then
		play(m, "idle")
		setHp(m, hp)
	end
end

-- How big a regular attack's own effects are drawn for the grade its press earned (STATION-368; a draft)
local POWER = { miss = 0.6, good = 0.85, great = 1, perfect = 1.3 } :: { [string]: number }

-- The model steps up to its target (or plays its clip on the spot), strikes, and comes back after the blow. `move`
-- and `grade` choose and size its attack's own effects (Spells' "<family>@<move>"), aimed at the target.
function WheelActors.lunge(
	side: number,
	slot: number,
	toSide: number?,
	toSlot: number?,
	clip: string?,
	move: string?,
	grade: string?
)
	local m = WheelStage.model(side, slot)
	if m == nil then
		return
	end
	local to = if toSide and toSlot then WheelStage.model(toSide, toSlot) else nil
	local aim = if to and to ~= m then to:FindFirstChild("Hit") else nil
	m:SetAttribute("Strike", move)
	m:SetAttribute("StrikePower", if grade then POWER[grade] else nil)
	m:SetAttribute(
		"AimAt",
		if aim and aim:IsA("BasePart") then aim.Position - Vector3.new(0, aim.Size.Y / 2, 0) else nil
	)
	m:SetAttribute("AimHeight", if aim and aim:IsA("BasePart") then aim.Size.Y else nil)
	play(m, clip or "attack")
	local root, there = m.PrimaryPart, if to then to.PrimaryPart else nil
	if root == nil or there == nil or to == m then
		return
	end
	local from = root.CFrame
	local dir = (there.Position - from.Position) * Vector3.new(1, 0, 1)
	if dir.Magnitude < 1e-3 then
		return
	end
	local goal = from + dir.Unit * math.max(0, dir.Magnitude - STEP)
	local info = TweenInfo.new(0.35, Enum.EasingStyle.Quad)
	TweenService:Create(root, info, { CFrame = goal }):Play()
	task.delay(0.75, function()
		if root.Parent then
			TweenService:Create(root, info, { CFrame = from }):Play()
		end
	end)
end

-- A word floats up from a model and fades: a grade, a status, a move's name. `tone` is the rules' (gold, bad, blue).
function WheelActors.say(side: number, slot: number, text: string, tone: string?)
	local m = WheelStage.model(side, slot)
	local hit = if m then m:FindFirstChild("Hit") :: BasePart? else nil
	if hit == nil then
		return
	end
	local g = Instance.new("BillboardGui")
	g.Name, g.Adornee, g.LightInfluence, g.MaxDistance = "StageSay", hit, 0, 400
	g.Size = UDim2.fromOffset(220, 30)
	g.StudsOffset = Vector3.new(0, hit.Size.Y / 2 + 4, 0)
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency, t.Text = UDim2.fromScale(1, 1), 1, text
	t.Font, t.TextSize = Enum.Font.FredokaOne, 22
	t.TextColor3 = if tone then TONE[tone] or N.text else N.text
	Style.outline(t)
	t.Parent = g
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui") -- (as WheelStage's pills: a billboard in the model is not drawn)
	TweenService
		:Create(g, TweenInfo.new(1.3, Enum.EasingStyle.Quad), { StudsOffset = g.StudsOffset + Vector3.new(0, 3, 0) })
		:Play()
	task.delay(0.8, function()
		TweenService:Create(t, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	task.delay(1.4, function()
		g:Destroy()
	end)
end

return WheelActors
