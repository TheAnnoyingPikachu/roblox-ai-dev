--!strict
-- The moments (the Moments board): menus stay calm so these can be loud. Another player's rare hatch runs
-- across the top in ink, a new level says what it unlocked with one click to go and look, and a hatch's
-- scene ends on where the animal goes. (The scene itself is `HatchSpin`; messages are `Style.toast`.) One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Format"))
local RumbleCampaign = require(Shared:WaitForChild("RumbleCampaign"))
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationGoals = require(Shared:WaitForChild("StationGoals"))
local StationProgress = require(Shared:WaitForChild("StationProgress"))
local Style = require(script.Parent:WaitForChild("Style"))
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local C = App.C
local root = App.root
local Hud = App.Hud

local SLIDE = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- The server strip: "BlueRanger hatched a mythic Shadow Lion!" in ink across the top, under the goal.
local strip = Instance.new("TextLabel")
strip.Name = "ServerStrip"
strip.AnchorPoint, strip.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, -80)
strip.Size, strip.AutomaticSize = UDim2.fromOffset(0, 44), Enum.AutomaticSize.X
strip.BackgroundColor3, strip.TextColor3 = C.ink, C.sand
strip.Font, strip.TextSize, strip.RichText = Enum.Font.FredokaOne, 19, true
strip.ZIndex, strip.Visible = 30, false
Style.round(strip, 22)
Style.stroke(strip, C.gold, 3)
local stripPad = Instance.new("UIPadding")
stripPad.PaddingLeft, stripPad.PaddingRight = UDim.new(0, 22), UDim.new(0, 22)
stripPad.Parent = strip
strip.Parent = root
local stripAt = 0
function Hud.announce(who: string, what: string)
	stripAt += 1
	local mine = stripAt
	local rich = string.gsub(what, "^(an?) (%a+)", function(article: string, rarity: string)
		local colour = Style.RARITY[string.lower(rarity)]
		return if colour
			then `{article} <font color="#{colour:ToHex()}">{string.upper(rarity)}</font>`
			else `{article} {rarity}`
	end)
	strip.Text = `<font color="#{C.gold:ToHex()}">{who}</font> hatched {rich}!`
	strip.Visible, strip.Position = true, UDim2.new(0.5, 0, 0, -80)
	TweenService:Create(strip, SLIDE, { Position = UDim2.new(0.5, 0, 0, 84) }):Play()
	task.delay(5, function()
		if stripAt == mine then
			TweenService:Create(strip, TweenInfo.new(0.3), { Position = UDim2.new(0.5, 0, 0, -80) }):Play()
			task.wait(0.3)
			strip.Visible = stripAt ~= mine -- gone, unless a newer one came in meanwhile
		end
	end)
end

-- The level card: the new level in a gold ring and the XP to the next (decision 0132: levels are for show).
-- The same card says when a beaten wave opens an egg, with a button to go and look.
local card = Style.card(root, UDim2.fromOffset(430, 120))
card.Name, card.AnchorPoint, card.Visible = "LevelCard", Vector2.new(0.5, 0), false
card.Position, card.ZIndex = UDim2.new(0.5, 0, 0, 140), 30
local medal = Style.frame(card, UDim2.fromOffset(84, 84), C.gold)
medal.Position = UDim2.fromOffset(18, 18)
Style.round(medal, 42)
Style.stroke(medal, C.ink, 4)
local medalText = Style.text(medal, "", 38, C.ink, UDim2.fromScale(1, 1))
medalText.TextXAlignment = Enum.TextXAlignment.Center
local title = Style.text(card, "", 26, C.text, UDim2.new(1, -130, 0, 30))
title.Position = UDim2.fromOffset(118, 16)
local line = Style.small(card, "", 14, C.muted, UDim2.new(1, -130, 0, 20))
line.Position = UDim2.fromOffset(118, 48)
local look: StationConfig.Egg? = nil
-- Cards wait their turn: one win can open several eggs at once (QA sweep, HUD-21: only the last was shown).
local cards: { number | StationConfig.Egg } = {}
local looking = false -- "See what is inside" was pressed: the next card waits until that menu is closed
local go = Style.button(card, "See what is inside", function()
	card.Visible, looking = false, true
	if look then
		Hud.pickEgg(look.id)
	end
end, "primary", UDim2.fromOffset(190, 38))
go.Position, go.TextSize = UDim2.fromOffset(118, 72), 16
function Hud.levelUp(level: number | StationConfig.Egg) -- a level, or an egg just opened
	for k = 2, #cards do -- one waiting level card is enough: the newest
		if type(level) == "number" and type(cards[k]) == "number" then
			cards[k] = level
			return
		end
	end
	table.insert(cards, level)
	if #cards > 1 then
		return -- the call that is showing them takes this one in turn
	end
	while cards[1] do
		while S.fighting do -- waves pay mid-run: the card waits until the player is back from the field
			task.wait(0.5)
		end
		local due = cards[1]
		local opened: StationConfig.Egg? = if type(due) == "table" then due else nil
		look = opened
		if opened then
			local region = if Hud.rumbles() then RumbleCampaign.gate(opened.wave :: number) else nil
			medalText.Text, title.Text = tostring(region or opened.wave), `{opened.name} unlocked!`
			line.Text = if region then `For beating the Region {region} boss` else `For beating wave {opened.wave}`
		else
			local n = due :: number
			local p = S.profile
			medalText.Text, title.Text = tostring(n), `Level {n}!`
			line.Text = if p then `{Format.commas(StationProgress.xpFor(n + 1) - p.xp)} XP to level {n + 1}` else ""
		end
		go.Visible = opened ~= nil
		card.Visible = true
		Style.sound("claim")
		local pop = card:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		pop.Scale, pop.Parent = 0.5, card
		TweenService:Create(pop, SLIDE, { Scale = 1 }):Play()
		local close = os.clock() + (if opened then 8 else 5)
		while card.Visible and os.clock() < close do
			task.wait(0.25)
		end
		card.Visible = false
		table.remove(cards, 1)
		while cards[1] and looking and S.openName ~= nil do
			task.wait(0.5)
		end
		looking = false
	end
