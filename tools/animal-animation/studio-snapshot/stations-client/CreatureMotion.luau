local shared=game.ReplicatedStorage.Shared
local cfg=require(shared.StationConfig)
local rules=require(shared.StationRules)
local active={} local forms={}
for _,list in {cfg.EGGS,cfg.SECRET_EGGS,{cfg.STARTER_EGG}} do
 for _,egg in list do
  for _,v in egg.odds do if v.bp>0 then active[rules.assetOf(v.id,nil)]=v.id forms[rules.assetOf(v.id,nil)]={v.id} end end
  for _,v in egg.rare do if v.ppm>0 then active[rules.assetOf(v.s,v.v)]=v.s forms[rules.assetOf(v.s,v.v)]={v.s,v.v} end end
 end
end
local Studio=require(script.Parent.CreatureStudio)

local presence=require(script.Parent:WaitForChild("AnimalPresence"))
local P=require(shared.PowerFlipbooks)
local impact={}
for asset,v in forms do
 local beats={}
 for i=1,3 do
  local book=P.of(v[1],v[2],i)
  local stage=book and P.STAGES[book.stage]
  if stage then beats[stage.clip]=stage.own or book.impact/book.fps end
 end
 impact[asset]=beats
end
local cache=setmetatable({},{__mode="k"})
local function build(m,bones)
 local pose,unit,stride=Studio.build(m,true)
 local root=bones.root.bone
 local rootCF=m.PrimaryPart.CFrame:ToObjectSpace(root.Parent.CFrame)*root.CFrame
 local links={}
 for name,v in bones do
  local b=v.bone
  if b.Parent:IsA("Bone") then table.insert(links,{b=b,inv=b.CFrame:Inverse(),p=b.Parent.Name,name=name,last=b.Transform}) end
 end
 return {root=rootCF,pose=pose,links=links,unit=unit,stride=stride,phase=0,base=m.PrimaryPart}
end
return function(m,bones,anim,t,clock,dt,staged,speedHit)
 local a=m:GetAttribute("Asset")
 if not active[a] or not bones or m:GetAttribute("Species")~=active[a] then return false end
 local barn=m:GetAttribute("BarnRoamer")

 local key=if barn and anim=="idle" then m:GetAttribute("BarnActivity") or "Watch" else anim
 if key=="Roam" then key="walk" end
 if key=="walk" or key=="run" then key=m:GetAttribute("Gait") or (if anim=="run" then "Run" else "walk") end
 local prior=cache[m]
 if prior and prior.claws and anim~="attack" then for _,v in prior.claws do v.Enabled=false end end
 if staged or anim=="magic" or anim=="sleep" then
  if prior and prior.base==m.PrimaryPart and prior.named==bones then
   -- Enter the baked clip from the actual last visible frame. Remember its final
   -- pose for the transition back to locomotion after the cast finishes.
   if prior.key then
    for _,link in prior.links do link.from=link.last end
    prior.key=nil prior.fade=0
   end
   prior.fade=math.min(1,prior.fade+dt/.105)
   local u=prior.fade*prior.fade*(3-2*prior.fade)
   for _,link in prior.links do
    if u<1 then link.b.Transform=link.from:Lerp(link.b.Transform,u) end
    link.last=link.b.Transform
   end
  end
  presence.step(m,anim,t,dt,nil,m:GetAttribute("AnimAt"),impact[a][anim])
  return false
 end
 if not barn and not table.find({"idle","walk","run","hit","win","attack","die"},anim) then return false end
 if not barn and anim=="idle" and not m:GetAttribute("AnimalId") then return false end
 if (workspace.CurrentCamera.CFrame.Position-m.PrimaryPart.Position).Magnitude>235 then return false end
 local r=cache[m]
 if not r or r.base~=m.PrimaryPart or r.named~=bones then
  local ok,value=pcall(build,m,bones)
  if not ok then warn(value) return false end
  r=value r.named=bones cache[m]=r
 end
 if key=="attack" and (active[a]=="lion" or active[a]=="cheetah" or active[a]=="meerkat") and not r.claws then
  r.claws={}
  for i=-1,1 do
   local tr=Instance.new("Trail") tr.Name="StrikeTrace" tr.Enabled=false tr.FaceCamera=true tr.Lifetime=.105 tr.LightEmission=.77
   tr.Transparency=NumberSequence.new(.19,1) tr.Color=ColorSequence.new(Color3.fromRGB(255,246,192),Color3.fromRGB(245,157,75))
   tr.Attachment0=Instance.new("Attachment",r.base) tr.Attachment1=Instance.new("Attachment",r.base) tr.Parent=r.base
   table.insert(r.claws,tr)
  end
 end
 local walking=key=="walk" or key=="Run" or key=="Sprint"
 local speed=2.63*(m:GetAttribute("Scale") or 1)*(m:GetAttribute("Stride") or 1)
 if walking then
  local stride=if key=="Sprint" then .38/1.32 elseif key=="Run" then .48/1.16 else .62
  r.phase=(r.phase+dt*speed*stride/(r.unit*r.stride))%1
 end
 if key=="hit" and speedHit then key="Heavy" end
 local _,world=r.pose(key,if key=="idle" then clock+(m:GetAttribute("AnimalId") or 0)*.537 else t,anim,r.phase)
 if r.key~=key then
  r.key=key r.fade=0
  for _,l in r.links do l.from=l.last end
 end
 r.fade=math.min(1,r.fade+dt/(if key=="hit" or key=="attack" then .065 elseif walking then .17 else .28))
 local blend=r.fade*r.fade*(3-2*r.fade)
 for _,l in r.links do
  local parent=world[l.p]
  if l.p=="root" then parent=r.root end
  if world[l.name] and parent then
   local goal=l.inv*parent:ToObjectSpace(world[l.name])
   l.b.Transform=if blend==1 then goal else l.from:Lerp(goal,blend)
   l.last=l.b.Transform
  end
 end
 if r.claws then
  for i,v in r.claws do
   local enabled=key=="attack" and t>.25 and t<.57
   if enabled then
    local hand=(bones.foot_fr or bones.leg_fr).bone.TransformedWorldCFrame.Position
    local tip=hand+Vector3.yAxis*(i-2)*r.unit*.2+r.base.CFrame.LookVector*r.unit*.4
    v.Attachment0.WorldPosition=tip v.Attachment1.WorldPosition=tip+Vector3.yAxis*r.unit*.08
   end
   v.Enabled=enabled
  end
 end
 presence.step(m,if anim=="hit" then "hit" else key,t,dt,r.phase,m:GetAttribute("AnimAt"))
 return true,r.phase
end
