-- Optional local motion study. No hooks into the game or combat systems.
if not game:GetService("RunService"):IsStudio() then return end
local players=game:GetService("Players")
local function attach(p)
 local function check()
  if p:GetAttribute("Admin")~=true then return end
  local pg=p:WaitForChild("PlayerGui",15)
  if not pg or pg:FindFirstChild("ElephantPreview") then return end
  script.ElephantPreview:Clone().Parent=pg
 end
 p:GetAttributeChangedSignal("Admin"):Connect(check)
 task.spawn(check)
end
players.PlayerAdded:Connect(attach)
for _,p in players:GetPlayers() do attach(p) end
