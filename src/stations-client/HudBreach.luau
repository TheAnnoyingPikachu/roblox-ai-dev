--!strict
-- The Breach (decision 0148): the countdown for its last five minutes, the arrival, the boss's health bar with a
-- Strike button for the players whose Titans joined, and the result card (each player's chest and the top three).
-- Reads ReplicatedStorage's Breach* attributes and the server's `breach` and `breach_done` messages; display only,
-- a strike is a request the server may not believe. One part of the HUD: Hud.client.luau loads the parts in
-- order, and HudApp holds what they share.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BreachRules = require(Shared:WaitForChild("BreachRules"))
local Format = require(ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Format"))
local Style = require(script.Parent:WaitForChild("Style"))
local App: any = require(script.Parent:WaitForChild("HudApp"))
local root = App.root
local screen = App.screen
local rewardWords = App.rewardWords
local iconsOf = App.iconsOf
local remotes = ReplicatedStorage:WaitForChild("StationsRemotes")
local request = remotes:WaitForChild("Request") :: RemoteFunction
local fx = remotes:WaitForChild("Fx") :: RemoteEvent
local N = Style.N

local SEND = 0.25 -- seconds between batches of strikes, as a wave's clicks

-- The pill at the top: the countdown, then the boss's name and its health.
local pill = Style.glass(root, UDim2.fromOffset(460, 66), 18)
pill.Name, pill.AnchorPoint, pill.Position = "Breach", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 150)
pill.Visible, pill.ZIndex = false, 25
local title = Style.text(pill, "", 20, N.text, UDim2.new(1, -24, 0, 26))
title.Position, title.TextXAlignment = UDim2.fromOffset(12, 6), Enum.TextXAlignment.Center
local track, setHp = Style.track(pill, UDim2.new(1, -24, 0, 18), N.bad)
track.Position = UDim2.fromOffset(12, 38)
local joined, taps = false, 0
local strike = Style.button(root, "STRIKE!", function()
	taps += 1
end, "gold", UDim2.fromOffset(220, 64))
strike.AnchorPoint, strike.Position, strike.Visible = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 228), false

task.spawn(function()
	local sent = 0
	while true do
		local boss = ReplicatedStorage:GetAttribute("BreachBoss")
		local at = ReplicatedStorage:GetAttribute("BreachAt")
		local left = if type(at) == "number" then at - Workspace:GetServerTimeNow() else math.huge
		if type(boss) == "string" then
			local hp = (ReplicatedStorage:GetAttribute("BreachHp") :: number?) or 0
			local full = (ReplicatedStorage:GetAttribute("BreachMaxHp") :: number?) or 1
			title.Text = `{string.upper(boss)}  {Format.commas(math.ceil(hp))}`
			setHp(hp / math.max(1, full))
		elseif left > 0 and left <= BreachRules.WARN then
			title.Text = `The Breach opens in {Format.clock(left)}`
		end
		local counting = boss == nil and left > 0 and left <= BreachRules.WARN
		pill.Visible, track.Visible = boss ~= nil or counting, boss ~= nil
		strike.Visible = boss ~= nil and joined
		if taps > 0 and os.clock() - sent >= SEND then
			sent = os.clock()
			local n = math.min(taps, 20)
			taps = 0
			task.spawn(request.InvokeServer, request, "breach_tap", n)
		end
		task.wait(0.1)
	end
end)

-- The result card: beaten or not, what the player's chest held, and the top three.
local card = Style.glass(root, UDim2.fromOffset(460, 250), 18)
card.Name, card.AnchorPoint, card.Position = "BreachResult", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 228)
card.Visible, card.ZIndex = false, 30
local head = Style.text(card, "", 24, N.gold, UDim2.new(1, -28, 0, 30))
head.Position, head.TextXAlignment = UDim2.fromOffset(14, 12), Enum.TextXAlignment.Center
local body = Style.small(card, "", 15, N.text, UDim2.new(1, -28, 0, 190))
body.Position, body.TextYAlignment = UDim2.fromOffset(14, 50), Enum.TextYAlignment.Top
local shownAt = 0

fx.OnClientEvent:Connect(function(kind: string, payload: any)
	if kind == "breach" then
		joined = payload.joined == true
		Style.sound("claim")
		Style.toast(
			screen,
			if joined
				then `The {payload.name} has come through the Wave Portal! Your Titan fights it: tap STRIKE!`
				else `The {payload.name} has come through the Wave Portal!`,
			6,
			"bad"
		)
		local pop = pill:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		pop.Scale, pop.Parent = 1.6, pill
		TweenService:Create(pop, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	elseif kind == "breach_done" then
		joined = false
		local lines = {}
		if payload.dmg then
			table.insert(lines, `Your Titan did {Format.commas(payload.dmg)} damage.`)
		end
		if payload.items then
			table.insert(
				lines,
				`{if payload.rank then `#{payload.rank}! ` else ""}Your chest: {rewardWords(payload.items)}`
			)
			Style.toast(screen, `The Breach: {rewardWords(payload.items)}`, 5, "good", (iconsOf(payload.items)))
		elseif payload.dmg then
			table.insert(lines, "Not enough damage for a chest this time.")
		end
		for k, row in payload.top do
			table.insert(lines, `{k}. {row.name}  {Format.commas(row.dmg)}`)
		end
		head.Text = if payload.beaten then `{payload.name} beaten!` else `The {payload.name} got away`
		body.Text = table.concat(lines, "\n")
		card.Visible = true
		shownAt += 1
		local mine = shownAt
		task.delay(12, function()
			if shownAt == mine then
				card.Visible = false
			end
		end)
	end
end)

return nil
