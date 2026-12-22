-- Local presentation only. No changes to routes, damage or the server clock.
local FX={}
local player=game.Players.LocalPlayer
local input=game:GetService("UserInputService")
local run=game:GetService("RunService")
local tween=game:GetService("TweenService")
local debris=game:GetService("Debris")
local audio=require(script.Parent:WaitForChild("AnimalFoley"))
local signatures=require(script.Parent:WaitForChild("AnimalSignatures"))
local legacy=require(script.Parent:WaitForChild("VariantAura"))
local V,C,A,color=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromHex
local Y=Vector3.yAxis
local rng=Random.new()
local folder=Instance.new("Folder")
folder.Name="LocalAnimalEffects" folder.Parent=workspace
local actors={}
local levels={"Low","Medium","High"}
local default=if input.TouchEnabled then 1 else 3
local budget={{68,10,3,14,24},{110,19,7,26,48},{155,30,13,44,84}}
local tokens=12
local last=os.clock()
local maxTier=3
local admits=0
local frames=0
local elapsed=0
local function quality()
 local q=player:GetAttribute("AnimalFXQuality")
 return if q==1 or q==2 or q==3 then q else default
end
function FX.label() return levels[quality()] end
function FX.cycle()
 player:SetAttribute("AnimalFXQuality",quality()%3+1)
 return FX.label()
end
local function spend(n)
 local now=os.clock()
 local cap=budget[math.min(quality(),maxTier)][4]
 tokens=math.min(cap,tokens+math.min(now-last,.5)*cap)
 last=now
 if tokens<n then return false end
 tokens-=n return true
end
local function part(name,cf,size,tint)
 local p=Instance.new("Part")
 p.Name=name p.Size=size p.CFrame=cf p.Color=tint
 p.CanQuery=false p.CanTouch=false p.CanCollide=false p.Anchored=true p.CastShadow=false
 p.Material=Enum.Material.SmoothPlastic p.Parent=folder
 return p
end
local function fade(p,d,goal)
 tween:Create(p,TweenInfo.new(d,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),goal):Play()
 debris:AddItem(p,d+.06)
end
local function puff(pos,tint,radius,n,kind,dir)
 local vapor=kind=="Breath"
 local spark=kind=="Impact"
 local splash=kind=="Splash"
 local fx=part(kind,CFrame.lookAt(pos,pos+dir),V(.06,.06,.06),tint) fx.Transparency=1
 local em=Instance.new("ParticleEmitter")
 em.Name=kind em.Rate=0 em.Enabled=false
 em.Texture=if spark or splash then "rbxasset://textures/particles/sparkles_main.dds" else "rbxasset://textures/particles/smoke_main.dds"
 em.Color=ColorSequence.new(tint,if spark or vapor then Color3.new(1,1,1) else tint)
 em.LightEmission=if spark then .95 elseif splash then .48 else .08
 em.EmissionDirection=Enum.NormalId.Front
 local sp=if vapor then 1.45 elseif spark then 9 elseif splash then 6.7 else 1.6
 em.Speed=NumberRange.new(sp*radius*.44,sp*radius)
 em.Lifetime=if spark then NumberRange.new(.15,.32) elseif splash then NumberRange.new(.23,.46) else NumberRange.new(.32,if vapor then .9 else .64)
 local cone=if vapor then 24 elseif spark then 134 elseif splash then 58 else 79
 em.SpreadAngle=Vector2.new(cone,cone)
 em.Drag=if splash then 0 else 2.6
 em.Acceleration=Y*radius*(if splash then -24 elseif vapor then .95 elseif spark then -9 else 1.1)
 em.Rotation=NumberRange.new(-150,150) em.RotSpeed=NumberRange.new(-60,60)
 em.Size=if spark or splash then NumberSequence.new(radius*(if splash then .43 else .67),.02) else NumberSequence.new(.38*radius,2.3*radius)
 em.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,if spark then .02 else .68),NumberSequenceKeypoint.new(.18,if spark or splash then .1 elseif vapor then .61 else .46),NumberSequenceKeypoint.new(1,1)})
 em.Parent=fx em:Emit(n) debris:AddItem(fx,em.Lifetime.Max+.08)
