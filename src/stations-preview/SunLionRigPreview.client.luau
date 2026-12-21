if not game:GetService("RunService"):IsStudio() then return end
local function preview()
if not game:GetService("RunService"):IsStudio() then return end
-- Lion motion study. Standalone preview only. No production dependencies beyond reading the portrait models and existing clips.
local V,C,A=Vector3.new,CFrame.new,CFrame.Angles
local sin,cos,pi,rad=math.sin,math.cos,math.pi,math.rad
local tau=2*pi
local function smooth(x)
 x=math.clamp(x,0,1)
 return x*x*(3-2*x)
end
local function bump(t,a,b,c)
 return smooth((t-a)/(b-a))*(1-smooth((t-b)/(c-b)))
end
local function rig(m)
 local bones={}
 for _,b in m:GetDescendants() do
  if b:IsA("Bone") then
   local rest,up=b.CFrame,b.Parent
   while up:IsA("Bone") do rest=up.CFrame*rest up=up.Parent end
   local cf=m.PrimaryPart.CFrame:ToObjectSpace(up.CFrame)*rest
   bones[b.Name]={p=cf.Position,b=b,r=cf.Rotation,inv=cf.Rotation:Inverse()}
  end
 end
 return bones
end
-- Independent control bones under the neutral root part, outside the weighted mesh.
local function controls(m,r)
 local base=Instance.new("Bone")
 base.Name="Controls" base.Parent=m.PrimaryPart
 for _,n in {"body","head","chest","tail","foot_fl","foot_fr","foot_bl","foot_br","leg_fl","leg_fr","leg_bl","leg_br"} do
  local b=Instance.new("Bone") b.Name="Goal_"..n b.CFrame=C(r[n].p) b.Parent=base
  r[n].goal=b
 end
end
local function align(a,b)
 local cross=a:Cross(b)
 if cross.Magnitude<1e-6 then return CFrame.identity end
 return CFrame.fromAxisAngle(cross.Unit,math.atan2(cross.Magnitude,a:Dot(b)))
