local p=game.Players.LocalPlayer
local pg=p.PlayerGui
local ui=script.Parent
local Viewer=require(script.Viewer)
local hub=require(p.PlayerScripts:WaitForChild("StationsClient"):WaitForChild("AnimationHub"))
local roster=game.HttpService:JSONDecode(script.Roster.Value)
local open=false
local function run(k,clip)
 if open or not k or not table.find(roster,k) or not p:GetAttribute("Admin") then return end
 open=true
 Viewer.close()
 hub.close()
 local ok,why=pcall(Viewer.open,ui,k,clip or "idle")
 open=false
 if not ok then
  Viewer.close()
  warn("Atelier review",k,why)
  hub.open()
 end
end
local function hook(gui)
 if gui.Name~="AnimationHub" then return end
 task.defer(function()
  local root=gui:FindFirstChildOfClass("Frame")
  if not root or root:FindFirstChild("AtelierMotionButton") then return end
  local title=root:FindFirstChildOfClass("TextLabel")
  if not title then return end
  local b=Instance.new("TextButton")
  b.Name="AtelierMotionButton" b.Text="Rigify review" b.Font=Enum.Font.GothamBold b.TextSize=14
  b.BackgroundColor3=Color3.fromRGB(126,221,207) b.TextColor3=Color3.fromRGB(22,31,38)
  b.Size=UDim2.fromOffset(162,32) b.Position=UDim2.new(.5,-81,0,146)
  b.BorderSizePixel=0 b.Parent=root Instance.new("UICorner",b)
  local k
  local function update()
   local label=(title.Text:match("^(.-)%s*/") or ""):lower():gsub("%W","")
   k=nil
   for _,id in roster do
    local animal,tail=id:match("^([^_]+)_?(.*)$")
    if tail..animal==label then k=id break end
   end
   b.Visible=k~=nil
  end
  title:GetPropertyChangedSignal("Text"):Connect(update) update()
  b.Activated:Connect(function() run(k) end)
 end)
end
pg.ChildAdded:Connect(hook)
for _,v in pg:GetChildren() do hook(v) end
local req=Instance.new("BindableEvent") req.Name="Preview"
req.Event:Connect(function(cmd,...)
 if cmd=="open" then run(...)
 elseif cmd=="close" then Viewer.close()
 elseif cmd=="hub" then
  Viewer.close() hub.open()
  local id=...
  if id and id~="hydra" and hub.choose then hub.choose("creature_"..id.."_forge") end
 elseif Viewer.api and type(Viewer.api[cmd])=="function" then Viewer.api[cmd](...) end
end)
req.Parent=ui
