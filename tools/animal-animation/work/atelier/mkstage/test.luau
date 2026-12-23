local fs=require("@lune/fs")
local roblox=require("@lune/roblox")
local serde=require("@lune/serde")
local luau=require("@lune/luau")
local process=require("@lune/process")
local root=roblox.deserializePlace(fs.readFile(process.args[1] or "test.rbxlx"))
local gui=root.StarterGui.MeerkatReview
local study=gui.Review
assert(gui:IsA("ScreenGui") and study:IsA("LocalScript"))
for _,obj in {study,study.Carve,root.ServerScriptService.StudioOnly} do
 assert(luau.compile(obj.Source))
 print("Compiled",obj.Name)
end
local chunks={}
local folder=study.Bank
for i=1,#folder:GetChildren() do
 chunks[i]=folder[tostring(i)].Value
 assert(#chunks[i]<=95000)
end
local pack=serde.decode("json",table.concat(chunks))
local ref=serde.decode("json",pack.config)
assert(#pack.takes==50)
for i,bank in {pack,pack.B} do
 local cfg=if i==1 then ref else bank.config
 assert(cfg.k=="meerkat" and bank.surface and bank.skin)
 for _,take in pack.takes do
  assert(type(bank[take])=="string" and #bank[take]>16 and cfg.clips[take][2]==ref.clips[take][2])
 end
 print("Verified model",i,#cfg.names,"joints",#pack.takes,"clips")
end