end
local phases={fl=0,br=.25,fr=.5,bl=.75}
local function pose(r,id,mode,t,len)
 local h=r.leg_fl.p.Y
 local function joint(name,x,y,z,p,parent)
  local j=r[name]
  parent=parent or CFrame.identity
  if not j then return parent end
  local move=C(p or Vector3.zero)*A(rad(x),rad(y),rad(z))
  if j.goal then j.goal.Transform=move move=j.goal.Transform end
  j.b.Transform=j.inv*move*j.r
  return parent*C(j.p)*move*C(-j.p)
 end
 local u=math.clamp(t/len,0,1)
 local function hold(a,b,c,d) return smooth((u-a)/(b-a))*smooth((d-u)/(d-c)) end
 local fore=hold(0,.16,.84,1)
 local rear=hold(.075,.265,.77,.94)
 local settleHead=hold(.17,.34,.72,.85)
 local drink=hold(.055,.24,.78,.95)
 local sip=drink*(.5+.5*cos((t-1.35)*tau/.72))
 local rest=mode=="Rest"
 local drinking=mode=="Drink"
 local w=t*tau/4.8
 local lift,travel,pitch,twist,bank,nod,look,swipe,other,curl,sway,air,fold,reach=0,0,0,0,0,0,0,0,0,0,0,0,0,0
 local walking=mode=="Walk" or mode=="Run"
 local run=mode=="Run"
 local phase=t/len%1
 local stride=if run then 44.9/(4*h) else 21.08/(4*h)
 local power=mode=="Signature" or mode=="Ultimate"
 local side=if id==2 or id==4 then -1 else 1
 local tailTime=t*tau/4.8
 if mode=="Idle" then
  local glance=bump(u,.12,.33,.67)
  lift=.014*sin(w*2)
  pitch=.85*sin(w*2-.4)
  look=side*(21*glance-6*bump(u,.68,.8,.98))
  nod=2*sin(2*w-.8)+3*glance-4*bump(u,.46,.51,.58)
  bank=1.2*sin(w)
  sway=.02*sin(w)
  tailTime=w
  curl=18*bump(u,.68,.78,1)
 elseif walking then
  local q=phase*tau
  lift=if run then -.04-.105*cos(q-1.2) else -.036-.035*cos(2*q-.7)
  pitch=if run then 6*sin(q-.4) else 1.55*sin(2*q+.7)
  twist=if run then 0 else 2.4*sin(q)
  bank=if run then 1.4*sin(q) else 2.5*cos(q)
  sway=.042*cos(q)
  nod=-pitch*.84+(if run then -8 else -3)
  tailTime=q
  curl=if run then 16 else 4
 elseif mode=="Hit" then
  local f=bump(u,0,.21,1)
  travel=-.18*f lift=-.115*f pitch=6*f bank=-6*f
  nod=12*f-7*bump(u,.2,.52,.94) look=-17*f curl=-26*f
 elseif mode=="Fall" then
  local sink=smooth((u-.18)/.48)
  local roll=smooth((u-.35)/.45)
  lift=-.56*sink+.045*bump(u,.68,.75,.86)
  pitch=6*bump(u,0,.13,.38)-9*bump(u,.14,.35,.62)
  bank=-74*roll sway=.46*roll fold=sink
  nod=-15*sink look=19*roll curl=-17*sink
 elseif mode=="Victory" then
  local k=bump(u,.03,.33,.92)
  pitch=16*k nod=19*k+2*sin(t*19)*k look=12*k*sin(t*4)
  swipe=32*k other=26*k curl=21*k
 elseif mode=="Rest" or mode=="Groom" or mode=="Drink" or mode=="Stretch" or mode=="Sit" or mode=="Greet" or mode=="Stalk" then
  local k=smooth(u*5)*smooth((1-u)*5)
  local breathe=sin(w*1.6)
  if mode=="Rest" then
   lift=-.67*rear+.012*breathe*rear
   pitch=-16*(fore-rear)-1.8*settleHead
   nod=-16*fore-12*settleHead+1.4*breathe
   look=14*settleHead bank=2*settleHead
   twist=2*rear curl=8*rear tailTime=t*.74
  elseif mode=="Sit" or mode=="Groom" then
   lift=-.58*k pitch=20*k nod=-17*k+2*breathe
   look=k*(if mode=="Sit" then 22*sin(t*1.45) else -28)
   if mode=="Groom" then
    nod-=k*(20+7*sin(t*8)) swipe=k*39 reach=-10*k
   end
  elseif mode=="Drink" then
   lift=-.18*fore-.036*drink pitch=-12*fore-1.2*sip nod=-43*drink-7*sip
   look=2*sin(t*2)*drink curl=8*fore travel=.075*drink
  elseif mode=="Stretch" then
   pitch=-16*k lift=-.115*k travel=-.27*k nod=16*k curl=33*k
   swipe=36*k other=36*k
  elseif mode=="Stalk" then
   walking=true phase=t/1.35%1 stride=.85
   lift=-.27*k pitch=-5*k nod=6*k sway=.06*sin(phase*tau) curl=-22*k
  else
   lift=.03*sin(t*6)*k bank=5*sin(t*5)*k
   look=26*k nod=k*(9+5*sin(t*6)) swipe=k*33 curl=k*29
   tailTime=t*6
  end
 elseif mode=="Flare" or mode=="Magic" then
  local charge=bump(t,0,.55,.93)
  local roar=bump(t,.59,.92,1.6)
  pitch=-6*charge+10*roar lift=-.14*charge
  nod=4*charge+17*roar+sin(30*t)*roar*2
  curl=28*charge-13*roar swipe=15*roar other=10*roar
  travel=.12*roar
 elseif mode=="Pounce" or mode=="Sunfall" then
  local big=mode=="Sunfall"
  local hit=if big then 82/24 else 19/24
  local start=if big then 2.9 else .42
  local back=if big then 5.06 else 1.26
  local stop=if big then 5.54 else 1.75
  local charge=bump(t,start-.42,start-.13,start+.06)
  local fly=bump(t,start,(start+hit)*.5,hit)
  local paw=bump(t,start-.03,hit-.115,hit)
  local land=bump(t,hit-.06,hit+.064,hit+.37)
  local retreat=bump(t,back,(back+stop)*.5,stop)
  local settle=bump(t,stop-.035,stop+.055,stop+.24)
  local roar=if big then bump(t,.18,.9,1.31) else 0
  local stomp=if big then bump(t,1.12,1.31,1.6) else 0
  local finish=if big then bump(t,hit+.12,4.14,5) else 0
  if big and t>=1.45 and t<2.9 then
   walking=true run=true phase=(t-1.45)*3/1.45%1
   local k=bump(t,1.45,2.3,2.9)
   pitch=5*sin(phase*tau)*k lift=-.08*k*cos(phase*tau)
  end
  pitch+=21*roar-6*charge+8*fly-5*land+8*finish-7*retreat-4*settle
  lift+=-.17*charge-.16*land-.15*stomp-.13*settle
  nod=16*roar-9*fly+14*finish+2*sin(20*t)*finish
  swipe=43*roar+72*paw+32*retreat
  other=37*roar+56*fly+27*retreat
  curl=23*roar-18*fly+12*retreat
  reach=side*9*paw
  fold=0
  air=0
  if not walking then phase=fly+retreat end
 else
  local load=bump(t,0,.22,.4)
  local swing=bump(t,.19,.37,.57)
  local land=bump(t,.34,.48,.9)
  lift=-.13*load-.095*land travel=-.13*load+.38*land
  pitch=-6*load+6*swing-4*land
  twist=-9*load+13*land bank=-5*load+6*land
  nod=6*load-13*land look=16*load-14*land
  swipe=78*swing-12*land other=10*swing
  reach=14*swing-24*land curl=18*load-17*land
 end
 local body=joint("body",pitch,twist,bank,V(sway,lift+air,-travel)*h)
 local spine=joint("spine",if run then -pitch*.65 else pitch*.18,-twist*.72,-bank*.22,nil,body)
 local chest=joint("chest",if run then -pitch*.4 else 0,-twist*.38,0,nil,spine)
 joint("neck1",nod*.38,look*.32,0,V(0,if drinking then -1.2*drink-.45*sip elseif rest then -1.31*settleHead else 0,if rest then -.24*settleHead else 0))
 joint("head",nod*(if r.neck1 then .62 else 1),look*(if r.neck1 then .68 else 1),-bank*.43+(if rest then 18*settleHead else 0))
 for suffix,offset in phases do
  local front=suffix:sub(1,1)=="f"
  local left=suffix:sub(2)=="l"
  local paw=if front then (if left then swipe else other) else 0
  local z,y=0,0
  if walking then
   local ph=(phase+(if run then (if front then .04 else .52)+(if left then 0 else .12) else offset))%1
   local stance=if run then .36 else .61
   if ph<stance then z=(ph-stance*.5)*stride
   else
    local k=(ph-stance)/(1-stance)
    z=(.5-smooth(k))*stance*stride
    y=(if run then .32 else .17)*sin(pi*k)^2
   end
  end
  local hip=r["leg_"..suffix].p
  local grip=if mode=="Rest" or mode=="Fall" or (not front and (mode=="Sit" or mode=="Groom")) then 0 else 1
  if mode=="Sunfall" or mode=="Pounce" then grip=if walking then 1 else 1-smooth(phase*2) end
  if front then grip*=1-smooth(math.abs(paw)/15) end
  local foot=r["foot_"..suffix]
  local a,b=0,0
  if foot then
   local knee=r["lower_"..suffix].p
   local parent=if front then chest else body
   local v=parent:PointToObjectSpace(foot.p+V(0,(y+air)*h,(z-travel*.78)*h))-hip
   local top,low=knee-hip,foot.p-knee
   local function size(p) return math.sqrt(p.Y^2+p.Z^2) end
   local function angle(p) return math.atan2(-p.Z,-p.Y) end
   local l1,l2=size(top),size(low)
   local d=math.clamp(size(v),math.abs(l1-l2)+.001,l1+l2)
   local alpha=math.acos(math.clamp((d*d+l1*l1-l2*l2)/(2*d*l1),-1,1))
   local beta=math.acos(math.clamp((d*d+l2*l2-l1*l1)/(2*d*l2),-1,1))
   local bend=if front then -1 else 1
   a=math.deg(angle(v)+bend*alpha-angle(top))
   b=math.deg(angle(v)-bend*beta-angle(low))-a
  else
   a=math.deg(math.asin(math.clamp(-z,-.95,.95)))-pitch
  end
  if mode=="Rest" then
   local k=if front then fore else rear
   a=a*(1-k)+k*(if front then 79 else 63)
   b=b*(1-k)+k*(if front then -18 else 27)
  elseif (mode=="Sit" or mode=="Groom") and not front then
   local k=smooth(u*5)*smooth((1-u)*5)
   a=a*(1-k)+48*k b=b*(1-k)+38*k
  elseif (mode=="Pounce" or mode=="Sunfall") and not front and not walking then
   a-=phase*38 b+=phase*15
  end
  if not front then
   a-=math.min(1,air*2)*38
   b+=math.min(1,air*2)*12
  end
  a=a*(1-fold)+fold*(if front then 54 else 39)+paw
  b=b*(1-fold)-paw*.45
  local shoulder=V(0,0,0)
  joint("leg_"..suffix,a,if paw>10 then reach else 0,if front then -reach*.45 else 0,if not foot then V(0,h*y,0) else nil)
  joint("lower_"..suffix,b,0,0)
  joint("foot_"..suffix,-a-b-pitch+18*y+20*paw/64,0,0)
  if grip>0 then
   local parent=if front then chest else body
   local l,k,f=r["leg_"..suffix],r["lower_"..suffix],foot
   local goal=f.p+V(if drinking and front then (if left then -.48 else .48)*fore else 0,y*h,z*h)
   f.goal.Transform=C(goal-f.p)
   local dest=f.goal.CFrame.Position+f.goal.Transform.Position
   local v1,v2=k.p-hip,f.p-k.p
   local u1,u2=v1.Magnitude,v2.Magnitude
   local aim=parent:PointToObjectSpace(dest)-hip
   shoulder=V(0,0,math.clamp(aim.Z*.32,-.49,.49))
   local reachVec=aim-shoulder
   local excess=math.max(0,reachVec.Magnitude-u1-u2+.035)
   shoulder+=reachVec.Unit*math.min(excess,.45)
   l.goal.Transform=C(shoulder)
   local v=aim-l.goal.Transform.Position
   local dist=math.clamp(v.Magnitude,.05,u1+u2-.001)
   local dir=v.Unit
   local pole=V(if left then -.17 else .17,0,if front then 1 else -1)
   local along=(u1*u1-u2*u2+dist*dist)/(2*dist)
   local hinge=dir*along+(pole-dir*pole:Dot(dir)).Unit*math.sqrt(math.max(0,u1*u1-along*along))
   local upper=align(v1,hinge)
   local lower=align(v2,dir*dist-hinge)
   local sole=(parent.Rotation*lower):Inverse()*A(-y*.85,0,0)
   for bone,move in {[l]=C(shoulder)*upper,[k]=upper:Inverse()*lower,[f]=sole} do
    bone.b.Transform=bone.b.Transform:Lerp(bone.inv*move*bone.r,grip)
   end
  end
 end
 for j=1,4 do
  local q=tailTime-(j-1)*.81
  if rest then q=.25*q+1.2+.05*sin(t*3-j) end
  joint(if j==1 then "tail" else "tail"..j,-curl*(if j==1 then .68 else .15)+4*sin(q), (if j==1 then 13 else 7)*sin(q)+twist*.4,0)
 end