end

-- The welcome-back card (decision 0121): on joining, what trained, hatched and filled while the player was away.
-- Up to three lines; nothing to say, no card.
local back = Style.card(root, UDim2.fromOffset(480, 176))
back.Name, back.AnchorPoint, back.Visible = "WelcomeBack", Vector2.new(0.5, 0), false
back.Position, back.ZIndex = UDim2.new(0.5, 0, 0, 140), 30
local backTitle = Style.text(back, "Welcome back!", 26, C.text, UDim2.new(1, -40, 0, 30))
backTitle.Position = UDim2.fromOffset(20, 14)
local backLines = Style.text(back, "", 18, C.text, UDim2.new(1, -40, 0, 80))
backLines.Position, backLines.TextWrapped = UDim2.fromOffset(20, 48), true
backLines.TextYAlignment = Enum.TextYAlignment.Top
local backOk = Style.button(back, "Great", function()
	back.Visible = false
end, "primary", UDim2.fromOffset(120, 36))
backOk.AnchorPoint, backOk.Position, backOk.TextSize = Vector2.new(1, 1), UDim2.new(1, -16, 1, -12), 16
function Hud.welcomeBack(p: any, now: number)
	local away = StationProgress.away(p, now)
	local lines = {}
	for k, t in away.trained do
		if k > 2 then
			table.insert(lines, `and {#away.trained - 2} more trained`)
			break
		end
		local stat = string.upper(string.sub(t.stat, 1, 1)) .. string.sub(t.stat, 2)
		-- by the name every other screen gives it: a variant's own (QA sweep, HUD-7)
		table.insert(lines, `{App.nameOf(t)} trained {stat} from {t.from} to {t.to}`)
	end
	if away.eggs > 0 then
		table.insert(lines, if away.eggs == 1 then "1 egg is ready to open" else `{away.eggs} eggs are ready to open`)
	end
	if away.mill > 0 then
		table.insert(lines, `The Windmill holds {Format.plural(away.mill, "coin")}`)
	end
	if #lines == 0 then
		return
	end
	while #lines > 3 do
		table.remove(lines)
	end
	backLines.Text = table.concat(lines, "\n")
	back.Visible = true
	task.delay(12, function()
		back.Visible = false
	end)
end

