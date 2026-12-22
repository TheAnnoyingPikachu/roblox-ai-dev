-- Baked from the original Jackal on a fitted Rigify canid.
-- All positions are root-relative in studs. All rotations are rest-relative rotation vectors.
local player=game.Players.LocalPlayer
local pg=player.PlayerGui
local f=player.PlayerScripts:WaitForChild("StationsClient")
local run=game:GetService("RunService")
local codec=game:GetService("EncodingService")
local Skin=require(script:WaitForChild("Skin"))

local studio=require(f:WaitForChild("CreatureStudio"))
local presence=require(f:WaitForChild("AnimalPresence"))
local spells=require(f:WaitForChild("Spells"))
local P=require(game.ReplicatedStorage.Shared.PowerFlipbooks)
local V,C,RGB=Vector3.new,CFrame.new,Color3.fromRGB
local api={}
local asset="creature_jackal_forge"
local names={"root","body","spine","chest","neck1","head","leg_fl","lower_fl","foot_fl","leg_fr","lower_fr","foot_fr","tail","tail2","tail3","tail4","leg_bl","lower_bl","foot_bl","leg_br","lower_br","foot_br","BrowR","RibL","RuffL","BrowL","RuffR","BladeR","Jaw","BladeL","RibR","EarR","Bib","Muzzle","EarL","Crest","Cuff_fl","Cuff_fr","Cuff_bl","Cuff_br","Lumbar","Thorax","Atlas","ScapulaL","Wrist_fl","Hock_bl","Toe_fl","Toe_bl","ScapulaR","Wrist_fr","Hock_br","Toe_fr","Toe_br"}
local order={"idle","walk","Run","Sprint","Turn","Stop","Lie","Sleep","Wake","Rest","Drink","Eat","Groom","Stretch","Watch","Habit","attack","Heavy","pounce","flare","sunfall","magic","hit","die","win","Knockout","Trot","Accel","Brake","Left","Right","Sharp","Jump","Land","Reverse","Alert","Drowsy","LieCurl","SleepCurl","Rise","Scratch","Chew","Sip","Yawn","Shake","Sniff","Battle","Claw","Guard","RecoilR"}
local lengths={walk=4,Trot=3.3333333333333335,Run=3.333333333333333,Sprint=3,Reverse=4.5,Left=2.5,Right=2.5,Sharp=2.5,Turn=2,Accel=2.6666666666666665,Brake=2.25,Stop=1.75,idle=8,Jump=1,Land=1.25,Alert=3.5,Drowsy=6,Watch=5.25,Sniff=5.75,Yawn=4,Shake=3,Stretch=4.75,Habit=6.25,Rest=4.75,Lie=4,Sleep=7.5,Wake=4.25,LieCurl=4.75,SleepCurl=8.5,Rise=4.5,Groom=5.25,Scratch=4,Drink=6.5,Sip=3.75,Eat=5,Chew=3.75,Battle=5.5,Guard=2,attack=1.25,Claw=1.25,Heavy=2.1,pounce=2,flare=3.5,sunfall=6,magic=2,hit=1.1,RecoilR=1.1,Knockout=3,die=3,win=2.65}
local labels={"Watchful idle","Walk","Run","Sprint","Turn","Stop","Lie down","Sleep","Wake","Rest","Drink","Eat","Groom","Stretch","Watch","Dig","Right claw","Heavy bite","Snap Bite","Spirit Pack","Pack Ambush","Howl","Light hit","Defeat","Victory","Knockout","Trot","Speed up","Slow down","Turn left","Turn right","Sharp turn","Jump","Land","Back up","Alert","Drowsy","Fold left","Curl up","Rise","Scratch","Chew","Sip","Yawn","Shake off","Sniff","Battle ready","Left claw","Brace","Heavy recoil"}
local refs={Trot="walk",Accel="Run",Brake="Stop",Left="Turn",Right="Turn",Sharp="Turn",Jump="idle",Land="idle",Reverse="walk",Alert="idle",Drowsy="idle",LieCurl="Lie",SleepCurl="Sleep",Rise="Wake",Scratch="Groom",Chew="Eat",Sip="Drink",Yawn="idle",Shake="idle",Sniff="idle",Battle="idle",Claw="attack",Guard="idle",RecoilR="hit"}
local tabs={{"idle","walk","Trot","Run","Sprint","Accel","Brake","Stop","Reverse","Left","Right","Sharp","Turn","Jump","Land"},{"Alert","Drowsy","Watch","Sniff","Yawn","Stretch","Shake","Habit","Groom","Scratch","Rest","Lie","LieCurl","Sleep","SleepCurl","Wake","Rise","Drink","Sip","Eat","Chew"},{"Battle","Guard","attack","Claw","Heavy","pounce","flare","sunfall","magic","hit","RecoilR","Knockout","die","win"}}
local timings={attack={0,0.095,0.253,0.42,0.478,0.661,1.018},Claw={0,0.084,0.289,0.42,0.531,0.705,1.056},Heavy={0,0.271,0.663,0.92,1.083,1.331,1.847},pounce={0,0.134,0.3,0.7916666666666666,0.904,1.32,1.72},flare={0,0.373,0.913,1.4166666666666667,1.647,2.249,3.039},sunfall={0,0.67,2.9,3.4166666666666665,3.728,5.06,5.54},magic={0,0.204,0.547,0.92,1.038,1.364,1.766}}
local stages={"Anticipation","Loading","Release","Contact","Follow-through","Recovery","Return"}
local function label(k) return labels[table.find(order,k)] end
local power={pounce=1,flare=2,sunfall=3}
local cache={}
local function decode(k)
 if cache[k] then return cache[k] end
 local data=script:WaitForChild(k,8)
 assert(data,"Missing take "..k)
 local buf=codec:DecompressBuffer(codec:Base64Decode(buffer.fromstring(data.Value)),Enum.CompressionAlgorithm.Zstd)
 local n=buffer.len(buf)/(12*#names)
 assert(n%1==0 and n>1)
 local rows=table.create(n)
 local function vec(i,scale)
  return V(buffer.readi16(buf,i),buffer.readi16(buf,i+2),buffer.readi16(buf,i+4))/scale
 end
 for j=1,n do
  local row=table.create(#names)
  for i=1,#names do
   local index=((j-1)*#names+i-1)*12
   local r=vec(index+6,10000)
   row[i]=C(vec(index,2000))*(if r.Magnitude<.000001 then CFrame.identity else CFrame.fromAxisAngle(r.Unit,r.Magnitude))
  end
  rows[j]=row
 end
 cache[k]=rows
 return rows
end
local function build(m,ground)
 Skin.prepare(m) Skin.bind(m)
 for _,d in {"fl","fr","bl","br"} do
  local b=Instance.new("Bone") b.Name="Cuff_"..d b.CFrame=CFrame.identity
  local foot=m:FindFirstChild("foot_"..d,true)
  b.CFrame=foot.WorldCFrame.Rotation:Inverse()*m:GetPivot().Rotation
  b.Parent=foot
 end
 local links={body="root",spine="Lumbar",chest="Thorax",neck1="chest",head="Atlas",tail="body",tail2="tail",tail3="tail2",tail4="tail3",Jaw="head",Muzzle="head",Bib="neck1",Crest="Atlas",Lumbar="body",Thorax="spine",Atlas="neck1",ScapulaL="chest",Wrist_fl="lower_fl",Hock_bl="lower_bl",Toe_fl="foot_fl",Toe_bl="foot_bl",ScapulaR="chest",Wrist_fr="lower_fr",Hock_br="lower_br",Toe_fr="foot_fr",Toe_br="foot_br",BrowL="head",EarL="head",BladeL="ScapulaL",RibL="Thorax",RuffL="neck1",leg_fl="ScapulaL",lower_fl="leg_fl",foot_fl="Wrist_fl",Cuff_fl="foot_fl",leg_bl="body",lower_bl="leg_bl",foot_bl="Hock_bl",Cuff_bl="foot_bl",BrowR="head",EarR="head",BladeR="ScapulaR",RibR="Thorax",RuffR="neck1",leg_fr="ScapulaR",lower_fr="leg_fr",foot_fr="Wrist_fr",Cuff_fr="foot_fr",leg_br="body",lower_br="leg_br",foot_br="Hock_br",Cuff_br="foot_br"}
 local pivots={V(0.000000,0.002479,-0.001906),V(0.000000,2.450000,0.750000),V(0.000000,2.660875,-0.103253),V(0.000000,2.738834,-1.108922),V(0.000000,2.790000,-1.980000),V(0.000000,3.670000,-2.400000),V(-0.490000,2.370000,-1.850000),V(-0.520000,1.360000,-1.550000),V(-0.609000,0.224000,-2.074000),V(0.490000,2.370000,-1.850000),V(0.520000,1.360000,-1.550000),V(0.609000,0.224000,-2.074000),V(0.000000,2.481570,0.995967),V(0.000000,2.426999,1.689801),V(0.000000,2.310061,2.297880),V(0.000000,2.216510,2.851388),V(-0.480000,2.330000,0.780000),V(-0.530000,1.460000,0.105000),V(-0.643000,0.224000,0.626000),V(0.480000,2.330000,0.780000),V(0.530000,1.460000,0.105000),V(0.643000,0.224000,0.626000),V(0.305000,3.910000,-2.880000),V(-0.365000,2.360000,-0.820000),V(-0.360000,3.120000,-1.930000),V(-0.305000,3.910000,-2.880000),V(0.360000,3.120000,-1.930000),V(0.420000,2.880000,-1.700000),V(0.000000,3.600000,-2.680000),V(-0.420000,2.880000,-1.700000),V(0.365000,2.360000,-0.820000),V(0.390000,4.140000,-2.340000),V(0.000000,2.580000,-2.260000),V(0.000000,3.680000,-3.420000),V(-0.390000,4.140000,-2.340000),V(0.000000,4.140000,-2.310000),V(-0.609000,0.224000,-2.074000),V(0.609000,0.224000,-2.074000),V(-0.643000,0.224000,0.626000),V(0.643000,0.224000,0.626000),V(0.000000,2.620000,0.350000),V(0.000000,2.710000,-0.620000),V(0.000000,3.210000,-2.180000),V(-0.470000,2.600000,-1.720000),V(-0.560000,0.790000,-1.920000),V(-0.575000,0.937000,0.765000),V(-0.609000,0.144000,-2.244000),V(-0.643000,0.144000,0.456000),V(0.470000,2.600000,-1.720000),V(0.560000,0.790000,-1.920000),V(0.575000,0.937000,0.765000),V(0.609000,0.144000,-2.244000),V(0.643000,0.144000,0.456000)}
 local adjust={}
 local all={}
 for _,n in names do all[n]=m:FindFirstChild(n,true) end
 local restMap={}
 for n,b in all do restMap[n]=b.WorldCFrame end
 for n,p in links do
  all[n].Parent=all[p] all[n].CFrame=restMap[p]:ToObjectSpace(restMap[n])
 end
 local pivot=m:GetPivot()
 local named,rest,parts,orderByBone,parents,base,joint={},{},{},{},{},{},{}
 for i,n in names do
  local b=m:FindFirstChild(n,true)
  assert(b and b:IsA("Bone"),"Missing joint "..n)
  parts[i]=b orderByBone[b]=i
  local physical=pivot:ToObjectSpace(b.WorldCFrame)
  rest[i]=C(pivots[i])*physical.Rotation
  adjust[i]=rest[i]:ToObjectSpace(physical)
  named[n]={bone=b,turn=rest[i].Rotation,offset=adjust[i]:Inverse()}
 end
 for i,b in parts do
  parents[i]=orderByBone[b.Parent]
  if not parents[i] then base[i]=pivot:ToObjectSpace(b.Parent.CFrame) end
  joint[i]=b.CFrame
 end
 -- Project the three physical segments from the contact back up to the shoulder or hip.
 -- Place the rigid toe and cuff from their common paw pivot after terrain adjustment.
 local chains={}
 for _,d in {"fl","fr","bl","br"} do
  local function id(s) return table.find(names,s..d) end
  local limb={id("leg_"),id("lower_"),id(if d:sub(1,1)=="f" then "Wrist_" else "Hock_"),id("foot_"),id("Toe_"),id("Cuff_")}
  chains[d]=limb
 end
 local function attach(q)
  for _,chain in chains do
   for n=3,1,-1 do
    local j,h=chain[n],chain[n+1]
    local at=q[j]
    local source=rest[h].Position-rest[j].Position
    local line=at.Rotation:VectorToWorldSpace(rest[j]:VectorToObjectSpace(source))
    local actual=q[h].Position-at.Position
    if ground.active and actual.Magnitude>.00001 then
     local spin=CFrame.fromRotationBetweenVectors(line.Unit,actual.Unit)
     at=spin*at.Rotation
     line=actual.Unit*source.Magnitude
    end
    q[j]=C(q[h].Position-line)*at.Rotation
   end
   local paw,toe,cuff=chain[4],chain[5],chain[6]
   local palm=q[paw]*rest[paw]:Inverse()
   q[toe]=C(palm*rest[toe].Position)*q[toe].Rotation
   local socket=V(0,.175,.025)
   local center=palm*(rest[paw].Position+socket)
   local offset=q[cuff].Rotation:VectorToWorldSpace(rest[cuff]:VectorToObjectSpace(socket))
   q[cuff]=C(center-offset)*q[cuff].Rotation
  end
 end

 local now={}
 local previous,snapshot={},nil
 return function(k,t,dt,alpha,changed)
  local rows=decode(k)
  local x=math.clamp(t/lengths[k],0,1)*(#rows-1)
  local j=math.min(math.floor(x)+1,#rows-1)
  local a,b,frac=rows[j],rows[j+1],x-j+1
  for i,r in rest do
   local target=a[i]:Lerp(b[i],frac)
   now[i]=(target+r.Position)*r.Rotation
  end
  if changed then snapshot=table.clone(previous) end
  local blending=snapshot and snapshot[1] and alpha<1
  if blending then
   -- Blend in the moving root's frame. A long turn must not shrink the stance.
   local old=snapshot[1]*rest[1]:Inverse()
   local new=now[1]*rest[1]:Inverse()
   local frame=old:Lerp(new,alpha)
   local invA=old:Inverse() local invB=new:Inverse()
   for i,a in now do
    now[i]=frame*(invA*snapshot[i]):Lerp(invB*a,alpha)
   end
   -- Keep the endpoint of each paw. Iterate the intervening two hinges so
   -- their segment lengths are invariant, even during interrupted transitions.
   for _,chain in chains do
    local a,b,c,d=chain[1],chain[2],chain[3],chain[4]
    local p0,p1,p2,p3=now[a].Position,now[b].Position,now[c].Position,now[d].Position
    local l0=(rest[b].Position-rest[a].Position).Magnitude
    local l1=(rest[c].Position-rest[b].Position).Magnitude
    local l2=(rest[d].Position-rest[c].Position).Magnitude
    local function reach(from,toward,len,backup)
     local ray=toward-from
     if ray.Magnitude<.00005 then ray=backup end
     return from+ray.Unit*len
    end
    for _=1,3 do
     p2=reach(p3,p2,l2,Vector3.yAxis)
     p1=reach(p2,p1,l1,Vector3.yAxis)
     p1=reach(p0,p1,l0,-Vector3.yAxis)
     p2=reach(p1,p2,l1,-Vector3.yAxis)
    end
    now[b]=C(p1)*now[b].Rotation
    now[c]=C(p2)*now[c].Rotation
   end
  end
  for i,a in now do previous[i]=a end
  ground:solve(now,k,t,dt)
  if blending and not ground.active then
   for _,chain in chains do
    for n=3,1,-1 do
     local j,h=chain[n],chain[n+1]
     local at=now[j]
     local src=rest[j]:VectorToObjectSpace(rest[h].Position-rest[j].Position)
     local v=at:VectorToWorldSpace(src)
     local line=now[h].Position-at.Position
     if line.Magnitude>.00001 then now[j]=C(now[h].Position-line.Unit*src.Magnitude)*CFrame.fromRotationBetweenVectors(v.Unit,line.Unit)*at.Rotation end
    end
   end
  end
  attach(now)
  for i,a in now do now[i]=a*adjust[i] end
  for i,bone in parts do
   bone.Transform=((now[parents[i]] or base[i])*joint[i]):ToObjectSpace(now[i])
  end
  return named
 end
end
local close
function api.close() if close then close() end end
local stamp="JackalRigifyReview"
local opening=false
function api.open(initial)
 if close or opening or not run:IsStudio() or player:GetAttribute("Admin")~=true then return end
 opening=true
 local template=game.ReplicatedStorage:WaitForChild("Portraits",20):WaitForChild(asset,20)
 local cam=workspace.CurrentCamera
 local oldView={cam.CameraType,cam.CFrame,cam.Focus,cam.FieldOfView}
 local stage=Instance.new("Folder") stage.Name=stamp stage.Parent=workspace
 local gui=Instance.new("ScreenGui") gui.Name=stamp gui.IgnoreGuiInset=true gui.DisplayOrder=5100 gui.ResetOnSpawn=false gui.Parent=pg
 local hidden={}
 local root=Instance.new("Frame") root.Name="Canvas" root.BackgroundTransparency=1 root.Parent=gui
 local scale=Instance.new("UIScale",root)
 local origin=V(0,2410,0)
 local ink,tile,white,gold,blue,sub=RGB(14,28,37),RGB(34,54,65),RGB(247,246,233),RGB(251,182,91),RGB(142,214,207),RGB(188,210,213)
 local function box(par,x,y,w,h,color,label,cb)
  local o=Instance.new(if cb then "TextButton" elseif label then "TextLabel" else "Frame")
  o.BorderSizePixel=0 o.Size=UDim2.fromOffset(w,h) o.Position=UDim2.fromOffset(x,y)
  if color then
   o.BackgroundColor3=color local c=Instance.new("UICorner",o) c.CornerRadius=UDim.new(0,8)
  else o.BackgroundTransparency=1 end
  if label then
   o.Text=label o.Font=Enum.Font.GothamBold o.TextSize=14 o.TextColor3=white
  end
  if cb then o.Activated:Connect(cb) end
  o.Parent=par return o
 end
 local function tag(o,bg,fg) o.BackgroundColor3=bg o.TextColor3=fg end
 local function disc(d,y,color)
  local p=Instance.new("Part") p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false
  p.Shape=Enum.PartType.Cylinder p.Size=V(.115,d,d) p.Color=color p.Material=Enum.Material.SmoothPlastic
  p.CFrame=C(origin+V(0,y,0))*CFrame.Angles(0,0,math.pi*.5) p.Parent=stage return p
 end
 disc(1800,-2.03,RGB(32,55,66))
 local wall=Instance.new("Part") wall.Name="Cyclorama" wall.Anchored=true wall.CanCollide=false wall.CanQuery=false wall.CanTouch=false
 wall.CastShadow=false wall.Color=RGB(34,55,65) wall.Size=V(360,130,2) wall.Material=Enum.Material.SmoothPlastic wall.Parent=stage
 local lions,pads,waters,foods,badges={},{},{},{},{}
 local dishes={}
 local drops={}
 for i=1,5 do
  local p=Instance.new("Part")
  p.Name="Water bead" p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false
  p.Size=V(.076,.116,.076) p.Shape=Enum.PartType.Ball p.Transparency=1
  p.Material=Enum.Material.SmoothPlastic p.Color=RGB(140,219,247) p.CastShadow=false
  p.Parent=stage drops[i]=p
 end
 local ground=require(script.Ground).new(stage,names)
 local original,rigged,overlay
 local slope=0
 local skeletonOn=false
 local key,book,st,paused,speed,clock,serial,mode,fx,rate=nil,nil,nil,false,1,0,0,2,true,1
 local angle,tilt,zoom=math.rad(61),.138,1
 local changed=false
 local through,from,fade=0,nil,.2
 local buttons={}
 -- Low-poly sand kicked back by each individual rake, two spectral packmates, and strike accents.
 local grains,pack,rays={},{},{}
 local function fragment(t,name,n,col,neon)
  for i=1,n do
   local p=Instance.new("Part") p.Name=name p.Anchored=true p.CanQuery=false p.CanTouch=false p.CanCollide=false
   p.CastShadow=false p.Color=col p.Material=if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
   p.Transparency=1 p.Parent=stage t[i]=p
  end
 end
 fragment(grains,"Sand",12,RGB(227,163,85),false)
 fragment(rays,"Rake",24,RGB(234,128,31),true)
 local function accents(k,t,named)
  local m=lions[2]
  local home=m:GetPivot()
  local hit=timings[k] and timings[k][4] or 0
  local active=fx and mode~=3
  local ambush=k=="sunfall"
  local dash=k=="pounce"
  local swipe=k=="attack" or k=="Claw" or k=="Heavy"
  local call=k=="flare"
  local dig=k=="Habit"
  local rake=t-hit+.042 local near=1
  if dig then
   rake=-1
   for j,start in {1.54,2.04,2.48,2.91,4.02,4.58} do
    if t>start then rake=t-start near=if j%2==1 then -1 else 1 end
   end
  end
  local pulse=(t-hit+.58)/1.53
  for i,p in grains do
   local u=(rake-i*.006)/(if dig then .32 else .48)
   if active and call and pulse>0 and pulse<1 then
    local r=math.pi*2*i/12+.7*pulse
    local radius=2.25+.89*math.sin(r*4)
    local wave=math.sin(math.pi*pulse)
    p.Color=RGB(255,204,101) p.Material=Enum.Material.Neon
    p.Size=V(.06,.117,.06) p.Transparency=1-.77*wave
    p.CFrame=home*C(math.cos(r)*radius,.04+pulse*(1.68+(i%5)*.62),math.sin(r)*radius)*CFrame.Angles(r,0,r)
   elseif active and (dig or ambush or dash or swipe) and u>=0 and u<1 then
    p.Color=RGB(227,163,85) p.Material=Enum.Material.SmoothPlastic
    local r=i*2.4
    local size=(.06+.034*(i%4))*(1-u*u)*(if dig then .64 elseif ambush then 1.55 else .87)
    p.Size=V(size,size*.76,size*1.16)
    p.Transparency=.09+.91*u*u
    local x=if dig then near*.63+math.cos(r)*(.16+.36*u) else math.cos(r)*(.22+2.3*u)
    local y=.045+u*(1-u)*(1.3+.34*(i%5))*(if ambush then 2.5 else .92)
    local z=if dig then -2.47+u*(.8+.17*(i%5)) else -2.85+math.sin(r)*(.18+2.15*u)
    p.CFrame=home*C(x,y,z)*CFrame.Angles(u*7,r,u*4)
   elseif p.Transparency<1 then p.Transparency=1 end
  end
  local function line(p,a,b,thick,alpha)
   p.Size=V(thick,thick,(b-a).Magnitude+.018)
   p.CFrame=CFrame.lookAt((a+b)*.5,b)
   p.Transparency=alpha
  end
  local u=(t-hit+.185)/.47
  local w=(t-hit+.58)/1.53
  local arc=active and (dash or swipe or ambush) and u>=0 and u<1
  local circle=active and call and w>=0 and w<1
  for i,p in rays do
   if circle then
    local function point(j)
     local a=j*math.pi/12 local r=1.5+3*w
     return home*V(math.cos(a)*r,.045,math.sin(a)*r-.51)
    end
    line(p,point(i-1),point(i),.04,.98-.8*math.sin(math.pi*w))
   elseif arc then
    local lane=math.floor((i-1)/8)-1
    local function point(j)
     local v=j/8
     if ambush then return home*V(.33*lane+.16*math.sin(v*math.pi),.1+(1-v)*(3.6-u*2.6),-1.9-v*1.68-u) end
     if dash or k=="Heavy" then return home*V(lane*.37,.61+v*v*1.4+lane*.19,-.25-v*3.42-u*1.26) end
     local sign=if k=="Claw" then -1 else 1
     return home*V(sign*(1.6-v*2.2),2.7-v*1.52+lane*.18,-2.46-.83*math.sin(v*math.pi)-u)
    end
    local j=(i-1)%8
    line(p,point(j),point(j+1),.016+.102*math.sin(math.pi*(j+.5)/8)*math.sin(math.pi*u),.97-.91*math.sin(math.pi*u))
   elseif p.Transparency<1 then p.Transparency=1 end
  end
  if circle and not pack[1] then
   local source=m:FindFirstChildWhichIsA("MeshPart",true)
   for i=1,2 do
    local shell=source:Clone()
    shell.Name="Pack echo" shell.Anchored=true shell.CanCollide=false shell.CanTouch=false shell.CanQuery=false
    shell.CastShadow=false shell.TextureID="" shell.Color=RGB(215,126,46) shell.Material=Enum.Material.SmoothPlastic shell.Transparency=1
    local joints={}
    for _,b in shell:GetDescendants() do
     if b:IsA("Bone") and named[b.Name] then table.insert(joints,{b,named[b.Name].bone})
     elseif b:IsA("SurfaceAppearance") or b:IsA("JointInstance") or b:IsA("WeldConstraint") then b:Destroy() end
    end
    local rim=Instance.new("Highlight")
    rim.FillColor=RGB(230,134,38) rim.OutlineColor=RGB(255,201,98)
    rim.Adornee=shell rim.DepthMode=Enum.HighlightDepthMode.Occluded rim.Enabled=false rim.Parent=shell
    shell.Parent=stage pack[i]={shell,joints,home:ToObjectSpace(source.CFrame),rim}
   end
  end
  for i,row in pack do
   local p=row[1]
   if circle then
    local dir=if i==1 then 1 else -1
    local a=math.sin(math.pi*w)
    p.CFrame=home*C(dir*(1.74+1.5*a),.14+.13*a,1.9-1.46*w)*CFrame.Angles(0,-dir*.37,0)*row[3]
    for _,pair in row[2] do pair[1].Transform=pair[2].Transform end
    p.Transparency=1-.56*a
    row[4].Enabled=true row[4].OutlineTransparency=1-.8*a row[4].FillTransparency=1-.35*a
   else row[4].Enabled=false p.Transparency=1 end
  end
 end
 local function stopFX()
  if lions[2] then spells.stop(lions[2]) presence.release(lions[2]) end
 end
 close=function()
  if not close then return end
  close=nil opening=false
  run:UnbindFromRenderStep(stamp)
  if overlay then overlay:destroy() end ground:destroy()
  stopFX()
  for g in hidden do if g.Parent then g.Enabled=true end end
  if cam.Parent then cam.CameraType=oldView[1] cam.CFrame=oldView[2] cam.Focus=oldView[3] cam.FieldOfView=oldView[4] end
  api.slope=nil api.speed=nil api.play=nil api.angle=nil api.scrub=nil api.mode=nil api.skeleton=nil api.ground=nil api.sequence=nil
  gui:Destroy() stage:Destroy()
 end
 local ok,why=pcall(function()
  for i=1,2 do
   local m=template:Clone()
   m:SetAttribute("Asset",asset) m:SetAttribute("Species","jackal") m:SetAttribute("AnimalId",i)
   for _,obj in m:GetDescendants() do
    if obj:IsA("BasePart") then obj.CanQuery=false obj.CanTouch=false obj.CanCollide=false end
   end
   if i==1 then original=studio.build(m) else rigged=build(m,ground) end
   m.Name=if i==1 then "Current benchmark" else "Rigify bake"
   m:PivotTo(C(origin)) m.Parent=stage lions[i]=m
   m:SetAttribute("AimHeight",4.37)
   local color=if i==1 then blue else gold
   local accent=disc(10.95,-.21,color)
   pads[i]={disc(11.05,-.33,ink),accent,disc(10.8,-.058,RGB(72,96,101))}
   dishes[i]=disc(1.7,.08,RGB(145,107,56)) dishes[i].Transparency=1 dishes[i].Size=V(.176,1.7,1.7)
   waters[i]=disc(1.56,.135,RGB(72,169,202)) waters[i].Transparency=1
   foods[i]=disc(1.48,.17,RGB(192,99,61)) foods[i].Transparency=1 foods[i].Size=V(.14,1.48,1.48)
   local badge=box(root,0,0,212,30,ink,if i==1 then "01     CURRENT BENCHMARK" else "02     JACKAL    /    RIGIFY")
   badge.TextSize=13 badge.TextColor3=color badges[i]=badge
  end
  decode(initial or "walk")
 end)
 opening=false
 if not ok then api.close() error(why) end
 for _,g in pg:GetChildren() do
  if g:IsA("ScreenGui") and g.Enabled and (g.Name:match("^Stations") or g.Name=="BuildStamp" or g.Name=="IntroRing" or g.Name=="IntroSpot" or g.Name=="AnimationHub") then hidden[g]=true g.Enabled=false end
 end
 local bar=box(root,0,0,1190,138,ink)
 local head=box(root,0,0,777,44,ink)
 local title=box(head,8,3,282,38,nil,"JACKAL") title.TextSize=15 title.TextScaled=true
 local time=box(head,296,4,118,36,nil,"") time.TextColor3=sub time.Font=Enum.Font.Code
 local function leave()
  api.close() local h=require(f.AnimationHub) h.open() if h.choose then h.choose(asset) end
 end
 box(head,426,6,138,32,tile,"Animation hub",leave)
 box(head,572,6,96,32,tile,"Close",api.close)
 local slopeControl
 api.slope=function(v)
  if v then ground.mode=false end
  slope=if v then math.rad(7) else 0
  tag(slopeControl,if v then blue else tile,if v then ink else white)
 end
 slopeControl=box(head,676,6,93,32,tile,"Slope",function() api.slope(slope==0) end)
 local pause,speedBtn,compare,fxBtn
 local speedList={1,.5,.25,1.5}
 local tab,buttonsTab=1,{}
 local phaseText=box(root,0,0,193,26,ink,"") phaseText.TextColor3=gold phaseText.Visible=false
 local function selectTab(i)
  tab=i
  for _,b in buttons do b.Visible=false end
  for j,keys in tabs do
   if j==tab then tag(buttonsTab[j],blue,ink) else tag(buttonsTab[j],tile,sub) end
   if j==tab then
    for ix,k in keys do
     local b=buttons[k] b.Visible=true b.Position=UDim2.fromOffset(141+95*((ix-1)%11),51+40*math.floor((ix-1)/11))
    end
   end
  end
 end
 local cycleList,cyclePos
 local cycleButton
 local function sequenceOff()
  cycleList=nil
  if cycleButton then tag(cycleButton,tile,blue) cycleButton.Text="Sequence" end
 end
 local currentDelta,baseDelta=C(),C()
 local function play(k,at)
  if not lengths[k] then return end
  if not cycleList and k~=key and paused then paused=false pause.Text="Pause" end
  decode(k)
  local ref=refs[k] or k
  baseDelta=currentDelta
  changed=true
  from={} through=0 fade=if k=="hit" or k=="RecoilR" then .06 elseif ref=="attack" then .105 elseif ref=="Sleep" or ref=="Lie" or ref=="Wake" then .35 else .21
  if k=="Land" and key=="Jump" then through=1 end
  if key and (key=="Turn" or key=="Left" or key=="Right" or key=="Sharp") then fade=.62 end
  if key and (key=="Sleep" or key=="SleepCurl" or key=="die" or key=="Knockout") and k~="Wake" and k~="Rise" then fade=.62 end
  for j,keys in tabs do if table.find(keys,k) then selectTab(j) break end end
  if refs[k] then badges[1].Text="01    REF    /    "..string.upper(label(ref)) else badges[1].Text="01     CURRENT BENCHMARK" end
  if key then
   for _,m in {lions[1]} do for _,b in m:GetDescendants() do if b:IsA("Bone") then from[b]=b.Transform end end end
  end
  spells.stop(lions[2])
  key=k clock=at or 0 serial+=1
  book=if power[k] then P.of("jackal",nil,power[k]) else nil
  st=if book then P.STAGES[book.stage] else nil
  for i,m in lions do
   m:SetAttribute("PreviewWalk",ref=="walk" or ref=="Run" or ref=="Sprint")
   local place=table.find(order,ref)
   m:SetAttribute("BarnActivity",if place>=3 and place<=16 or ref=="Heavy" or ref=="Knockout" then ref else nil)
   dishes[i].Transparency=if ref=="Drink" or ref=="Eat" then 0 else 1
   waters[i].Transparency=if ref=="Drink" then .19 else 1
   foods[i].Transparency=if ref=="Eat" then 0 else 1
  end
  for n,b in buttons do
   if k==n then tag(b,gold,ink) elseif power[n] then tag(b,RGB(72,58,43),gold) else tag(b,tile,white) end
  end
  gui:SetAttribute("Clip",k)
  title.Text="JACKAL    /    "..(if book then book.title else buttons[k].Text)
 end
 api.play=function(k,t)
  sequenceOff()
  paused=false pause.Text="Pause"
  play(k,t)
 end
 api.angle=function(deg) angle=math.rad(deg) end
 api.scrub=function(t)
  paused=true clock=math.clamp(t,0,lengths[key]) through=1 pause.Text="Play"
 end
 for i,k in order do
  local b=box(bar,12+90*((i-1)%13),52+40*math.floor((i-1)/13),85,33,tile,labels[i],function() api.play(k) end)
  b.Name=k b.TextSize=if #labels[i]>12 then 10 else 13 b.TextWrapped=true b.Size=UDim2.fromOffset(89,33) buttons[k]=b
 end

 for j,n in {"Movement","Living","Combat"} do
  buttonsTab[j]=box(bar,12,49+(j-1)*26,119,23,tile,n,function() selectTab(j) end)
  buttonsTab[j].TextSize=13
 end
 local sequences={
  {"walk","Trot","Accel","Run","Sprint","Brake","Stop","Jump","Land","idle"},
  {"Alert","Sniff","Groom","Yawn","LieCurl","SleepCurl","Rise","Stretch","Drink","Shake","Drowsy"},
  {"Battle","attack","Claw","Heavy","Guard","RecoilR","pounce","flare","sunfall","win"}
 }
 api.sequence=function(i)
  if not i then sequenceOff() return end
  cycleList=sequences[i] cyclePos=1
  tag(cycleButton,blue,ink) cycleButton.Text="End auto"
  paused=false pause.Text="Pause" play(cycleList[1])
 end
 cycleButton=box(bar,1091,91,89,33,tile,"Sequence",function()
  api.sequence(if cycleList then nil else tab)
 end)
 cycleButton.TextSize=13 cycleButton.TextColor3=blue
 local groundButton
 api.ground=function(enabled)
  ground.mode=enabled if enabled then api.slope(false) end
  tag(groundButton,if enabled then blue else tile,if enabled then ink else white)
  if enabled and not table.find({"walk","Run","Sprint","Trot","Reverse"},key) then
   api.play("walk")
  end
 end
 groundButton=box(bar,951,10,99,33,tile,"Terrain",function() api.ground(not ground.mode) end)
 pause=box(bar,12,10,82,33,tile,"Pause",function()
  if paused and clock>=lengths[key]-.0001 then play(key,0) end
  paused=not paused pause.Text=if paused then "Play" else "Pause"
 end)
 speedBtn=box(bar,101,10,70,33,tile,"1x",function()
  rate=rate%#speedList+1 speed=speedList[rate] speedBtn.Text=tostring(speed).."x"
 end)
 api.speed=function(v) speed=v speedBtn.Text=tostring(v).."x" end
 api.mode=function(n)
  mode=n compare.Text=({"Side by side","Rigify only","Current only"})[mode]
  if mode==3 then stopFX() end
 end
 compare=box(bar,178,10,140,33,tile,"Rigify only",function() api.mode(mode%3+1) end)
 box(bar,325,10,76,33,tile,"Orbit  -",function() angle-=math.rad(22.5) end)
 box(bar,408,10,76,33,tile,"Orbit  +",function() angle+=math.rad(22.5) end)
 box(bar,491,10,78,33,tile,"Side",function() angle=math.pi/2 tilt=.085 zoom=1 end)
 box(bar,576,10,76,33,tile,"Zoom",function() zoom=if zoom==1 then .86 elseif zoom==.86 then 1.16 else 1 end)
 box(bar,659,10,78,33,tile,"Reset",function() angle=math.rad(61) tilt=.138 zoom=1 end)
 fxBtn=box(bar,744,10,90,33,tile,"FX on",function()
  fx=not fx fxBtn.Text=if fx then "FX on" else "FX off"
  stopFX() serial+=1
 end)
 local skeletonBtn
 api.skeleton=function(active)
  skeletonOn=active
  tag(skeletonBtn,if active then blue else tile,if active then ink else white)
 end
 skeletonBtn=box(bar,841,10,102,33,tile,"Skeleton",function() api.skeleton(not skeletonOn) end)
 local track=box(bar,1060,18,116,16,tile)
 local progress=box(track,0,0,1,16,gold)
 local pick=box(bar,1056,7,124,38,nil,"",function() end)
 pick.InputBegan:Connect(function(input)
  if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
   local u=math.clamp((input.Position.X-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
   api.scrub(lengths[key]*u)
  end
 end)
 local function smooth(x)
  x=math.clamp(x,0,1) return x*x*(3-2*x)
 end
 local function layout()
  local size=cam.ViewportSize local s=math.max(.22,math.min(1.26,size.X/1220,size.Y/700))
  scale.Scale=s local w,h=size.X/s,size.Y/s
  root.Size=UDim2.fromOffset(w,h)
  head.Position=UDim2.fromOffset((w-777)*.5,12)
  bar.Position=UDim2.fromOffset((w-1190)*.5,h-150)
  return w,h
 end
 cam.CameraType=Enum.CameraType.Scriptable
 play(initial or "idle")
 local lastFocus,lastHeight
 local function draw(dt)
  if not gui.Parent or not player:GetAttribute("Admin") or workspace.CurrentCamera~=cam then api.close() return end
  local w,h=layout()
  local ds=ground:advance(key,clock,if paused then 0 else math.min(dt,.1),speed)
  clock+=ds through+=dt
  if clock>=lengths[key] and not paused then
   local at=clock%lengths[key]
   if cycleList then
    cyclePos+=1
    if cyclePos>#cycleList then sequenceOff() play("idle",at)
    else play(cycleList[cyclePos],at) end
   elseif key=="walk" or key=="idle" or key=="Run" or key=="Sprint" or key=="Sleep" or key=="SleepCurl" or key=="Trot" or key=="Reverse" then
    clock=at serial+=1
   elseif key=="Jump" then play("Land",at)
   elseif key=="LieCurl" then play("SleepCurl",at)
   elseif key=="Lie" then play("Sleep",at)
   elseif key=="Land" or key=="Wake" or key=="Rise" then play("idle",at)
   elseif key=="Turn" or key=="Left" or key=="Right" or key=="Sharp" or key=="Knockout" or key=="die" then
    paused=true clock=lengths[key] pause.Text="Replay"
   else play(key,at) end
  end
  local ref=refs[key] or key
  local t,along,up=clock,0,0
  if refs[key] and key~="Claw" then t=clock/lengths[key]*lengths[ref] end
  local beats=timings[key]
  phaseText.Visible=beats~=nil
  if beats then
   phaseText.Position=UDim2.fromOffset(w*.5-96,62)
   for j,sec in beats do if sec<=clock then phaseText.Text=string.format("%02d    %s",j,stages[j]) end end
  end
  if st then
   along,up=P.travel(st,t,if st.path then math.max(0,17.2-11.2*(.5+(st.reach or 0))) else 0,6.2)
   if st.own then local hit=P.timing(book) t=if t<hit then t*st.own/hit else t-hit+st.own end
  elseif ref=="attack" then
   along=3.1*smooth((t-.24)/.18)*(1-smooth((t-.52)/.45))
  end
  local state=lions[1]:GetAttribute("BarnActivity")
  local anim=if st then st.clip elseif state then "idle" else ref
  local _,_,offset,tip,phase=original(if key=="flare" then "flare" else state or anim,t,anim)
  local blend=smooth(through/fade)
  local named=rigged(key,clock,if paused then 0 else dt,blend,changed)
  changed=false
  if from and blend<1 then
   for b,v in from do b.Transform=v:Lerp(b.Transform,blend) end
  else from=nil end
  local delta=C(0,up,-along)

  delta=baseDelta:Lerp(delta,blend)
  currentDelta=delta
  local combat=book~=nil or ref=="attack" or key=="magic"
  local drink=ref=="Drink" or ref=="Eat"
  local jump=key=="Jump" or key=="Land"
  local wide=if mode==1 then 2 else 1
  local extra=if combat then (if mode==1 then 2.8 elseif key=="flare" then 1.6 else 3.3) elseif jump then 3.9 elseif drink then 1 else 0
  local goal=math.max(10.8+extra,(12.7+extra)*wide*h/math.max(w,1))*zoom
  local focus=origin+V(0,2.82-goal*35/h,if drink then -.45 elseif ref=="Lie" or ref=="Sleep" or ref=="Wake" or key=="Rest" then -.31 else 0)+delta.Position*(if combat then .8 else .72)
  if jump then focus+=V(0,1.36,0) end
  if mode==2 and combat and key~="flare" then focus-=V(0,0,1.18) end
  local catch=1-math.exp(-dt*15)
  local height=if lastHeight then lastHeight+(goal-lastHeight)*catch else goal
  lastHeight=height
  focus=if lastFocus then lastFocus:Lerp(focus,catch) else focus lastFocus=focus
  local view=V(math.sin(angle),tilt,-math.cos(angle)).Unit
  local cf=CFrame.lookAt(focus+view*(height/(2*math.tan(math.rad(6)))),focus)
  cam.CameraType=Enum.CameraType.Scriptable cam.FieldOfView=12 cam.Focus=C(focus) cam.CFrame=cf
  wall.CFrame=C(origin-V(view.X,0,view.Z)*43)*CFrame.Angles(0,-angle,0)
  local factor=if mode==1 then math.min(.24,7.2/(height*w/math.max(1,h))) else 0
  local side=cf.RightVector*(height*w/h)*factor
  for i,m in lions do
   local visible=mode==1 or mode==2 and i==2 or mode==3 and i==1
   local sign=if i==1 then -1 else 1
   local centre=origin+side*sign
   if not visible then centre+=V(0,-250,0) end
   local badge=badges[i] badge.Visible=visible badge.Position=UDim2.fromOffset(if mode==1 then w*(.5+factor*sign)-106 else w*.5-335,66)
   if m:GetAttribute("AimAt")~=centre-V(0,0,17.2) then m:SetAttribute("AimAt",centre-V(0,0,17.2)) end
   local slopeFrame=C(centre)*CFrame.Angles(slope,0,0)
   m:PivotTo(slopeFrame*(if i==1 and (key=="Turn" or key=="Stop") and offset then offset else delta))
   if i==2 then ground:show(centre) end
   local tray=if combat then -2.95 elseif drink then -.28 elseif ref=="Lie" or key=="Rest" or ref=="Sleep" or ref=="Wake" or key=="Stretch" then -.28 else 0
   local function disk(part,x,y,z)
    part.CFrame=slopeFrame*C(x,y,z)*CFrame.Angles(0,0,math.pi*.5)
   end
   for j,pad in pads[i] do disk(pad,0,({-.33,-.21,-.058})[j],tray) end
   disk(dishes[i],0,.087,-3.32)
   disk(waters[i],0,.162,-3.32)
   disk(foods[i],0,.22,-3.32)
  end
  local drinkPhase=if key=="Drink" then (if clock<3.26 then 2.64 else 4.91) elseif key=="Sip" then 2.08 else nil
  for i,drop in drops do
   local u=if drinkPhase then (clock-drinkPhase-.046*i)/.32 else -1
   if u>=0 and u<1 and mode~=3 then
    drop.Position=waters[2].Position+V(.13+.10*math.sin(i*17)*(1+u),.055+(.22+.035*i)*(1-u*u),.26+.095*math.cos(i*7)+u*.07)
    drop.Transparency=.21+.74*u*u
   else drop.Transparency=1 end
  end
  accents(key,clock,named)
  if not overlay then overlay=require(script.Skeleton).new(lions[2],stage,named) end
  overlay:set(mode~=3 and skeletonOn) overlay:step()
  if fx and mode~=3 and not paused then
   presence.step(lions[2],if book then st.clip else ref,clock,ds,phase,serial,if book then book.impact/book.fps else nil, "Dust",origin.Y)
   if book then -- Custom pack and strike effects above.
   elseif anim=="magic" then spells.step(lions[2],named,serial,t)
   elseif anim=="attack" then spells.step(lions[2],named,serial,t,true) end
  end
  if ground.active then phaseText.Visible=true phaseText.Position=UDim2.fromOffset(w*.5-96,62) phaseText.Text=string.format("%.1f studs/s",if paused then 0 else math.abs(ground.velocity)) end
  time.Text=string.format("%.2f / %.2f",clock,lengths[key])
  progress.Size=UDim2.new(clock/lengths[key],0,1,0)
 end
 run:BindToRenderStep(stamp,Enum.RenderPriority.Camera.Value+24,function(dt)
  local success,err=pcall(draw,dt)
  if not success then api.close() warn("Jackal preview",err) end
 end)
end
return api
