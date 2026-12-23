-- Offline deserialize and compile the embedded scripts. Requires Lune 0.11.
local fs=require("@lune/fs")
local roblox=require("@lune/roblox")
local serde=require("@lune/serde")
local luau=require("@lune/luau")
local roots=roblox.deserializeModel(fs.readFile("../../../outputs/Rigify_Review.rbxmx"))
assert(#roots==1)
local host=roots[1]
assert(host:IsA("Script") and host.Name=="AtelierMotionReview" and host.Disabled==false)
local gui=host.AtelierMotionScreen
assert(gui:IsA("ScreenGui") and gui.Fetch:IsA("RemoteFunction"))
assert(gui.DisplayOrder==5110 and gui.ResetOnSpawn==false)
local study=gui.Study
local names=serde.decode("json",study.Roster.Value)
assert(#names==40 and names[40]=="hydra")
for _,obj in {host,study,study.Viewer,study.Panel,study.Coat} do
 local name=if obj==host then "Host" else obj.Name
 assert(obj.Source==fs.readFile(name..".luau"))
 assert(luau.compile(obj.Source))
end
local count=0
for _,name in names do
 local folder=host.Takes[name]
 local chunks={}
 for i=1,#folder:GetChildren() do
  chunks[i]=folder[tostring(i)].Value
  assert(#chunks[i]<=95000)
 end
 local bank=serde.decode("json",table.concat(chunks))
 local config=serde.decode("json",bank.config)
 assert(config.k==name and bank.surface and bank.skin)
 for key,pair in config.clips do
  assert(pair[2]>0 and pair[1] and #bank[key]>16)
  count+=1
 end
end
assert(count==2000)
print("Verified in Lune",host.Name,"with",#names,"new builds and",count,"clips")