end
local player=game.Players.LocalPlayer
local pg=player:WaitForChild("PlayerGui")
local rs=game:GetService("RunService")
local client=player.PlayerScripts:WaitForChild("StationsClient")
local spells=require(client.Spells)
local books=require(game.ReplicatedStorage.Shared.PowerFlipbooks)
local folder=game.ReplicatedStorage:WaitForChild("Portraits")
local src=folder:WaitForChild("creature_lion_sun_forge",25)
local enemy=folder:WaitForChild("foe_knight_heavy_forge",25)
assert(src and enemy,"Waiting for portraits")
local old=pg:FindFirstChild("SolarTheatre")
if old then old:Destroy() task.wait(.1) end
local world=Instance.new("Folder") world.Name="SolarTheatre" world.Parent=workspace
local O=V(0,1750,0)
local function item(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in props do o[k]=v end
 o.Parent=parent return o
end
local function part(pos,size,col,mat)
 return item("Part",world,{Anchored=true,CanCollide=false,CanQuery=false,CanTouch=false,Size=size,CFrame=C(O+pos),Color=Color3.fromHex(col),Material=mat or Enum.Material.SmoothPlastic})
end
local function circle(pos,w,h,col,mat)
 local p=part(pos,V(h,w,w),col,mat)
 p.Shape=Enum.PartType.Cylinder p.CFrame*=A(0,0,pi/2) return p
end
local function actor(source)
 local m=source:Clone()
 m:SetAttribute("Asset",source.Name)
 for _,p in m:GetDescendants() do if p:IsA("BasePart") then p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false end end
 m.Parent=world m:PivotTo(C(O))
 return m,rig(m)
end
local lion,r=actor(src)
controls(lion,r)
local foe,fr=actor(enemy)
local bones={}
for n,j in r do bones[n]={bone=j.b,turn=j.r} end
local H=lion:GetExtentsSize().Y
local floor=part(V(0,-2,0),V(300,3,300),"916041",Enum.Material.Sand)
local arena=circle(V(0,-.36,0),89,.72,"b68252",Enum.Material.Sandstone)
local ring=circle(V(0,.01,0),77,.04,"e7af61")
local core=circle(V(0,.04,0),76,.05,"bf905d",Enum.Material.Sand)
local rng=Random.new(313)
for i=1,44 do
 local a=tau*i/44
 local d=rng:NextNumber(58,95)
 local v=V(cos(a),0,sin(a))
 if v.Z>.42 then continue end
 local h=rng:NextNumber(12,48)
 local cf=C(O+v*d)*A(.08,a,.06)
 for j=1,3 do
  local p=part(Vector3.zero,V(24-j*2,h/(j+1),27-j*2),({"824635","ac6243","cf8858"})[j],Enum.Material.Sandstone)
  p.CFrame=cf*C(0,h*({.16,.56,.81})[j],0)*A(0,j*.07,0)
 end
 if i%3==0 and v.Z<.32 then
  local q=v*49
  part(q+V(0,6,0),V(1.6,13,1.6),"664432")
  for j=-1,1 do
   circle(q+V(j*5,15-math.abs(j)*3,0),14,3,"5d883e")
   circle(q+V(j*5,16.6-math.abs(j)*3,0),11,1.4,"92ad46")
  end
 end
end
for i=1,32 do
 local a=i*tau/32
 local p=part(V(cos(a)*40,.07,sin(a)*40),V(1.15,.13,1.15),"fed482")
 p.CFrame*=A(0,pi/4+a,0)
end
local pond=circle(V(12,.14,-1),13,.14,"379fad",Enum.Material.Glass)
local wave=circle(V(7.55,.26,0),2,.05,"93f6ff")
local rings={}
for i=1,24 do rings[i]=part(Vector3.zero,V(.1,.03,.06),"a4f6ff") end
local flash=item("Highlight",foe,{Adornee=foe,DepthMode=Enum.HighlightDepthMode.Occluded,FillColor=Color3.fromHex("ffae42"),OutlineColor=Color3.fromHex("ffe0ad"),Enabled=false})
local claws={}
for i=1,3 do claws[i]=part(Vector3.zero,V(.08,1,1),"ffdb76",Enum.Material.Neon) end
local fx={}
for i=1,19 do fx[i]=part(Vector3.zero,V(.25,.25,.25),if i%2==0 then "ff983b" else "ffda70",Enum.Material.Neon) end
local actions={
 {"Pounce","Solar Pounce",2,1},{"Flare","Solar Flare",3.5,2},{"Sunfall","Sunfall",6,3},
 {"Attack","Claw strike",.95},{"Magic","Magic",1.6},{"Hit","Hit reaction",.4},{"Fall","Defeat",1.2},{"Victory","Victory",1.6},
 {"Idle","On watch",4.8},{"Walk","Walk",3.4},{"Run","Sprint",2.24},{"Stalk","Stalk",4.05},
 {"Stretch","Stretch",3.2},{"Sit","Sit",4.2},{"Groom","Groom",4.5},{"Drink","Drink",4.4},{"Rest","Sleep",6},{"Greet","Greeting",3.8}
}
local gui=item("ScreenGui",pg,{Name="SolarTheatre",DisplayOrder=9900,IgnoreGuiInset=true,ResetOnSpawn=false})
local dark,gold,white=Color3.fromHex("141721"),Color3.fromHex("ffc355"),Color3.fromHex("fff1da")
local function ui(kind,x,y,w,h,text)
 local o=item(kind,gui,{Size=UDim2.fromScale(w,h),Position=UDim2.fromScale(x,y),BackgroundColor3=dark,BackgroundTransparency=.09,BorderSizePixel=0})
 if text then
  o.Text=text o.Font=Enum.Font.GothamBold o.TextScaled=true o.TextColor3=white
  item("UITextSizeConstraint",o,{MaxTextSize=18})
  item("UICorner",o,{CornerRadius=UDim.new(0,8)})
 end
 return o
end
local title=ui("TextLabel",.086,.029,.325,.056,"SUN LION")
title.TextColor3=gold
local status=ui("TextLabel",.42,.029,.227,.056,"")
local bars={}
local track=ui("Frame",.033,.806,.934,.007)
local fill=item("Frame",track,{Size=UDim2.fromScale(0,1),BackgroundColor3=gold,BorderSizePixel=0})
local marker=item("Frame",track,{Size=UDim2.new(0,3,3,0),BackgroundColor3=white,BorderSizePixel=0})
local function button(x,y,w,text,fn)
 local o=ui("TextButton",x,y,w,.056,text)
 o.Activated:Connect(fn) return o
end
local cam=workspace.CurrentCamera
local prevCam,prevCF,prevFov=cam.CameraType,cam.CFrame,cam.FieldOfView
local hidden={}
for _,v in pg:GetChildren() do
 if v:IsA("ScreenGui") and v.Enabled and (v.Name:find("^Stations") or v.Name=="BuildStamp" or v.Name:find("^Intro")) then hidden[v]=true v.Enabled=false end
end
local closed=false
local function close()
 if closed then return end closed=true
 rs:UnbindFromRenderStep("SunLionReel")
 spells.stop(lion)
 world:Destroy() if not foe.Parent then foe:Destroy() end
 for v in hidden do if v.Parent then v.Enabled=true end end
 cam.CameraType=prevCam cam.CFrame=prevCF cam.FieldOfView=prevFov
end
gui.Destroying:Connect(close)
local idx,time,rate,auto,paused,serial,angle=1,0,1,true,false,0,1
local function choose(n)
 spells.stop(lion)
 idx=n time=0 serial+=1 paused=false
 local a=actions[n]
 title.Text="SUN LION   •   R2    /    "..string.upper(a[2])
 for j,b in bars do
  b.BackgroundColor3=if n==j then gold else dark
  b.TextColor3=if n==j then dark else white
 end
 local battle=n<=8
 arena.Color=Color3.fromHex(if battle then "986746" else "688641")
 core.Color=Color3.fromHex(if battle then "c1976a" else "729445")
 core.Material=if battle then Enum.Material.Sand else Enum.Material.Grass
 ring.Color=if battle then gold else arena.Color
 pond.Transparency=if n==16 then .1 else 1
 foe.Parent=if n<=5 then world else nil
end
for j,a in actions do
 bars[j]=button(.033+((j-1)%9)*.1045,.832+math.floor((j-1)/9)*.071,.098,if a[4] then string.rep("★",j).."  "..a[2] else a[2],function() auto=false choose(j) end)
end
local pause=button(.656,.029,.071,"Pause",function() paused=not paused end)
local speed=button(.734,.029,.055,"1×",function() rate=if rate==1 then .5 elseif rate==.5 then .25 else 1 end)
local cycle=button(.796,.029,.06,"Auto",function() auto=not auto end)
button(.863,.029,.053,"View",function() angle=angle%3+1 end)
button(.923,.029,.056,"Close",function() if not foe.Parent then foe:Destroy() end gui:Destroy() end)
local scrub=ui("TextButton",.033,.787,.934,.04,"")
scrub.BackgroundTransparency=1
scrub.InputBegan:Connect(function(key)
 if key.UserInputType==Enum.UserInputType.MouseButton1 or key.UserInputType==Enum.UserInputType.Touch then
  choose(idx) paused=true
  time=actions[idx][3]*math.clamp((key.Position.X-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
 end
end)
choose(1)
local function render(dt)
 local a=actions[idx]
 local mode,len=a[1],a[3]
 if not paused then time+=math.min(dt,.09)*rate end
 if time>len+(if idx<=8 then .75 else .3) then
  choose(if auto then idx%#actions+1 else idx)
  return
 end
 local t=math.min(time,len)
 local book=if a[4] then books.of("lion","sun_lion",idx) else nil
 local stage=if book then books.STAGES[book.stage] else nil
 local hit=if book then book.impact/book.fps elseif idx==4 then .44 elseif idx==5 then .92 else nil
 local elapsed=if hit then time-hit else -1
 local impact=elapsed>=0 and elapsed<.42
 local power=idx<=3
 local target=if idx==4 then 6 elseif idx<=5 then 19 else 0
 local x,y=if idx==4 then -6 elseif idx<=5 then -19 else 0,0
 local yaw=-pi/2
 local clip=t
 if stage then
  local along,up=books.travel(stage,t,29,H)
  x+=along y=up
  if stage.own then clip=if t<hit then t*stage.own/hit else t-hit+stage.own end
 elseif mode=="Walk" then x=(t/len-.5)*21.08
 elseif mode=="Run" then x=(t/len-.5)*44.9
 elseif mode=="Stalk" then x=(t/len-.5)*11
 elseif mode=="Greet" then yaw=-2.45
 end
 local base=O+V(x,.07+y,0)
 local aim=O+V(target,.07,0)
 lion:PivotTo(C(base)*A(0,yaw,0))
 lion:SetAttribute("AimAt",aim) lion:SetAttribute("AimHeight",9.1)
 lion:SetAttribute("StageT",clip)
 local key=if stage then stage.clip elseif idx==4 then "attack" elseif idx==5 then "magic" else mode
 lion:SetAttribute("Anim",key)
 if (time>len and idx<=5) or (mode=="Flare" and clip>1.6) then pose(r,1,"Idle",0,4.8)
 else pose(r,1,mode,clip,if mode=="Walk" then .85 elseif mode=="Run" then .56 else len) end
 if idx<=5 then
  local recoil=bump(elapsed,0,.11,.58)
  foe:PivotTo(C(aim+V(recoil*2.9,.7*recoil,0))*A(0,pi/2,0)*A(-.28*recoil,0,.08*recoil))
  flash.Enabled=elapsed>=0 and elapsed<.13
  if (power or idx==5) and time<=len then
   local effect=if key=="magic" then nil else key
   local drew=spells.step(lion,bones,serial,clip,effect)
   gui:SetAttribute("Effect_"..key,drew)
  else spells.stop(lion) end
 end
 for j,p in claws do
  local k=(elapsed+.12)/.235
  if idx==4 and k>0 and k<1 then
   p.Transparency=1-sin(k*pi)*.92
   p.Size=V(.14,6*sin(k*pi)+.15,.17)
   p.CFrame=C(aim+V(-2+j*.67,8-7*k,2))*A(0,0,.74)
  else p.Transparency=1 end
 end
 for j,p in fx do
  if impact then
   local k=elapsed/.42
   local d=2+(j%4)
   p.Transparency=k*k
   p.CFrame=C(aim+V(cos(j*2.4)*k*10,4+sin(j*1.4)*k*d+6*k-7*k*k,sin(j*2.4)*k*7))*A(j,2*k,j*.6)
   p.Size=V(.18,.75*(1-k)+.1,.18)
  else p.Transparency=1 end
 end
 wave.Transparency=1
 for _,p in rings do p.Transparency=1 end
 if mode=="Drink" and t>1.35 and t<3.82 then
  local k=((t-1.35)/.72)%1 local radius=.13+1.5*k
  for j,p in rings do
   local a=j*tau/24
   p.Size=V(.047,.025,radius*.27)
   p.CFrame=C(O+V(7.55,.237,0))*A(0,a,0)*C(radius,0,0)
   p.Transparency=.18+.82*k
  end
 end
 local wide=idx<=5
 local focus=if wide then V(0,if power then 9.5 else 5,0) else V(x+(if mode=="Drink" then 3 elseif mode=="Rest" then 1 else 0),if mode=="Rest" or mode=="Fall" or mode=="Drink" then 2.1 else 3.7,0)
 local dist=if power then 57 elseif idx==4 then 32 elseif idx==5 then 48 else 29
 if power and angle==1 then
  local push=if idx==3 then bump(t,0,.72,1.95) elseif idx==2 then bump(t,0,.56,1.31) else 0
  focus+=V(-18*push,0,0)
  dist-=18*push
  if idx==3 then
   local k=bump(t,3.37,3.98,5.22)
   focus+=V(12*k,-2*k,0) dist-=16*k
  end
 end
 local az=if angle==1 then (if wide then .13 else .64+.15*sin(t*.95)) elseif angle==2 then 0 else (if wide then -.55 else 1.24)
 local shake=if impact then (.32-elapsed*.75)*(if power then 1 else .48) else 0
 local at=O+focus
 local eye=at+V(sin(az),if angle==3 then .4 else .17,cos(az))*dist
 cam.CameraType=Enum.CameraType.Scriptable
 cam.FieldOfView=math.clamp(41*math.max(1,1.95/cam.ViewportSize.X*cam.ViewportSize.Y),41,85)
 cam.CFrame=CFrame.lookAt(eye,at+V(sin(t*79)*shake,cos(t*92)*shake,0))
 fill.Size=UDim2.fromScale(t/len,1)
 marker.Visible=hit~=nil
 marker.Position=UDim2.fromScale((hit or 0)/len,-1)
 status.Text=if impact then "IMPACT   /   "..string.format("%.2f s",hit) else string.format("%.2f  /  %.2f s     %s",t,len,if hit then "HIT  "..string.format("%.2f",hit) elseif idx<=8 then "BATTLE" else "RANCH")
 status.TextColor3=if impact then gold else white
 pause.Text=if paused then "Play" else "Pause"
 speed.Text=tostring(rate).."×" cycle.Text=if auto then "Auto" else "Loop"
end
rs:BindToRenderStep("SunLionReel",Enum.RenderPriority.Last.Value,function(dt)
 if closed then return end
 local ok,err=pcall(render,dt)
 if not ok then warn("SolarTheatre: "..tostring(err)) close() gui:Destroy() end
end)

end
game:GetService("UserInputService").InputBegan:Connect(function(input,used)
 if used or input.KeyCode~=Enum.KeyCode.K then return end
 local g=game.Players.LocalPlayer.PlayerGui:FindFirstChild("SolarTheatre")
 if g then g:Destroy() else preview() end
end)