-- The end of a hatch's scene (HatchSpin): every hatch goes to the barn (decision 0153), so the new animal can be
-- put in the team from here; an intro starter that joined the team says so. `row` is the scene's button row,
-- `close` closes the scene. The button does what it says (QA sweep, HUD-12, PLAY-23: it opened Animals, where "Join
-- team" was out of sight and refused a full team): with room it sends the team change; with a full team it reads
-- "Swap into my team" and asks who leaves, and the server makes the swap in one change (`swap`).
function Hud.hatchChoice(a: any, row: Frame, close: () -> ())
	local born: any = nil
	if S.profile then
		for _, x in S.profile.animals do
			if x.s == a.s and x.v == a.v and (born == nil or x.id > born.id) then
				born = x
			end
		end
	end
	if born and (table.find(S.profile.team, born.id) ~= nil or S.profile.titan == born.id) then
		Style.chip(row, "Joined your team", C.good, Color3.new(1, 1, 1)).TextSize = 18
		-- (decision 0170: the walk opens three of these; a tap, a click, a key or a gamepad's A goes on)
		Style.button(row, "Continue", close, "primary", UDim2.fromOffset(170, 44)).TextSize = 17
		local keys = UserInputService.InputBegan:Connect(function(input)
			local key = input.KeyCode
			if key == Enum.KeyCode.Space or key == Enum.KeyCode.Return or key == Enum.KeyCode.ButtonA then
				close()
			end
		end)
		row.Destroying:Connect(function()
			keys:Disconnect()
		end)
	elseif born then
		local id = born.id
		local titan = StationProgress.isTitan(born)
		local full = not titan and #S.profile.team >= StationProgress.TEAM_SIZE
		local words = if full
			then "Swap into my team"
			elseif titan and S.profile.titan then "Swap in as my Titan"
			else "Add to my team"
		Style.button(row, words, function()
			if not full then
				if App.send("team", id) then
					close()
				end
				return
			end
			row:SetAttribute("Hold", true) -- (HatchSpin: the scene does not close by itself under the question)
			Style.clear(row)
			Style.chip(row, "Who leaves?", C.accent, C.accentText).TextSize = 17
			for _, out in S.profile.team do
				local _, x = StationProgress.find(S.profile, out)
				if x then
					Style.button(row, App.nameOf(x), function()
						if App.send("swap", id, out) then
							close()
						end
					end, "primary", UDim2.fromOffset(170, 44)).TextSize =
						16
				end
			end
			Style.button(row, "Keep in the barn", close, "ghost", UDim2.fromOffset(160, 44)).TextSize = 16
		end, "primary", UDim2.fromOffset(if full or titan then 210 else 190, 44)).TextSize =
			17
		Style.button(row, "Keep in the barn", close, "ghost", UDim2.fromOffset(190, 44)).TextSize = 17
		return
	end
	Style.button(row, "Continue", close, "primary", UDim2.fromOffset(170, 44)).TextSize = 17
end

-- The goal log (the IntroOwn board): the goals done with what they pay, the one on screen with how far it is,
-- and the next few. Opened by clicking the goal strip.
local log = App.sheets.goals
App.redraw.goals = function()
	Style.clear(log.body)
	Style.clear(log.chips)
	Style.clear(log.count)
	local p = S.profile
	local nextGoal = StationGoals.next(p)
	local done, ahead = 0, 0
	for k, g in StationGoals.LIST do
		local got = StationGoals.done(p, g)
		local now = nextGoal ~= nil and g.id == nextGoal.id
		done += if got then 1 else 0
		if not got and not now then
			ahead += 1
			if ahead > 3 then
				continue
			end
		end
		local items = StationGoals.items(p, g)
		local row = Style.card(
			log.body,
			UDim2.new(1, -12, 0, if now then 84 else 64),
			if now then C.accent elseif got then C.good else nil
		)
		row.LayoutOrder = k
		if not got and not now then
			Style.paint(row, C.sand)
		end
		local picture = Instance.new("ImageLabel")
		picture.BackgroundTransparency = 1
		picture.Image = if got then Style.image("check") else (App.iconsOf(items))
		picture.Position, picture.Size = UDim2.fromOffset(12, 10), UDim2.fromOffset(44, 44)
		picture.Parent = row
		local name = Style.text(row, g.text, 18, C.text, UDim2.new(1, -84, 0, 22))
		name.Position = UDim2.fromOffset(66, 10)
		local words = App.rewardWords(items)
		local small = Style.small(
			row,
			-- a done goal says only that: today's reward is not what it paid (QA sweep, HUD-15)
			if got then "Done" elseif now then `{StationGoals.label(p, g)} · pays {words}` else `Pays {words}`,
			13,
			C.muted,
			UDim2.new(1, -84, 0, 18)
		)
		small.Position = UDim2.fromOffset(66, 34)
		if now then
			local bar, set = Style.bar(row, UDim2.new(1, -84, 0, 10), C.accent)
			bar.Position = UDim2.fromOffset(66, 60)
			local f, of = StationGoals.progress(p, g)
			set(f / math.max(1, of))
		end
	end
	Style.chip(log.chips, `{done} of {#StationGoals.LIST} done`)
end

return nil
