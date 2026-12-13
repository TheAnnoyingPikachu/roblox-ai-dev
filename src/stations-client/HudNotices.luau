--!strict
-- The notice board (decision 0150): a letter in the top-right corner of the HUD and the small note it opens,
-- which never covers the middle of the screen. While a notice is unread the letter bobs, flaps and rings out,
-- with the count on it; a notice is a few pages (StationNotices), and reading its last page tells the server.
-- Display only. One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local ExperienceNotificationService = game:GetService("ExperienceNotificationService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationNotices = require(Shared:WaitForChild("StationNotices"))
local Style = require(script.Parent:WaitForChild("Style"))
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local nav = App.nav
local C = Style.C

local LETTER = 88

-- The letter: its own picture and nothing round it, first in the top-right column.
local holder = Instance.new("Frame")
holder.Name, holder.BackgroundTransparency, holder.LayoutOrder = "Letter", 1, -1
holder.Size = UDim2.fromOffset(LETTER + 12, LETTER)
holder.Parent = nav:WaitForChild("Side")
local ping = Style.icon(holder, "ui_letter", LETTER) -- a gold echo of the letter that rings outwards
ping.Name, ping.AnchorPoint, ping.ImageColor3 = "Ping", Vector2.new(0.5, 0.5), C.gold
local letter = Instance.new("ImageButton")
letter.Name, letter.BackgroundTransparency, letter.AutoButtonColor = "Open", 1, false
letter.AnchorPoint, letter.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(LETTER, LETTER)
letter.Image, letter.ScaleType = Style.image("ui_letter"), Enum.ScaleType.Fit
letter.Parent = holder
local dot = Style.dot(letter, "1")

-- On a phone the other notes stand left of the dock (Hud.client), so the letter keeps the corner by itself, smaller:
-- at full size it reaches down over the dock on a small screen.
local column = holder.Parent :: Instance
local note = Style.panel(nav, UDim2.fromOffset(340, 440))
local function place()
	local small = Style.compact(App.root.Size.Y.Offset)
	local size = if small then 60 else LETTER
	holder.Size, letter.Size = UDim2.fromOffset(size + 12, size), UDim2.fromOffset(size, size)
	holder.Parent = if small then nav else column
	holder.AnchorPoint = if small then Vector2.new(1, 0) else Vector2.zero
	holder.Position = if small then UDim2.new(1, -14, 0, 4) else UDim2.new()
	-- a phone has no room under the letter (QA sweep, HUD-1: "Next" was below the screen): the note takes the
	-- corner from the top, wider, and only as tall as the screen
	local screen = App.root.Size
	note.Position = UDim2.new(1, -14, 0, if small then 4 else 12 + LETTER + 8)
	note.Size =
		UDim2.fromOffset(if small then math.min(460, screen.X.Offset - 28) else 340, math.min(440, screen.Y.Offset - 8))
end
App.root:GetPropertyChangedSignal("Size"):Connect(place)
Style.onInput(place)
place()

-- The note: under the letter, in the corner.
note.Name, note.Visible, note.ZIndex = "Notices", false, 20
note.AnchorPoint = Vector2.new(1, 0)
local head = Style.text(note, "Notices", 18, C.muted, UDim2.new(1, -70, 0, 24))
head.Position = UDim2.fromOffset(16, 14)
local body = Instance.new("Frame")
body.Name, body.BackgroundTransparency = "Body", 1
body.Position, body.Size = UDim2.fromOffset(16, 50), UDim2.new(1, -32, 1, -66)
body.Parent = note

local open: StationNotices.Notice? = nil -- the notice being read (nil: the list)
local page = 1
local draw: () -> ()

local function read(): { string }
	return if S.profile then S.profile.notices or {} else {}
end

local function close()
	note.Visible, open = false, nil
	GuiService.TouchControlsEnabled = S.openName == nil and not S.fighting
end
local shut = Style.button(note, "X", close, "danger", UDim2.fromOffset(34, 34))
shut.AnchorPoint, shut.Position = Vector2.new(1, 0), UDim2.new(1, -12, 0, 10)

local function drawList()
	head.Text = "Notices"
	Style.list(body, 8)
	for k, n in StationNotices.LIST do
		local new = table.find(read(), n.id) == nil
		local row = Style.button(body, "", function()
			open, page = n, 1
			draw()
		end, if new then "primary" else "ghost", UDim2.new(1, 0, 0, 60))
		row.Name, row.LayoutOrder = n.id, k
		local title = Style.text(row, n.title, 16, C.text, UDim2.new(1, -70, 0, 20))
		title.Position, title.TextTruncate = UDim2.fromOffset(12, 9), Enum.TextTruncate.AtEnd
		local sub = Style.small(row, n.sub, 13, C.muted, UDim2.new(1, -70, 0, 16))
		sub.Position, sub.TextTruncate = UDim2.fromOffset(12, 32), Enum.TextTruncate.AtEnd
		local tag = Style.small(row, if new then "NEW" else "read", 13, if new then C.bad else C.muted)
		tag.AnchorPoint, tag.Position = Vector2.new(1, 0.5), UDim2.new(1, -12, 0.5, 0)
		tag.Size, tag.TextXAlignment = UDim2.fromOffset(50, 16), Enum.TextXAlignment.Right
	end
end

local function drawPage(n: StationNotices.Notice)
	local p = n.pages[page]
	head.Text = if #n.pages > 1 then `Notices · {page} of {#n.pages}` else "Notices"
	local y = 0
	local tall = if #p.title > 24 then 60 else 32 -- one line or two
	local title = Style.text(body, p.title, 24, C.text, UDim2.new(1, 0, 0, tall))
	title.TextWrapped, title.TextYAlignment = true, Enum.TextYAlignment.Top
	y += tall + 8
	local small = Style.compact(App.root.Size.Y.Offset) -- a phone: smaller art, so the words and button fit
	if p.art == "guardian" then -- the beta reward's own picture (ForgeGUI, from the Sahara Guardian's model)
		local art = Instance.new("ImageLabel")
		local high = if small then 100 else 172
		art.Name, art.Image = "Guardian", Style.image("ui_guardian")
		art.ScaleType = if small then Enum.ScaleType.Fit else Enum.ScaleType.Crop
		art.BackgroundColor3, art.Position, art.Size = C.gold, UDim2.fromOffset(0, y), UDim2.new(1, 0, 0, high)
		Style.round(art, 12)
		Style.stroke(art, C.ink, 3)
		art.Parent = body
		local only = Style.chip(art, "BETA ONLY", C.bad, Color3.new(1, 1, 1))
		only.Position = UDim2.fromOffset(8, 8)
		y += high + 10
	elseif p.art == "letter" then
		local high = if small then 72 else 120
		local art = Style.icon(body, "ui_letter", high)
		art.AnchorPoint, art.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, y)
		y += high + 8
	end
	local text = Style.small(body, p.text, 16, C.text, UDim2.new(1, 0, 1, -y - 56))
	text.Position, text.TextWrapped, text.TextYAlignment = UDim2.fromOffset(0, y), true, Enum.TextYAlignment.Top
	local last = page == #n.pages
	local go = Style.button(body, if last then "Let's go!" else "Next", function()
		if last then
			if table.find(read(), n.id) == nil then
				App.send("notice", n.id)
			end
			close()
		else
			page += 1
			draw()
		end
	end, "good", UDim2.new(1, 0, 0, 46))
	go.AnchorPoint, go.Position = Vector2.new(0, 1), UDim2.fromScale(0, 1)
	if page > 1 or #StationNotices.LIST > 1 then
		local back = Style.button(body, "<", function()
			if page > 1 then
				page -= 1
			else
				open = nil
			end
			draw()
		end, "ghost", UDim2.fromOffset(46, 46))
		back.AnchorPoint, back.Position = Vector2.new(0, 1), UDim2.fromScale(0, 1)
		go.Size, go.AnchorPoint, go.Position = UDim2.new(1, -54, 0, 46), Vector2.new(1, 1), UDim2.fromScale(1, 1)
	end
