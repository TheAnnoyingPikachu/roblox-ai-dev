-- Each effect follows the posed skeleton and is rendered only on this client.
local S={}
local V,C,A,hex=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromHex
local Y=Vector3.yAxis
local TW=game:GetService("TweenService")
local rng=Random.new()
local sin,cos,pi=math.sin,math.cos,math.pi
local kinds={
 lion_sun={"Solar","ff9828","ffe994","neck1"},
 lion_moon={"Lunar","829aff","e0faff","neck1"},
 lion_shadow={"Shadow","341d56","905db8","body"},
 giraffe_diamond={"Prism","45ceff","eefcff","neck2"},
 jackal_pharaoh={"Anubis","ffad1b","fff0a6","chest"},
 jackal_anubis={"Anubis","ffad1b","fff0a6","chest"},
 flamingo_phoenix={"Phoenix","ff5822","ffde51","chest"},
 elephant_ocean={"Tide","3fbddd","aefaff","trunk2"},
 meerkat_storm={"Storm","42baff","e6fcff","chest"},
 rhino_crystal={"Geode","986afe","7afaff","spine"},
 tortoise_island={"Grove","62bd43","e6ee69","spine"}
}
local function fade(obj,duration,goal,remove)
 TW:Create(obj,TweenInfo.new(duration,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),goal):Play()
 if remove then task.delay(duration+.07,function() obj:Destroy() end) end
end
local function point(parent,name,pos,size,tint)
 local p=Instance.new("Part") p.Name=name p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false
 p.CastShadow=false p.Material=Enum.Material.Neon p.Color=tint p.Size=size p.Position=pos p.Parent=parent return p
end
local function circle(theta) return V(cos(theta),0,sin(theta)) end
local function line(parent,a,b,tint,width,life)
 local p=point(parent,"Arc",a,V(width,width,(a-b).Magnitude+.02),tint)
 p.CFrame=CFrame.lookAt((a+b)*.5,b)
 fade(p,life,{Transparency=1,Size=V(.012,.012,p.Size.Z)},true)
end
local function bolt(parent,a,b,c,r)
 local prev=a
 for j=1,4 do
  local dest=if j==4 then b else a:Lerp(b,j*.25)+rng:NextUnitVector()*r*.36
  line(parent,prev,dest,if j%2==1 then hex("edffff") else c,r*.085,.19)
  prev=dest
 end
end
local function ring(parent,pos,r,tint,d)
 local p=point(parent,"Wave",pos,V(.8,.04,.8),tint) p.Transparency=1
 local face=Instance.new("SurfaceGui") face.Face=Enum.NormalId.Top face.CanvasSize=Vector2.new(192,192) face.LightInfluence=0 face.Parent=p
 local frame=Instance.new("Frame") frame.Position=UDim2.fromScale(.055,.055) frame.Size=UDim2.fromScale(.89,.89) frame.BackgroundTransparency=1 frame.Parent=face
 Instance.new("UICorner",frame).CornerRadius=UDim.new(.5,0)
 local edge=Instance.new("UIStroke") edge.Thickness=10 edge.Color=tint edge.Parent=frame
 fade(edge,d,{Transparency=1,Thickness=1})
 fade(p,d,{Size=V(r,.04,r)},true)
end
local function glyph(parent,p,tint,id,r)
 local gui=Instance.new("BillboardGui") gui.Size=UDim2.fromScale(r,r) gui.LightInfluence=0 gui.MaxDistance=115 gui.Parent=p
 local function stroke(x,y,w,h,angle)
  local f=Instance.new("Frame") f.BorderSizePixel=0 f.AnchorPoint=Vector2.new(.5,.5)
  f.Position=UDim2.fromScale(x,y) f.Size=UDim2.fromScale(w,h) f.Rotation=angle f.BackgroundColor3=tint f.Parent=gui
 end
 if id%2==0 then
  stroke(.5,.61,.08,.63,0) stroke(.5,.43,.62,.085,0)
  stroke(.39,.22,.075,.33,39) stroke(.61,.22,.075,.33,-39)
  stroke(.395,.32,.075,.27,-46) stroke(.605,.32,.075,.27,46)
 else
  stroke(.5,.46,.13,.16,0)
  for i=-1,1,2 do for j=-1,1,2 do stroke(.5+i*.19,.46+j*.115,.45,.067,-i*j*32) end end
  stroke(.61,.75,.07,.31,20) stroke(.3,.76,.06,.26,0)
 end
 return gui
