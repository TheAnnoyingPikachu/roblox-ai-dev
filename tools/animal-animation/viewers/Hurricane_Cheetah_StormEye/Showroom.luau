-- Only inserted by the Studio-only host for an authorised preview.
local player=game.Players.LocalPlayer
local pg=player.PlayerGui
local viewer=require(script:WaitForChild("Anatomy"))
local hub=require(player.PlayerScripts:WaitForChild("StationsClient"):WaitForChild("AnimationHub"))
local function launch(key)
 if player:GetAttribute("Admin")~=true then return end
 hub.close()
 viewer.open(key)
end
local function hook(gui)
 if gui.Name~="AnimationHub" then return end
 task.defer(function()
  if not gui.Parent then return end
  local root=gui:FindFirstChildOfClass("Frame")
  if not root then return end
  local title=root:FindFirstChildOfClass("TextLabel")
  if not title or root:FindFirstChild("CompareHC") then return end
  local b=Instance.new("TextButton")
  b.Name="CompareHC" b.Text="Compare Rigify" b.Font=Enum.Font.GothamBold b.TextSize=14
  b.BackgroundColor3=Color3.fromRGB(90,224,242) b.TextColor3=Color3.fromRGB(22,31,38)
  b.Size=UDim2.fromOffset(162,32) b.Position=UDim2.new(.5,-81,0,107)
  b.BorderSizePixel=0 b.Parent=root Instance.new("UICorner",b)
  local function update() b.Visible=title.Text:lower():find("hurricane cheetah",1,true)~=nil end
  title:GetPropertyChangedSignal("Text"):Connect(update) update()
  b.Activated:Connect(function() launch("idle") end)
 end)
end
pg.ChildAdded:Connect(hook)
for _,g in pg:GetChildren() do hook(g) end
local event=Instance.new("BindableEvent")
event.Name="Preview"
event.Event:Connect(function(cmd,key,t)
 if cmd=="open" then launch(key)
 elseif cmd=="close" then viewer.close()
 elseif cmd=="hub" then viewer.close() hub.open() if hub.choose then hub.choose("creature_cheetah_hurricane_forge") end
 elseif cmd=="play" and viewer.play then viewer.play(key,t)
 elseif cmd=="speed" and viewer.speed then viewer.speed(key)
 elseif cmd=="slope" and viewer.slope then viewer.slope(key)
 elseif cmd=="eye" and viewer.eye then viewer.eye(key)
 elseif cmd=="mode" and viewer.mode then viewer.mode(key)
 elseif cmd=="angle" and viewer.angle then viewer.angle(key)
 elseif cmd=="sequence" and viewer.sequence then viewer.sequence(key)
 elseif cmd=="ground" and viewer.ground then viewer.ground(key)
 elseif cmd=="skeleton" and viewer.skeleton then viewer.skeleton(key)
 elseif cmd=="scrub" and viewer.scrub then viewer.scrub(key)
 end
end)
event.Parent=script.Parent