end

function draw()
	Style.clear(body)
	for _, l in body:GetChildren() do
		if l:IsA("UIListLayout") then
			l:Destroy()
		end
	end
	if open then
		drawPage(open)
	else
		drawList()
	end
end

letter.Activated:Connect(function()
	if note.Visible then
		close()
		return
	end
	-- straight to the newest unread notice; the list when all are read
	open, page = StationNotices.unread(read())[1], 1
	Style.sound("press")
	draw()
	note.Visible = true
	GuiService.TouchControlsEnabled = false -- (QA sweep, PHN-3: the jump button lay on the note and took its taps)
end)

-- "Your animals are ready" (decision 0178): Roblox's own opt-in prompt, once a session, right after the player
-- starts a training or an egg; only when the server says alerts are set up, and not during the lesson.
local asked, waiting = false, nil :: number?
local function offerAlerts()
	if asked or not S.profile then
		return
	end
	local n = 0
	for _, a in S.profile.animals do
		n += if a.at then 1 else 0
	end
	for _, e in S.profile.eggs do
		n += if e.since then 1 else 0
	end
	local started = waiting ~= nil and n > waiting
	waiting = n
	if started and S.profile.tour == 0 and ReplicatedStorage:GetAttribute("ReadyAlerts") then
		asked = true
		task.spawn(pcall, function()
			if ExperienceNotificationService:CanPromptOptInAsync() then
				ExperienceNotificationService:PromptOptIn()
			end
		end)
	end
end

-- The letter calls while something is unread: it bobs, flaps like its wings and rings out in gold.
local unread, checked = 0, 0
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	if t - checked > 0.25 then
		checked = t
		offerAlerts()
		unread = if S.profile then #StationNotices.unread(read()) else 0
		dot.Visible, dot.Text = unread > 0, tostring(unread)
	end
	local calling = unread > 0 and not note.Visible
	local beat = t % 1.6 / 1.6 -- one ring every 1.6 s
	letter.Position = UDim2.new(0.5, 0, 0.5, if calling then math.sin(t * 5) * 4 else 0)
	letter.Rotation = if calling then math.sin(t * 10) * math.max(0, math.sin(t * 2.5)) * 9 else 0
	ping.Visible = calling
	ping.Position = letter.Position
	ping.Size = UDim2.fromOffset(letter.Size.X.Offset * (1 + beat * 0.9), letter.Size.Y.Offset * (1 + beat * 0.9))
	ping.ImageTransparency = 0.35 + beat * 0.65
end)

return nil
