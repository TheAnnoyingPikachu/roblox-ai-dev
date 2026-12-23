-- Private editor review. Stored clips never replicate to a live server.
if not game:GetService("RunService"):IsStudio() then return end
local players=game:GetService("Players")
local function attach(p)
 local function spawnPanel()
  if p:GetAttribute("Admin")~=true then return end
  local pg=p:WaitForChild("PlayerGui",20)
  if not pg or pg:FindFirstChild("AtelierMotionScreen") then return end
  local view=script.AtelierMotionScreen:Clone()
  local read=view:WaitForChild("Fetch")
  read.OnServerInvoke=function(user,k)
   if user~=p or user:GetAttribute("Admin")~=true or type(k)~="string" then return nil end
   local parts=script.Takes:FindFirstChild(k)
   if not parts then return nil end
   local v={}
   for i=1,#parts:GetChildren() do
    local s=parts:FindFirstChild(tostring(i))
    if not s then return nil end
    v[i]=s.Value
   end
   return table.concat(v)
  end
  view.Parent=pg
 end
 p:GetAttributeChangedSignal("Admin"):Connect(spawnPanel)
 task.defer(spawnPanel)
end
players.PlayerAdded:Connect(attach)
for _,player in players:GetPlayers() do attach(player) end
