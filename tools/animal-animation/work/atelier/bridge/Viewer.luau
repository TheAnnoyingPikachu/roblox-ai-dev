-- Local review only. Every clip is baked in local display space, at 24 Hz.
local Run=game:GetService("RunService")
local Http=game:GetService("HttpService")
local Codec=game:GetService("EncodingService")
local pl=game.Players.LocalPlayer
local lib=pl.PlayerScripts:WaitForChild("StationsClient")
local hub=require(lib.AnimationHub)
local current=require(lib.CreatureStudio)
local Coat=require(script.Parent.Coat)
local Panel=require(script.Parent.Panel)
local V,C,A,rgb=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local Viewer={}
local stamp="AtelierReviewCamera"
local tracks={
 {"walk","Trot","Accel","Run","Sprint","Brake","Stop","Left","Right","Jump","Land","Reverse"},
 {"Alert","Watch","Sniff","Habit","Drink","Eat","Chew","Stretch","Groom","Rest","Lie","Sleep","Wake","LieCurl","SleepCurl","Rise"},
 {"Battle","attack","Claw","Heavy","Guard","hit","RecoilR","pounce","flare","sunfall","magic","win"}
}
local loops={walk=true,Run=true,Trot=true,Sprint=true,Reverse=true,idle=true,Sleep=true,SleepCurl=true}
local nextTake={Lie="Sleep",LieCurl="SleepCurl",Wake="idle",Rise="idle",Jump="Land",Land="idle",Accel="Run",Brake="Stop"}
local hold={Left=true,Right=true,Sharp=true,Turn=true,die=true,Knockout=true}
local refs={Trot="walk",Accel="Run",Brake="Stop",Left="Turn",Right="Turn",Sharp="Turn",Jump="idle",Land="idle",Reverse="walk",Alert="idle",Drowsy="idle",LieCurl="Lie",SleepCurl="Sleep",Rise="Wake",Scratch="Groom",Chew="Eat",Sip="Drink",Yawn="idle",Shake="idle",Sniff="idle",Battle="idle",Claw="attack",Guard="idle",RecoilR="hit"}
local function inflate(s)
 return Codec:DecompressBuffer(Codec:Base64Decode(buffer.fromstring(s)),Enum.CompressionAlgorithm.Zstd)