end
function S.new(model,asset,species,folder)
 local def=kinds[asset:sub(10,-7)]
 if not def then return nil end
 local kind,main,accent=def[1],hex(def[2]),hex(def[3])
 local base=model.PrimaryPart
 local r=math.clamp(model:GetExtentsSize().Y*.117,.24,2.25)
 local group=Instance.new("Folder") group.Name=kind group.Parent=folder
 local function bone(n) return model:FindFirstChild(n,true) end
 local focus,head,body,tail,left,right=bone(def[4]),bone("head"),bone("body"),bone("tail3"),bone("leg_fl"),bone("leg_fr")
 local function pos(b) return if b and b.Parent then b.TransformedWorldCFrame.Position else base.Position+Y*3*r end
 local function center()
  local p=pos(focus)
  if kind=="Solar" or kind=="Lunar" then return p:Lerp(pos(head),.46)+Y*.65*r end
  if kind=="Grove" then return p+Y*r*2.1 end
  if kind=="Geode" then return p+Y*r end
  return p
 end
 local anchor=point(group,"Source",center(),V(.04,.04,.04),main) anchor.Transparency=1
 local fire=kind=="Phoenix" or kind=="Solar" local haze=kind=="Shadow"
 local particles=Instance.new("ParticleEmitter") particles.Enabled=false particles.Rate=0
 particles.Texture=if haze then "rbxasset://textures/particles/smoke_main.dds" elseif fire then "rbxasset://textures/particles/fire_main.dds" else "rbxasset://textures/particles/sparkles_main.dds"
 particles.LightEmission=if haze then .02 else .83
 particles.Color=ColorSequence.new(main,accent)
 particles.Size=NumberSequence.new((if haze then 1.7 elseif fire then .62 else .34)*r,if haze then r*3 else .025)
 particles.Transparency=NumberSequence.new(if haze then .68 else .13,1)
 particles.Lifetime=NumberRange.new(.5,1.12) particles.Speed=NumberRange.new(.65*r,2.2*r) particles.SpreadAngle=Vector2.new(72,72)
 particles.Acceleration=Y*1.15*r particles.Rotation=NumberRange.new(-150,150) particles.RotSpeed=NumberRange.new(-75,75)
 particles.Parent=anchor
 local light
 if fire or kind=="Geode" then
  light=Instance.new("PointLight") light.Shadows=false light.Range=math.clamp(r*4.5,3,14) light.Brightness=.45 light.Color=main light.Parent=anchor
 end
 local motes={} local time=rng:NextNumber(0,6) local nextTick=0 local nextArc=0 local lastBurst=-10
 local self={}
 local function mote(i)
  local p=point(group,kind.."Mote",center(),V(.11,.11,.11)*r,if i%2==1 then main else accent)
  if kind=="Anubis" then p.Transparency=1 glyph(group,p,accent,i,.98*r)
  elseif kind=="Grove" then p.Size=V(.2,.06,.43)*r p.Material=Enum.Material.Grass
  elseif kind=="Phoenix" then p.Size=V(.12,.39,.12)*r
  elseif kind=="Prism" then p.Size=V(.14,.32,.14)*r
  else p.Shape=Enum.PartType.Ball end
  motes[i]=p return p
 end
 local function removeExtras(n)
  for i=#motes,n+1,-1 do motes[i]:Destroy() motes[i]=nil end
 end
 local function shard(p,dest,tint,len,d,isLeaf)
  local obj=point(group,if isLeaf then "Leaf" else "Shard",p,V(.17,.6,.21)*r*len,tint)
  if isLeaf then obj.Material=Enum.Material.Grass obj.Size=V(.35,.06,.6)*r end
  obj.CFrame=C(p)*A(.2,1,.4)
  fade(obj,d,{CFrame=C(dest)*A(rng:NextNumber(-3,3),2.8,1.8),Transparency=1},true)
 end
 local function glint(at,shade)
  local axis=base.CFrame.RightVector
  for _,v in {Y,axis} do line(group,at-v*r*.32,at+v*r*.32,shade,.055*r,.38) end
 end
 function self:step(dt,q)
  if not group.Parent then return end
  if q==0 then
   particles:Clear() removeExtras(0) if light then light.Enabled=false end
   return
  end
  time+=dt
  local mid=center() local side=base.CFrame.RightVector local forward=base.CFrame.LookVector
  anchor.Position=mid
  if light then light.Enabled=q>=2 light.Brightness=(if kind=="Geode" then .7 else 1.05)+.42*sin(time*3.2) end
  local count=if haze or kind=="Storm" then 0 elseif kind=="Anubis" then q elseif kind=="Geode" then q+1 else 2*q
  removeExtras(count)
  for i=1,count do
   local p=motes[i] or mote(i)
   local theta=time*.88+i*2.4
   local u=(time*.42+i*.387)%1
   local at=mid+circle(theta)*r*(1.05+i%2*.58)+Y*r*(u*2.6-.43)
   if kind=="Tide" then
    at=pos(head)+circle(theta)*r*1.89+Y*r*(1.12+.6*sin(theta*2))
    p.Size=V(.16,.25,.16)*r
   elseif kind=="Lunar" then
    at=mid+circle(theta)*r*1.9+Y*r*(.65+.78*sin(theta))
   elseif kind=="Phoenix" then
    at=pos(if i%2==0 then left else right)+side*(if i%2==0 then -1 else 1)*r*u*.9+Y*r*1.9*u-forward*r*.71
   elseif kind=="Prism" then
    at=mid:Lerp(pos(head),u)+circle(theta)*r*.84
    p.Color=Color3.fromHSV((time*.17+i*.34)%1,.34,1)
   elseif kind=="Geode" then
    at=mid+side*(if i%2==1 then 1 else -1)*r*1.47+forward*(i-2.5)*r*.69
    p.Size=V(.08,.83,.11)*r*(.9+.25*sin(time*3+i))
   elseif kind=="Anubis" then at=mid+circle(theta)*r*1.85+Y*r*(.97+.4*sin(theta))
   elseif kind=="Grove" then at=mid+circle(theta)*2.15*r+Y*r*(1.45-u*1.8) end
   p.CFrame=C(at)*A(if kind=="Geode" then .57 else theta,theta,if kind=="Geode" then .18 else time*1.8)
   if kind~="Anubis" then p.Transparency=if kind=="Geode" then .37+.31*cos(time*3+i) else .1+.85*(1-sin(pi*u)) end
  end
  if time>nextTick then
   nextTick=time+(if q==1 then .86 elseif q==2 then .46 else .29)
   if kind~="Storm" then particles:Emit(if q==3 then 2 else 1) end
   if q>=2 and kind=="Prism" then glint(mid:Lerp(pos(head),rng:NextNumber()),accent) end
   if q>=2 and kind=="Geode" then shard(mid,mid-forward*r*1.4,accent,.52,.44) end
  end
  if kind=="Storm" and time>=nextArc then
   nextArc=time+rng:NextNumber(1.4,3.5)
   bolt(group,pos(head),pos(tail),main,r)
  end
 end
 function self:burst(q)
  if q<1 or not group.Parent or time-lastBurst<.28 then return end
  lastBurst=time
  local mid=center() local ground=base.Position+Y*.11
  local side=base.CFrame.RightVector local forward=base.CFrame.LookVector
  local n=3+q*3
  anchor.Position=mid particles:Emit(3+3*q)
  if light and q>=2 then light.Brightness=3 end
  if kind=="Solar" then
   ring(group,ground,r*12,accent,.62)
   if q>1 then ring(group,ground+Y*.08,r*8,main,.49) end
   for i=1,n do local v=circle(i*2*pi/n)
    shard(ground+v*r,(ground+v*r*5+Y*r*rng:NextNumber(.6,2.4)),if i%2==0 then main else accent,1.42,.52)
   end
  elseif kind=="Lunar" then
   -- Move a pair of trail attachments around a crescent in front of the paws.
   for j=1,if q==1 then 1 else 2 do
    local arc=point(group,"Crescent",mid,V(.05,.05,.05),main) arc.Transparency=1
    local a,b=Instance.new("Attachment",arc),Instance.new("Attachment",arc)
    local tr=Instance.new("Trail") tr.Attachment0=a tr.Attachment1=b tr.FaceCamera=true tr.Lifetime=.34
    tr.LightEmission=1 tr.Color=ColorSequence.new(accent,main) tr.Transparency=NumberSequence.new(.03,1) tr.Parent=arc
    task.spawn(function()
     local t=0
     while arc.Parent and t<.33 do
      local u=t/.33 local theta=-2.2+4.4*u
      local radial=side*(sin(theta)*(if j==1 then 1 else -1))+forward*cos(theta)
      local v=radial+Y*(.8-u*1.6)
      arc.Position=pos(head)+v*r*(1.27+.8*u)
      a.Position=radial*r*.46*sin(pi*u) b.Position=-a.Position
      t+=game:GetService("RunService").Heartbeat:Wait()
     end
     task.wait(.4) arc:Destroy()
    end)
   end
  elseif kind=="Shadow" then
   local mesh=model:FindFirstChildWhichIsA("MeshPart",true)
   if not mesh then return end
   for i=1,q do
    local clone=mesh:Clone()
    if not clone then break end
    clone.Name="Afterimage" clone.CanCollide=false clone.CanQuery=false clone.CanTouch=false clone.Anchored=true
    clone.CastShadow=false clone.Color=main clone.Material=Enum.Material.Neon clone.TextureID="" clone.Transparency=.52
    for _,obj in clone:GetDescendants() do
     if not obj:IsA("Bone") then obj:Destroy() end
    end
    clone.CFrame=mesh.CFrame+side*(if i%2==0 then -1 else 1)*r*.19
    clone.Parent=group
    fade(clone,.38+i*.1,{CFrame=clone.CFrame-forward*r*(1+i*1.24)+side*r*(if i%2==0 then -1 else 1),Transparency=1},true)
   end
  elseif kind=="Anubis" then
   ring(group,ground,r*8,accent,.65)
   local sand=particles:Clone() sand.Texture="rbxasset://textures/particles/smoke_main.dds" sand.LightEmission=.12
   sand.Size=NumberSequence.new(.4*r,2.3*r) sand.Speed=NumberRange.new(3*r,7*r) sand.Transparency=NumberSequence.new(.37,1)
   local src=point(group,"Sand",ground,V(.06,.06,.06),main) src.Transparency=1 sand.Parent=src sand:Emit(n*2)
   game.Debris:AddItem(src,1.5)
   for i=1,q+3 do
    local p=point(group,"Seal",ground+circle(i*pi*2/(q+3))*r*1.75,V(.04,.04,.04),main)
    p.Transparency=1 local gui=glyph(group,p,accent,i,r*1.35)
    fade(gui,.88,{Size=UDim2.fromScale(0,0)})
    fade(p,.88,{Position=p.Position+Y*r*(3+i%3)},true)
   end
  elseif kind=="Phoenix" then
   for _,sign in {-1,1} do
    for i=1,n do
     local u=i/n
     local ray=side*sign*(1.2+u*4.7)+Y*(sin(u*pi)*2.1+u*2.7)-forward*(1-u)*2
     shard(mid+ray*r*.21,mid+ray*r,if i%2==1 then main else accent,2.42,.64)
    end
   end
  elseif kind=="Storm" then
   bolt(group,mid+Y*r*6,mid,accent,r*1.7)
   for i=1,q+1 do bolt(group,mid,ground+circle(2*pi*i/(q+1))*r*3.8,main,r*1.24) end
  elseif kind=="Tide" then
   ring(group,ground,r*10,accent,.75)
   for i=1,n do
    local theta=(i/n-.5)*2.9 local dir=forward*cos(theta)+side*sin(theta)
    local p=point(group,"Spray",mid,V(.4,.74,.4)*r,if i%2==1 then main else accent)
    p.Shape=Enum.PartType.Ball p.Transparency=.2
    fade(p,.31,{Position=mid+dir*r*2.9+Y*r*(1.5+sin(i*2))})
    task.delay(.3,function() if p.Parent then fade(p,.36,{Position=ground+dir*r*5,Transparency=1}) end end)
   end
  elseif kind=="Prism" or kind=="Geode" then
   for i=1,n do
    local dir=circle(i*2.4)
    local origin=if kind=="Geode" then ground-forward*r*i*.48 else mid
    local dest=origin+(dir*(if kind=="Geode" then 1.36 else 3.5)+Y*rng:NextNumber(.35,3.3))*r
    shard(origin,dest,if i%2==1 then main else accent,rng:NextNumber(.85,2.4),.58)
    if q==3 and i%3==0 then glint(dest,accent) end
   end
  elseif kind=="Grove" then
   ring(group,ground,r*7,main,.65)
   for i=1,n do shard(mid,mid+(circle(i*2.4)*3.6+Y*rng:NextNumber(.2,3.6))*r,if i%2==1 then accent else main,1,.92,true) end
  end
 end
 function self:destroy() group:Destroy() end
 return self
end
return S
