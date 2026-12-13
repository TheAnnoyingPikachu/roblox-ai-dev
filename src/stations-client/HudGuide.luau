--!strict
-- The guide (SHANNON, 2026-12-03: "making players familiar with the game, buying and hatching their first egg,
-- training their first animal and buying their first ranch upgrade"): while the goal on the strip is one of the
-- first steps (StationGoals), a gold ring pulses round the next thing to press for it, through the menus. It
-- never presses anything and never stands in the way: close the menu and it rings the way back in.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationGoals = require(Shared:WaitForChild("StationGoals"))
local StationProgress = require(Shared:WaitForChild("StationProgress"))
local Style = require(script.Parent:WaitForChild("Style"))
local player = game:GetService("Players").LocalPlayer
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local N = Style.N
local screen = App.screen

-- For each first step, what to ring: the first of these on screen, a button's text, its name or its `Guide`
-- attribute. The deepest comes first, so with its menu open the ring is on the button inside it, and with it shut
-- on the way in (on a phone the Ranch is under More, as "Ranch menu", and Train is on an animal's own page, a
-- press on its card away: QA sweep, HUD-19).
local WAY: { [string]: { string } } = {
	egg = { "Hatch one", "Buy 1", "Eggs" },
	train = { "Train", "AnimalCard", "Animals" },
	build = { "Upgrade", "Ranch menu", "Ranch", "More" },
	wave3 = { "ToBattle" },
}
-- With an egg in the storage the next press is "Hatch one", never another "Buy 1" (QA sweep, HUD-11: the ring stayed
-- on Buy, and three Meadow Eggs are a new save's 300 coins); on a phone that is behind the egg page's Back.
local EGG_HELD = { "Hatch one", "‹  Back", "Eggs" }

-- the path for goal `id` on save `p`
local function wayFor(p: any, id: string): { string }?
	if id == "egg" then
		for _, e in p.eggs do
			if not e.since then
				return EGG_HELD
			end
		end
	elseif id == "build" then
		for _, u in StationConfig.UPGRADES do
			if StationProgress.canUpgrade(p, u.id) then
				return WAY.build
			end
		end
		return WAY.wave3 -- nothing at the ranch can be paid for yet: the way on is a battle (HUD-19)
	end
	return WAY[id]
end

local over = Instance.new("ScreenGui")
-- under the top bar like the HUD: AbsolutePosition is in that space for every ScreenGui (HudIntro)
over.Name, over.ResetOnSpawn, over.IgnoreGuiInset = "StationsGuide", false, false
over.DisplayOrder = screen.DisplayOrder + 1
local ring = Instance.new("Frame")
ring.BackgroundTransparency, ring.Visible, ring.AnchorPoint = 1, false, Vector2.new(0.5, 0.5)
Style.round(ring, 18)
local ringEdge = Style.stroke(ring, N.gold, 6)
ring.Parent = over
over.Parent = player:WaitForChild("PlayerGui")

-- whether `g` is drawn: it and everything it is in are visible, inside the HUD
local function shown(g: GuiObject): boolean
	local x: Instance? = g
	while x and x ~= screen do
		if x:IsA("GuiObject") and not x.Visible then
			return false
		end
		x = x.Parent
	end
	return x == screen and g.AbsoluteSize.X > 0
end

-- what the ring is on now: what the tutorial's card is about (`S.tourWay`, HudTour), else the goal's next press;
-- nil outside the first steps, in the intro or a fight
local function target(): GuiObject?
	local p = S.profile
	local way: { string }? = S.tourWay
	if way == nil then
		local goal = if p and not S.intro and not S.fighting then StationGoals.next(p) else nil
		way = if goal then wayFor(p, goal.id) else nil
	end
	if way == nil then
		return nil
	end
	local all = screen:GetDescendants()
	for _, want in way do
		for _, d in all do
			if
				d:IsA("GuiButton")
				and (d.Name == want or d:GetAttribute("Guide") == want or (d:IsA("TextButton") and d.Text == want))
				and shown(d)
			then
				return d
			end
		end
	end
	return nil
end

local on: GuiObject? = nil
local lookedAt = 0
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	if now - lookedAt > 0.3 then -- the search walks the whole HUD, so not every frame
		lookedAt, on = now, target()
	end
	local g = on
	ring.Visible = g ~= nil and g.Parent ~= nil and shown(g)
	if g and ring.Visible then
		local size = g.AbsoluteSize + Vector2.one * (18 + 6 * math.sin(now * 5)) -- it breathes, to catch the eye
		local middle = g.AbsolutePosition + g.AbsoluteSize / 2
		ring.Position, ring.Size = UDim2.fromOffset(middle.X, middle.Y), UDim2.fromOffset(size.X, size.Y)
		ringEdge.Transparency = 0.1 + 0.15 * math.sin(now * 5)
	end
end)

return nil