end
local function decode(s,config)
 local data=inflate(s)
 local n=buffer.len(data)/(14*#config.names)
 assert(n>1 and n%1==0,"Invalid clip")
 local rows=table.create(n)
 for j=1,n do rows[j]={} end
 local c={}
 local stride=n*2
 for i,name in config.names do
  local offset=(i-1)*stride*7
  for l=1,7 do c[l]=0 end
  for j=1,n do
   for l=1,7 do
    c[l]=(c[l]+buffer.readi16(data,offset+(j-1)*2+(l-1)*stride)+32768)%65536-32768
   end
   local a=config.precision
   rows[j][name]=C(c[1]/a,c[2]/a,c[3]/a,c[5]/30000,c[6]/30000,c[7]/30000,c[4]/30000)
  end
 end
 return rows
end
local finish
function Viewer.close() if finish then finish() end end
function Viewer.open(ui,k,initial)
 assert(pl:GetAttribute("Admin")==true and Run:IsStudio())
 Viewer.close()
 local data=ui.Fetch:InvokeServer(k)
 assert(data,"No review data for "..k)
 local store=Http:JSONDecode(data)
 local cf=Http:JSONDecode(store.config)
 assert(cf.k==k)
 local clips=cf.clips
 local boss=k=="hydra"
 local asset=if boss then "boss_hydra_forge" else "creature_"..k.."_forge"
 local portraits=assert(game.ReplicatedStorage:WaitForChild("Portraits",12),"Portraits unavailable")
 local template=assert(portraits:WaitForChild(asset,12),"Missing portrait "..asset)
 local old=assert(template:Clone())
 if old:IsA("MeshPart") then
  local only=old
  old=Instance.new("Model")
  only.Parent=old
  old.PrimaryPart=only
 end
 local src=assert(old:FindFirstChildWhichIsA("MeshPart",true),"No mesh in "..asset)
 if boss then
  for _,item in old:GetDescendants() do
   if item:IsA("MeshPart") and item.Size.Magnitude>src.Size.Magnitude then src=item end
   if item:IsA("BasePart") then item.Anchored=true end
   if item:IsA("LuaSourceContainer") or item:IsA("Animator") then item:Destroy() end
  end
  cf.texture=src.TextureID
 end
 local model,bones,release=Coat.create(k,cf,inflate(store.skin),inflate(store.surface),if boss then src else nil)
 local pg=pl.PlayerGui
 local hidden={}
 local stage=Instance.new("Folder") stage.Name="AtelierMotionStage" stage.Parent=workspace
 model.Name="Study" model.Parent=stage
 local cam=workspace.CurrentCamera
 local last={cam.CameraType,cam.CFrame,cam.Focus,cam.FieldOfView}
 local panel
 local api={}
 local key,clock,paused,speed,mode,showRig,angle,zoom,slope,ground
 clock,paused,speed,mode,showRig,angle,zoom,slope,ground=0,false,1,2,false,-55,1,false,false
 finish=function()
  finish=nil Viewer.api=nil
  Run:UnbindFromRenderStep(stamp)
  if panel then panel:destroy() end
  release() stage:Destroy()
  if cam.Parent then cam.CameraType=last[1] cam.CFrame=last[2] cam.Focus=last[3] cam.FieldOfView=last[4] end
  for g in hidden do if g.Parent then g.Enabled=true end end
  ui:SetAttribute("Study",nil) ui:SetAttribute("Clip",nil)
 end
 old.Name="Original" old.Parent=stage
 old:ScaleTo(old:GetScale()*cf.size[3]/src.Size.Z)
 old:SetAttribute("Asset",asset) old:SetAttribute("Species",k:match("^[^_]+")) old:SetAttribute("AnimalId",1)
 for _,b in old:GetDescendants() do if b:IsA("BasePart") then b.CanCollide=false b.CanTouch=false b.CanQuery=false end end
 local drive
 if not boss and src:FindFirstChild("root") then drive=current.build(old) end
 cf.static=not drive
 cf.roster=Http:JSONDecode(script.Parent.Roster.Value)
 local height=cf.size[2] local span=math.max(table.unpack(cf.size))
 local center=V(0,3370,0)
 local up=Vector3.yAxis
 local basis,links={},{}
 for _,n in cf.names do
  basis[n]=bones[n].CFrame
 end
 local function part(name,col,shape)
  local p=Instance.new("Part") p.Name=name p.Color=col p.Anchored=true p.CanTouch=false p.CanCollide=false p.CanQuery=false
  p.CastShadow=false p.Material=Enum.Material.SmoothPlastic p.Shape=shape or Enum.PartType.Block p.Parent=stage return p
 end
 local pads={}
 for i=1,2 do
  local color=if i==1 then rgb(108,203,208) else rgb(248,171,83)
  local bottom=part("Edge",color,Enum.PartType.Cylinder)
  local top=part("Top",rgb(81,108,113),Enum.PartType.Cylinder)
  for _,p in {top,bottom} do p.Size=V(.022,1.43,1.43)*span end
  pads[i]={top,bottom}
 end
 local wall=part("Cyclorama",rgb(25,53,64))
 wall.Size=V(440,290,1)
 local dish=part("Basin",rgb(124,92,65),Enum.PartType.Cylinder)
 local water=part("Surface",rgb(97,193,219),Enum.PartType.Cylinder)
 local path={}
 local function poseLinks(root,q)
  if showRig and #links==0 then
   for n,p in cf.parents do
    local s=part(n,if n:find("_") then rgb(95,226,218) else rgb(255,185,79))
    s.Material=Enum.Material.Neon
    table.insert(links,{s,n,p})
   end
  end
  model.PrimaryPart.LocalTransparencyModifier=if showRig then .74 else 0
  for _,rec in links do
   local s=rec[1]
   s.Transparency=if showRig then 0 else 1
   if showRig then
    local a,b=root*q[rec[2]].Position,root*q[rec[3]].Position
    local d=(a-b).Magnitude
    if d<.005 then s.Transparency=1 else
     s.Size=V(.008*span,.008*span,d)
     s.CFrame=CFrame.lookAt((a+b)*.5,a,if math.abs((a-b).Unit.Y)>.99 then Vector3.xAxis else up)
    end
   end
  end
 end
 local saved,pose,takes={}, {}, {}
 local index,serial,queue,rows,blend,bowl
 local dist=0
 local function pick(n,startAt)
  if not clips[n] then return end
  for name,val in pose do saved[name]=val end
  if not takes[n] then takes[n]=decode(store[n],cf) end
  rows=takes[n] key=n clock=startAt or 0 blend=if next(pose) then 0 else 1
  ui:SetAttribute("Clip",key)
  bowl=nil
  if key=="Drink" or key=="Eat" or key=="Sip" then
   local partName=if bones.trunk4 then "trunk4" else "Jaw"
   local min
   for _,row in rows do
    local pt=row[partName].Position
    if not min or pt.Y<min.Y then min=pt end
   end
   bowl=V(min.X,math.max(.033*span,min.Y-.069*height),min.Z-.062*span)
  end
 end
 api.play=function(n,t) queue=nil paused=false pick(n,t) end
 api.pause=function()
  if paused and clock>=clips[key][2] then clock=0 blend=1 end
  paused=not paused
 end
 api.scrub=function(t) clock=math.clamp(t,0,clips[key][2]) paused=true blend=1 end
 api.mode=function(v) mode=v end
 api.speed=function(v) speed=v end
 api.angle=function(v) angle=v end
 api.zoom=function(v) zoom=v end
 api.slope=function(v) slope=v end
 api.ground=function(v) ground=v if v and not cf.speeds[key] then api.play("walk") end end
 api.skeleton=function(v) showRig=v end
 api.sequence=function(i)
  queue=tracks[i] index=1
  if queue then paused=false pick(queue[1]) end
 end
 api.close=Viewer.close
 api.animal=function(id) if id~=k then ui.Preview:Fire("open",id,key) end end
 api.hub=function() Viewer.close() hub.open() if drive and hub.choose then hub.choose(asset) end end
 panel=Panel.new(ui,cf,api)
 pick(if clips[initial] then initial else "idle")
 local function hide(g)
  if g:IsA("ScreenGui") and g.Enabled and (g.Name:match("^Stations") or g.Name=="BuildStamp" or g.Name=="IntroSpot" or g.Name=="IntroRing" or g.Name=="AnimationHub") then
   hidden[g]=true g.Enabled=false
  end
 end
 for _,g in pg:GetChildren() do hide(g) end
 ui:SetAttribute("Study",k) Viewer.api=api
 cam.CameraType=Enum.CameraType.Scriptable
 local previousView
 local function step(dt)
  if workspace.CurrentCamera~=cam or not ui.Parent or not pl:GetAttribute("Admin") then Viewer.close() return end
  for g in hidden do if g.Parent and g.Enabled then g.Enabled=false end end
  local ds=if paused then 0 else math.min(dt,.1)*speed
  local length=clips[key][2]
  clock+=ds
  if not paused and clock>=length then
   local extra=clock-length
   if queue then
    index+=1
    if index>#queue then queue=nil panel:sequenceEnded() pick("idle",extra) else pick(queue[index],extra) end
   elseif loops[key] then clock=extra
   elseif hold[key] then paused=true clock=length
   elseif nextTake[key] then pick(nextTake[key],extra)
   else pick(key,extra) end
   length=clips[key][2]
  end
  local x=math.clamp(clock/length,0,1)*(#rows-1)
  local j=math.min(math.floor(x)+1,#rows-1)
  local u=x-j+1
  local smooth=blend*blend*(3-2*blend)
  for _,n in cf.names do
   local target=rows[j][n]:Lerp(rows[j+1][n],u)
   pose[n]=if blend<1 and saved[n] then saved[n]:Lerp(target,smooth) else target
  end
  blend=math.min(1,blend+dt/(if key=="hit" or key=="RecoilR" then .075 elseif key=="attack" then .14 else .295))
  -- Maintain fixed segment lengths even during interrupted poses.
  for _,d in {"fl","fr","bl","br"} do
   local leg="leg_"..d
   local paw="foot_"..d
   if not pose[paw] then continue end
   local hinge=(if d:sub(1,1)=="f" then "Wrist_" else "Hock_")..d
   local chain={leg,"lower_"..d,hinge,paw,"Toe_"..d}
   local foot=pose[paw]
   if pose[chain[5]] then pose[chain[5]]=C(foot*basis[chain[5]].Position)*pose[chain[5]].Rotation end
   for z=3,1,-1 do
    local n,child=chain[z],chain[z+1]
    local ray=basis[child].Position
    local delta=pose[child].Position-pose[n].Position
    local q=pose[n].Rotation
    if delta.Magnitude>.0001 and ray.Magnitude>.0001 then
     local corrected=CFrame.fromRotationBetweenVectors(q:VectorToWorldSpace(ray.Unit),delta.Unit)*q
     pose[n]=C(pose[child].Position-corrected:VectorToWorldSpace(ray))*corrected
    end
   end
  end
  local vp=cam.ViewportSize
  local aspect=vp.X/math.max(1,vp.Y)
  local target=math.max(1.29*span,1.88*height,(if mode==1 then 3.38 else 1.72)*span/aspect)*zoom
  if cf.markers[key] or key=="Jump" or key=="Land" then target*=1.16 end
  local h=previousView and previousView+(target-previousView)*(1-math.exp(-dt*10)) or target
  previousView=h
  local aim=center+V(0,height*.51-h*.056,0)
  local theta=math.rad(angle)
  local look=V(math.sin(theta),.155,-math.cos(theta)).Unit
  local view=CFrame.lookAt(aim+look*(h/((2*math.tan(math.rad(6))))),aim)
  cam.CameraType=Enum.CameraType.Scriptable cam.FieldOfView=12 cam.CFrame=view cam.Focus=C(aim)
  wall.CFrame=C(center-look*(span*3))*A(0,-theta,0)
  local middle=C()
  for i,m in {old,model} do
   local shown=(mode==1 or (i==2 and mode==2) or (i==1 and mode==3))
   local r=C(center+view.RightVector*(if mode==1 then (2*i-3)*.81*span else 0)+V(0,if shown then 0 else -345,0))*A(if slope then .12 else 0,0,0)
   if i==2 then middle=r end
   m:PivotTo(r)
   for ix,disk in pads[i] do disk.CFrame=r*C(0,-span*(.011+(ix-1)*.017),0)*A(0,0,math.pi*.5) end
  end
  if mode~=2 and drive then
   local ref=refs[key] or key
   old:SetAttribute("BarnActivity",ref)
   old:SetAttribute("PreviewWalk",ref=="walk" or ref=="Run" or ref=="Sprint")
   drive(ref,clock,ref)
  end
  -- A moving, graded strip compares ground speed to stance speed.
  local active=ground and cf.speeds[key]~=nil
  if active then
   dist+=ds*cf.speeds[key]
   for i=1,21 do
    if not path[i] then
     local strip=part("Track",rgb(71,125,111)) strip.Size=V(span*.76,.007*height,span*.065)
     path[i]=strip
    end
    local at=i-11-math.floor(dist/(span*.065))
    path[i].CFrame=middle*C(0,-.002*height,dist+at*span*.065)
    path[i].Color=if at%4==0 then rgb(101,155,133) else rgb(71,125,111)
    path[i].Transparency=0
   end
  else for _,s in path do s.Transparency=1 end end
  for _,n in cf.names do
   local p=cf.parents[n]
   bones[n].Transform=basis[n]:Inverse()*(pose[p] or C(V(table.unpack(cf.center)))):ToObjectSpace(pose[n])
  end
  dish.Transparency=if bowl then 0 else 1
  water.Transparency=if bowl then .08 else 1
  if bowl then
   dish.Size=V(bowl.Y,span*.206,span*.206)
   dish.CFrame=middle*C(bowl-up*(bowl.Y*.5))*A(0,0,math.pi*.5)
   water.Size=V(.004*height,span*.191,span*.191)
   water.Color=if key=="Eat" then rgb(150,179,72) else rgb(90,188,217)
   water.CFrame=middle*C(bowl)*A(0,0,math.pi*.5)
  end
  poseLinks(middle,pose)
  panel:step(key,clock,length,paused)
 end
 Run:BindToRenderStep(stamp,Enum.RenderPriority.Camera.Value+26,function(dt)
  local ok,msg=pcall(step,dt)
  if not ok then Viewer.close() warn("Review failed",k,msg) end
 end)
end
return Viewer