end
local function ripple(pos,r,q)
 -- Horizontal elliptical rings use an image on a single part for a clear centre.
 local p=part("Ripple",C(pos+Y*.052),V(.5,.025,.5),color("cefbff"))
 p.Transparency=1
 local surf=Instance.new("SurfaceGui") surf.Face=Enum.NormalId.Top surf.LightInfluence=.15 surf.CanvasSize=Vector2.new(96,96) surf.Parent=p
 local circle=Instance.new("Frame") circle.AnchorPoint=Vector2.new(.5,.5) circle.Position=UDim2.fromScale(.5,.5) circle.Size=UDim2.fromScale(.88,.88) circle.BackgroundTransparency=1 circle.Parent=surf
 local round=Instance.new("UICorner") round.CornerRadius=UDim.new(.5,0) round.Parent=circle
 local stroke=Instance.new("UIStroke") stroke.Color=color("d0fbff") stroke.Thickness=if q==1 then 4 else 2.8 stroke.Transparency=.14 stroke.Parent=circle
 local life=.72
 tween:Create(stroke,TweenInfo.new(life),{Transparency=1}):Play()
 fade(p,life,{Size=V(r*3,.025,r*3)})
end
local function splash(pos,r,q)
 ripple(pos,r,q)
 puff(pos,color("92e9ff"),r,4+q*3,"Splash",Y)
 for i=1,q*2 do
  local theta=i*2.4 local high=r*rng:NextNumber(.42,1.2)
  local offset=V(math.cos(theta),0,math.sin(theta))*r
  local p=part("Droplet",C(pos),V(.1,.21,.1)*r,color("b1edff"))
  p.Shape=Enum.PartType.Ball p.Transparency=.15
  tween:Create(p,TweenInfo.new(.16,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{Position=pos+Y*high+offset*.48}):Play()
  task.delay(.16,function() if p.Parent then fade(p,.2,{Position=pos+offset,Transparency=1}) end end)
 end
end
-- Non-queryable scenery is indexed in 8 stud cells. Only bend nearby blades.
local cells={} local sways={} local grassRoot local bladeCells={}
local function index(p)
 if p.Name~="Blade" or not p:IsA("BasePart") then return end
 local k=math.floor(p.Position.X/8)*100000+math.floor(p.Position.Z/8)
 local list=cells[k] or {} cells[k]=list table.insert(list,p) bladeCells[p]=k
end
local function watch(group)
 if group.Name~="SavannahLife" or grassRoot==group then return end
 grassRoot=group table.clear(cells) table.clear(bladeCells)
 for _,v in group:GetDescendants() do index(v) end
 group.DescendantAdded:Connect(index)
 group.DescendantRemoving:Connect(function(v)
  local k=bladeCells[v]
  if not k then return end
  bladeCells[v]=nil
  local list=cells[k]
  local i=list and table.find(list,v)
  if i then table.remove(list,i) if #list==0 then cells[k]=nil end end
 end)
 group.Destroying:Once(function() if grassRoot==group then table.clear(cells) table.clear(bladeCells) grassRoot=nil end end)
end
workspace.ChildAdded:Connect(watch)
local scenery=workspace:FindFirstChild("SavannahLife") if scenery then watch(scenery) end
local function grass(pos,r,q,forward,onGrass)
 local count=0 local x=math.floor(pos.X/8) local z=math.floor(pos.Z/8)
 for i=x-1,x+1 do for j=z-1,z+1 do
  local list=cells[i*100000+j]
  if list then for _,v in list do
   if v.Parent and not sways[v] and (v.Position-pos).Magnitude<r*1.9+.85 then
    count+=1 sways[v]=true
    local cf=v.CFrame local y=v.Size.Y*.46
    local bend=CFrame.fromAxisAngle(Y:Cross(forward).Unit,.36)
    local goal=C(cf.Position-cf.UpVector*y)*bend*cf.Rotation*C(0,y,0)
    tween:Create(v,TweenInfo.new(.14,Enum.EasingStyle.Sine,Enum.EasingDirection.Out,0,true),{CFrame=goal}):Play()
    task.delay(.31,function() if v.Parent then v.CFrame=cf end sways[v]=nil end)
    if count>=q*3 then return end
   end
  end end
 end end
 if count==0 and not onGrass then return end
 -- Grass terrain without explicit blades can still kick up cuttings.
 for i=1,q do
  local offset=V(rng:NextNumber(-.5,.5),.24,-.12)*r
  local p=part("GrassFlick",C(pos+offset*.2)*A(.12,i,1),V(.065,.35,.045)*r,if i%2==1 then color("b7cd60") else color("72a34a"))
  fade(p,.31,{CFrame=C(pos+offset-forward*r*.3+Y*r*.28)*A(1,i,2.5),Transparency=1})
 end
end
local cold={[Enum.Material.Snow]=true,[Enum.Material.Ice]=true,[Enum.Material.Glacier]=true}
local function sample(a,where)
 if a.surface then return a.surface,V(where.X,a.floor,where.Z) end
 local hit=workspace:Raycast(where+Y*math.clamp(a.h*.26,1.4,5),-Y*math.clamp(a.h*.64,3.6,15),a.params)
 if not hit then return nil,where end
 local mat,p=hit.Material,hit.Instance
 if mat==Enum.Material.Water or p:GetAttribute("ShallowWater")==true or (mat==Enum.Material.Glass and p:IsA("Part") and p.Shape==Enum.PartType.Cylinder and p.Size.X<.35 and p.Size.Z>=8) then return "Water",hit.Position end
 if cold[mat] or p:GetAttribute("Cold")==true then return "Snow",hit.Position end
 if mat==Enum.Material.Grass or mat==Enum.Material.LeafyGrass then return "Grass",hit.Position end
 return "Dust",hit.Position
end
local function sound(a,event,pos)
 audio.emit(a.model,a.asset,a.species,event,pos,a.q)
end
local function touch(a,foot,fast,land)
 local r=a.size*(if land then 1.48 elseif fast then 1.09 else .74)
 local kind,pos=sample(a,foot)
 if not kind or math.abs(foot.Y-pos.Y)>a.h*.27+.72 then return end
 if kind=="Water" then
  if fast or land then splash(pos,r,a.q) else ripple(pos,r,a.q) end
  sound(a,"Splash",pos)
 else
  if kind=="Grass" or (not a.preview and kind=="Dust") then
   grass(pos,r,a.q,a.base.CFrame.LookVector,kind=="Grass")
  end
  puff(pos+Y*.055,if kind=="Snow" then color("e7faff") elseif kind=="Grass" then color("c3b888") else color("dfbd8c"),r*.72,if land then 4+3*a.q elseif fast then 2+2*a.q else a.q+1,if land then "Land" else "Dust",Y)
  sound(a,if land then "Land" elseif fast then "Run" else "Step",pos)
 end
end
local function clear(m)
 local a=actors[m] if not a then return end
 actors[m]=nil
 if a.sig then a.sig:destroy() elseif a.model.Parent then legacy(a.model,0,C(0,-100000,0),0) end
 if a.conn then a.conn:Disconnect() end
end
FX.release=clear
local function acquire(m,asset,base,preview)
 local a={model=m,asset=asset,species=m:GetAttribute("Species"),base=base,feet={},age=0,nextSound=rng:NextNumber(5,12),nextBreath=.32,sample=0,preview=preview}
 a.h=math.max(1,m:GetExtentsSize().Y) a.size=math.clamp(a.h*.115,.34,1.65)
 a.head=m:FindFirstChild("head",true) a.trunk=m:FindFirstChild("trunk4",true) a.chest=m:FindFirstChild("chest",true)
 for i,d in {"fl","fr","bl","br"} do
  local b=m:FindFirstChild("foot_"..d,true)
  if b then
   local y=base.CFrame:PointToObjectSpace(b.WorldPosition).Y
   table.insert(a.feet,{bone=b,idx=i,rest=y})
  end
 end
 a.params=RaycastParams.new() a.params.FilterType=Enum.RaycastFilterType.Exclude
 a.params.FilterDescendantsInstances={m,folder}
 a.sig=signatures.new(m,asset,a.species,folder)
 a.conn=m.Destroying:Once(function() clear(m) end)
 actors[m]=a return a
end
local function limit(a)
 if not a.sig and a.q and a.q>0 then legacy(a.model,0,C(0,-100000,0),0) end
 if a.sig and a.q~=0 then a.sig:step(0,0) end
 a.q=0 a.lastCycle=nil a.air=nil
end
local scan=0
run.Heartbeat:Connect(function(dt)
 frames+=1 elapsed+=dt
 if elapsed>2 then
  local rate=frames/elapsed
  if rate<26 then maxTier=math.max(1,maxTier-1)
  elseif rate>44 then maxTier=math.min(3,maxTier+1) end
  frames=0 elapsed=0
 end
 scan+=dt if scan<.33 then return end scan=0 admits=0
 local now=os.clock()
 local ranked={}
 for m,a in actors do
  if not m.Parent or now-a.seen>3 then clear(m)
  elseif now-a.seen>.5 then limit(a)
  elseif not a.preview and a.dist and a.dist<budget[quality()][1] then table.insert(ranked,a) end
 end
 table.sort(ranked,function(a,b) return a.dist<b.dist end)
 for i,a in ranked do a.rank=i end
end)
local function impact(a,key)
 local head=a.head and a.head.TransformedWorldCFrame.Position or a.base.Position+Y*a.h*.5
 local pos=if key=="hit" and a.chest then a.chest.TransformedWorldCFrame.Position else head+a.base.CFrame.LookVector*a.h*.16
 local aim=a.model:GetAttribute("AimAt")
 if key~="hit" and typeof(aim)=="Vector3" and (aim-a.base.Position).Magnitude<180 then
  pos=aim+Y*math.clamp((a.model:GetAttribute("AimHeight") or a.h*.55)*.58,.6,5)
 end
 if spend(1) then
  puff(pos,color("ffcf83"),a.size,5+4*a.q,"Impact",Y)
  sound(a,"Impact",pos)
 end
 if a.sig and key~="hit" and spend(2) then a.sig:burst(a.q) end
end
local hitTimes={attack=.44,Heavy=.89,hit=.055,magic=.92}
local function step(m,key,t,dt,phase,serial,hit,surface,floor,override)
 local base=m.PrimaryPart
 if not base or not m.Parent then return end
 local preview=surface~=nil
 local asset=override or m:GetAttribute("Asset")
 if not asset then return end
 local a=actors[m]
 if a and (a.base~=base or a.asset~=asset) then clear(m) a=nil end
 local cam=workspace.CurrentCamera
 local distance=(cam.CFrame.Position-base.Position).Magnitude
 local q=if preview then quality() else math.min(quality(),maxTier)
 local tier=budget[q]
 if not preview and distance>tier[1] then if a then limit(a) end return end
 if not preview and distance>24 then
  local _,visible=cam:WorldToViewportPoint(base.Position)
  if not visible then if a then limit(a) end return end
 end
 if not a then
  if not preview then
   if admits>=tier[3] then return end
   admits+=1
  end
  a=acquire(m,asset,base,preview)
 end
 a.seen=os.clock() a.dist=distance
 if not preview then
  local rank=a.rank or 1
  if rank>tier[3]*2 then limit(a) return end
  if rank>tier[3] or distance>tier[1]*.65 then q=1 elseif distance>tier[1]*.38 then q=math.min(2,q) end
 end
 if a.q and a.q>1 and q==1 and not a.sig then legacy(m,0,C(0,-100000,0),0) end
 a.q=q a.surface=surface a.floor=floor
 if not a.ready and distance<85 then audio.prepare(a.species) a.ready=true end
 local changed=key~=a.key or serial~=a.serial or (a.t and t<a.t-.08)
 if changed then
  a.key=key a.serial=serial a.hit=false a.air=nil a.lastCycle=nil a.landed=false
  a.spoke=false a.sample=0
 end
 a.t=t
 if dt<=0 then return end
 a.age+=math.min(.18,dt) a.pending=(a.pending or 0)+math.min(.18,dt)
 if a.pending>=1/budget[q][2] then
  if a.sig then a.sig:step(a.pending,q)
  elseif q>=2 and (preview or m:GetAttribute("BarnRoamer")) then legacy(m,workspace:GetServerTimeNow(),cam.CFrame,q) end
  a.pending=0
 end
 local feet=a.feet
 local fast=key=="Run" or key=="Sprint" or key=="run"
 local walk=key=="walk" or fast
 local at=hit or hitTimes[key]
 if at and not a.hit and t>=at then
  a.hit=true
  if t-at<.32 then impact(a,key) end
 end
 if not a.spoke and ((at and key~="hit" and t>=math.min(.19,at*.45)) or (key=="win" and t>.35)) then
  a.spoke=true
  if t<.9 and spend(.35) then sound(a,if key=="win" then "Call" else "Attack",base.Position) end
 end
 if a.age>=a.nextSound and (key=="Watch" or key=="idle" or key=="Habit") then
  a.nextSound=a.age+rng:NextNumber(12,22)
  if spend(.45) then sound(a,"Idle",base.Position) end
 end
 if a.age>=a.sample then
  a.sample=a.age+(if walk then .23 else .85)
  local kind,point=sample(a,base.Position)
  if kind=="Water" and a.kind~="Water" and spend(.8) then
   if fast then splash(point,a.size,q) else ripple(point,a.size*1.25,q) end
   sound(a,"Splash",point)
  end
  a.kind=kind a.ground=point.Y
 end
 if a.head and a.age>a.nextBreath and key~="die" and key~="Knockout" and (a.kind=="Snow" or (not preview and (workspace:GetAttribute("ColdEnvironment")==true or m:GetAttribute("ColdEnvironment")==true))) then
  a.nextBreath=a.age+(if fast then 1.1 else 2.85)
  local mouth=if a.trunk then a.trunk.TransformedWorldCFrame.Position else a.head.TransformedWorldCFrame.Position+base.CFrame.LookVector*a.size*1.25
  if spend(.7) then puff(mouth,color("deefff"),a.size*.55,2+q,"Breath",base.CFrame.LookVector) end
 end
 if walk and phase then
  local cycle=phase%1
  if a.lastCycle and (cycle-a.lastCycle)%1<.48 then
   for _,foot in feet do
    local i=foot.idx
    local shift=if fast then (if #feet==2 then i%2*.5 elseif key=="Sprint" then ({0,.11,.48,.59})[i] else ({0,.5,.5,0})[i]) elseif a.species=="giraffe" then ({0,.5,.08,.58})[i] else ({0,.5,.24,.74})[i]
    if (cycle+shift)%1<(a.lastCycle+shift)%1 and (q>1 or i<=2 or #feet==2) and spend(.72) then
     local p=foot.bone.TransformedWorldCFrame.Position
     touch(a,p-Y*foot.rest,fast,false)
    end
   end
  end
  a.lastCycle=cycle
 elseif (at or key=="die" or key=="Knockout" or key=="win") and not a.landed then
  local lowest=math.huge local pt
  for _,foot in feet do
   local p=foot.bone.TransformedWorldCFrame.Position-Y*foot.rest
   if p.Y<lowest then lowest=p.Y pt=p end
  end
  local plane=floor or a.ground or base.Position.Y
  if pt and lowest-plane>a.size*.52 then a.air=true end
  local fall=(key=="die" or key=="Knockout") and t>=.9 and t<1.15
  if pt and (fall or (a.air and lowest-plane<=a.size*.15)) then
   a.landed=true
   if spend(1.25) then touch(a,pt,true,true) end
  end
 end
end
local warned=false
function FX.step(...)
 local ok,err=pcall(step,...)
 if not ok and not warned then warned=true warn("Animal effects",err) end
 return ok,err
end
return FX
