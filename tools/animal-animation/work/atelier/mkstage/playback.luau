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

local r=roblox
local function obj()
 local event={Connect=function(e,cb) e.fire=cb end}
 return {Activated=event,Destroy=function()end,SetAttribute=function(self,n,t)self[n]=t end,GetAttribute=function(self,n)return self[n] end}
end
local created={}
local function spawnObj()
 local t=obj()
 table.insert(created,t)
 return t
end
local function element(name)
 for _,x in created do if x.Name==name then return x end end
 error("Not found "..name)
end
local cam={ViewportSize=r.Vector2.new(1680,770)}
local calls={}
local function event(n)
 return {Connect=function(_,f) calls[n]=f end}
end
local input={InputBegan=event("input"),InputChanged=event("move"),InputEnded=event("stop"),GetFocusedTextBox=function() return nil end}
local run={IsStudio=function()return true end,BindToRenderStep=function(_,k,p,f) calls.frame=f end}
local http={JSONDecode=function(_,s)return serde.decode("json",s)end}
local lut={}
local chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
for i=1,64 do lut[string.byte(chars,i)]=i-1 end
lut[61]=0
local function b64(_,source)
 local l=buffer.len(source)
 local n=l*3/4-(buffer.readu8(source,l-1)==61 and 1 or 0)-(buffer.readu8(source,l-2)==61 and 1 or 0)
 local raw=buffer.create(n+4)
 for i=0,l-1,4 do
  local a,b,c,d=lut[buffer.readu8(source,i)],lut[buffer.readu8(source,i+1)],lut[buffer.readu8(source,i+2)],lut[buffer.readu8(source,i+3)]
  buffer.writeu32(raw,i*3/4,bit32.byteswap(a*262144+b*4096+c*64+d)*1/256)
 end
 return buffer.fromstring(string.sub(buffer.tostring(raw),1,n))
end
local function inflate(_,data)
 return buffer.fromstring(serde.decompress("zstd",buffer.tostring(data)))
end
local services={RunService=run,EncodingService={Base64Decode=b64,DecompressBuffer=inflate},HttpService=http,Lighting={},UserInputService=input}
local folders={GetChildren=function()return chunks end,WaitForChild=function(_,k)return {Value=chunks[tonumber(k)]} end}
local interface=obj()
local controller={Parent=interface,WaitForChild=function(_,k)return folders end}
local function create(k,cfg,skin,surf)
 local n=buffer.readu32(surf,0)
 assert(n*8==buffer.len(skin))
 local m=obj();m.PrimaryPart={} m.PaintedPoints=n
 m.PivotTo=function(self,cf)self.CFrame=cf end
 local bones={}
 local pts={}
 local pos={}
 for i,name in cfg.names do
  pos[name]=r.Vector3.new(table.unpack(cfg.pivots[i]))
  bones[name]={CFrame=r.CFrame.new(pos[name]-(pos[cfg.parents[name]] or r.Vector3.new(table.unpack(cfg.center))))}
 end
 for i=1,n do pts[i]=i end
 local em={SetPosition=function(_,i,v) assert(i and i<=n) end}
 return m,bones,nil,em,pts
end
local env={game={GetService=function(_,k)return services[k] end},script=controller,workspace={CurrentCamera=cam},Instance={new=spawnObj},require=function()return {create=create}end}
for _,k in {"CFrame","Vector2","Vector3","Enum","Color3","UDim","UDim2"} do env[k]=r[k] end
local code=luau.load(study.Source,{environment=env,injectGlobals=true})
code()
assert(interface.Ready)
local function button(n)
 element(n).Activated.fire()
 calls.frame(.02)
end
local function key(k)
 calls.input({KeyCode=r.Enum.KeyCode[k]},false)
 calls.frame(.02)
end
calls.frame(.02)
for _,size in {{1680,770},{740,604},{420,307},{1080,518}} do
 cam.ViewportSize=r.Vector2.new(table.unpack(size))
 for _,name in {"Hands","View","Bind","Hands","View","Bind","Rate","Rate","Rate","Play","Play"} do button(name) end
 for i=1,7 do button("Go"..i) end
 for _,k in {"One","Two","Three","Comma","Period","Space","Right","Left","B","H","T","B","H","T"} do key(k) end
end
local seen={}
button("Hands")
for i=1,50 do
 button("Next")
 seen[interface.Action]=true
 for j=1,15 do calls.frame(.03) end
end
for i,k in pack.takes do assert(seen[k],k) end
print("Mock playback passed 50 take selections, keyboard shortcuts, four layouts, hand/solo/bind toggles.")
