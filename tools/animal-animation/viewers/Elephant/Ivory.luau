-- Regular elephant, local showcase effects only. Every pose can be sought
-- directly, with no delayed callbacks, physics objects or particle history.
local Ivory = {}
Ivory.__index = Ivory
local V,C,A = Vector3.new,CFrame.new,CFrame.Angles
local sin,cos,pi,abs = math.sin,math.cos,math.pi,math.abs
local TAU = 2*pi
local X,Y,Z = Vector3.xAxis,Vector3.yAxis,Vector3.zAxis
local neon,slate = Enum.Material.Neon,Enum.Material.Slate
local rgb = Color3.fromRGB
local pearl,gold,saffron = rgb(255,246,206),rgb(255,190,85),rgb(249,117,38)
local ice,cyan,azure = rgb(225,255,255),rgb(80,232,255),rgb(34,132,255)
local rock,clay,ash = rgb(92,68,66),rgb(158,105,70),rgb(62,48,51)
local tones = {pearl,gold,saffron,ice,cyan,azure}
local colors = {}
for _,ink in tones do colors[ink]=ColorSequence.new(ink) end
local fade = {}
for i=0,32 do fade[i]=NumberSequence.new(i/32) end

local function sat(x) return math.clamp(x,0,1) end
local function smooth(x)
 x=sat(x)
 return x*x*(3-2*x)
end
local function gate(t,a,b,c,d) return smooth((t-a)/(b-a))*(1-smooth((t-c)/(d-c))) end
local function unit(t) return V(cos(t),0,sin(t)) end
local function node(self,key)
 local n=self.named[key]
 return self.basis*(n.bone.TransformedWorldCFrame*n.offset)
end
local function part(folder,class,name)
 local p=Instance.new(class)
 p.Name=name
 p.Anchored=true
 p.CastShadow=false
 p.CanCollide=false
 p.CanTouch=false
 p.CanQuery=false
 p.Transparency=1
 p.Size=V(.04,.04,.04)
 p.Parent=folder
 return p
end
local function bank(folder,kind,count,name)
 local r=table.create(count)
 for i=1,count do
  local p=part(folder,kind,name)
  if name=="Plasma" then p.Shape=Enum.PartType.Ball end
  r[i]=p
 end
 return r
end
local function show(p,frame,size,ink,alpha,material)
 p.Size=size
 p.Material=material or neon
 p.Color=ink
 p.CFrame=frame
 p.Transparency=sat(alpha)
end
local function ball(self,pos,r,ink,alpha)
 if r<.01 then return end
 self.nb+=1
 show(self.balls[self.nb],self.root*C(pos),V(2*r,2*r,2*r),ink,alpha)
end
local function chip(self,frame,size,ink,alpha,material)
 self.nw+=1
 show(self.shards[self.nw],self.root*frame,size,ink,alpha,material)
end
local function fissure(self,p,q,w,color,alpha)
 local d=q-p
 if d.Magnitude<.014 or w<.004 then return end
 self.nr+=1
 show(self.cracks[self.nr],self.root*CFrame.lookAt((p+q)*.5,q),V(w,.026,d.Magnitude+w*.44),color,alpha)
end
local function tangent(p,d)
 local x=d.Unit
 local up=if abs(x.Y)>.97 then Z else Y
 return CFrame.fromMatrix(p,x,up:Cross(x).Unit)
end
local function arc(self,p,q,h,k,w0,w1,ink,alpha)
 -- h and k point in the direction of travel at both ends.
 if alpha>=.997 or h.Magnitude<.0001 or k.Magnitude<.0001 then return end
 self.na+=1
 local b=self.strokes[self.na]
 b.Attachment0.CFrame=tangent(p,h)
 b.Attachment1.CFrame=tangent(q,k)
 b.CurveSize0=h.Magnitude
 b.CurveSize1=k.Magnitude
 b.Width0=w0
 b.Width1=w1
 b.Color=colors[ink]
 b.Transparency=fade[math.floor(sat(alpha)*32+.5)]
 b.Enabled=true
end
local function ring(self,frame,r,w,ink,alpha,cut)
 if r<.04 or alpha>.995 then return end
 -- Four circular Bezier spans. A little negative space keeps the
 -- orbiting filaments distinct from the solid stomp fronts.
 local span=pi*.5-(cut or 0)
 local h=r*4/3*math.tan(span*.25)
 for i=0,3 do
  local a=i*pi*.5
  local b=a+span
  arc(self,frame*(unit(a)*r),frame*(unit(b)*r),
   frame:VectorToWorldSpace(unit(a+pi*.5)*h),frame:VectorToWorldSpace(unit(b+pi*.5)*h),
   w,if cut then w*.08 else w,ink,alpha)
 end
end
local function burst(self,pos,time,count,r,hot,cool)
 if time<0 or time>=1 then return end
 local a=smooth(time)
 for i=1,count do
  local angle=i*2.39996
  local dir=V(cos(angle),sin(angle),-.25-.72*sin(i*17.21)).Unit
  local h=.42+.56*abs(sin(i*4.21))
  local p=pos+dir*r*h*(.13+time*(2-time))
  local q=1-a
  local s=r*(.011+.019*h)*q+.007
  chip(self,CFrame.lookAt(p,p-dir)*A(0,0,angle),V(s,s*1.72,math.max(.018,r*h*.32*q)),if i%3==0 then hot else cool,a)
 end
end

-- Rest-axis differences were measured from the two independently
-- sculpted tips. Never mirror one side onto the other.
local function tusk(self,key,delta)
 local n=self.named[key]
 return node(self,key)*(n.turn:Inverse()*delta)
end
local function sweep(self,key,t,hit)
 local power=key=="pounce"
 local heavy=key=="Heavy"
 local reverse=key=="Claw"
 local sign=if reverse then -1 else 1
 local v=gate(t,hit-.25,hit-.025,hit+.076,hit+.38)
 local a=sat((t-hit+.24)/.52)
 local force=if power then 1 else if heavy then .78 else .48
 local left=tusk(self,"TuskL",V(.1594,-.729,-4.28))
 local right=tusk(self,"TuskR",V(.041,.031,-4.28))
 for i=1,2 do
  local p=if i==1 then left else right
  local lead=(i==1)==reverse
  local strength=if not lead or power or heavy then 1 else .42
  local s=force*strength
  local travel=(.42+.58*s)*(.51+.49*v)
  local side=if i==1 then -1 else 1
  local reach=if heavy then V(1.1*side,-2.55,4.9)
   else V(6.25*sign,if reverse or power then -2.16 else 1.18,2.25)
  local wing=if heavy then V(-.15*side,1.32,-2.65) else V(-2.43*sign,if reverse or power then .87 else -.35,-1.21)
  local far=p+reach*travel
  local into=if heavy then V(-.54*side,.91,-1.49) else V(-.81*sign,.28,-2.61)
  local width=(.17+.46*s)*v
  local taper=math.max(.004,width*.018)
  arc(self,far,p,into*travel,wing*travel,taper,width,gold,.12+.62*(1-v))
  arc(self,far+Y*.078,p+Y*.04,into*travel,wing*travel,taper,width*.38,pearl,.07+.75*(1-v))
  if power or heavy then
   local off=Y*(.43+.29*a)
   arc(self,far-off*.52,p-off,into*travel,wing*travel,.004,.134*v,saffron,.23+.63*(1-v))
   arc(self,far+off,p+off*.6,into*travel,wing*travel,.004,.066*v,pearl,.34+.64*(1-v))
  end
  ball(self,p,.073+.145*v*s,pearl,1-.88*v)
  if power or heavy or not lead then
   burst(self,p,(t-hit+.026)/.32,if power then 11 else 7,2.74*s,pearl,gold)
  end
 end
 if heavy or power then
  local u=sat((t-hit+.032)/.39)
  local center=(left+right)*.5-Z*.37
  ring(self,C(center)*A(1.26,0,.14),1.3+4.65*u,.155*(1-u)+.009,pearl,.21+.79*u,.14)
 end
end

local function orb(self,t,hit)
 local power=smooth((t-.48)/.90)
 local u=sat((t-hit)/.68)
 local a=gate(t,.30,.86,hit+.58,hit+.8)
 local r=(.18+1.27*power)*(.95+.05*cos((t-hit)*17))*(1-.26*u)
 -- Draw the seed out of the ground, then lift it with the actual trunk
 -- opening. The lower limit protects the orbital rings during the scoop.
 local tip=tusk(self,"TrunkTip",V(0,.748,.15))
 local source=V(-.08,1.4,-12.9):Lerp(tip+V(0,.7*power,-2.5),smooth((t-.93)/.2))
 source=V(source.X,math.max(source.Y,r*1.45+.08),source.Z)
 -- Packed flare sample 68 of 168 at 34/24 s. A fixed release lets the
 -- shot travel independently of recoil and keeps timeline scrubs exact.
 local launch=V(-.062,9.320348,-14.431274)
 local flight=V(0,1.8*u-5.2*u*u,-13.8*u)
 local pos=if t<=hit then source else launch+flight
 local spin=t*3.55+u*2
 if u<1 then
  ball(self,pos,r*.49,ice,1-.98*a)
  ball(self,pos,r*.86,cyan,1-.48*a)
  ball(self,pos,r*1.15,azure,1-.25*a)
  ring(self,C(pos)*A(.83,spin,.43)*A(0,spin,0),r*1.27,.136,cyan,1-.94*a,.12)
  ring(self,C(pos)*A(-.66,-spin*.76,-.63)*A(0,-spin,0),r*1.39,.102,gold,1-.91*a,.085)
  if u==0 then
   local gap=pos-tip
   arc(self,tip,pos,gap*.36+Y*.23,gap*.36-Y*.23,.106,.21,cyan,1-a*.79*smooth((t-.88)/.17))
   for i=1,8 do
    local j=(i*.618-t*1.25)%1
    local d=V(cos(spin+i*2.4),sin(spin+i*2.4),.36*cos(i*4))
    local p=pos+d*r*(1+j*.86)
    ball(self,p,.025+.068*(1-j),ice,1-.84*a*sin(j*pi))
   end
  else
   local tail=V(0,(10.4*u-1.8)*.39,5.38)*sat(7*u)
   for i=-1,1 do
    local h=X*i*.44
    arc(self,pos+tail+h,pos+h*r,-tail*.34+h,-tail*.38-h,.015,if i==0 then .43 else .127,if i==0 then cyan else ice,1-.72*a)
   end
  end
 end
 local shock=sat((t-hit)/.37)
 if shock>0 and shock<1 then
  ring(self,C(launch)*A(1.39,0,0),1.23+3.54*shock,.19*(1-shock),cyan,.17+.83*shock,.12)
 end
 local det=(t-hit-.68)/.36
 if det>=0 and det<1 then
  local endPos=launch+flight
  burst(self,endPos,det,16,4,ice,cyan)
  ring(self,C(endPos)*A(1.42,0,.25),1+4*det,.18*(1-det),azure,.16+.84*det,.15)
 end
end

local function fault(self,step,age)
 local main=step==2
 local radius=if main then 13.5 else 7.8
 local untilFade=if main then 1.58 else 1.35
 if age<-.35 or age>=untilFade then return end
 local f=node(self,if main then "foot_fr" else "foot_fl").Position
 local center=V(f.X,.055,f.Z)
 if age<0 then
  local charge=smooth(1+age/.35)
  ring(self,C(center)*A(0,age*4,0),1.67-.46*charge,.106,if main then gold else pearl,1-.71*charge,.34)
  return
 end
 local fadeOut=smooth((age-.57)/(untilFade-.57))
 local pulse=math.exp(-age*6)
 for n=0,1 do
  local p=(age-.122*n)/(if main then .88 else .68)
  if p>=0 and p<1 then
   local size=1.04+radius*(1-(1-p)^2)
   local dir=if main then 1 else -1
   ring(self,C(center+Y*(.079+.087*n))*A(0,dir*p*.67,0),size,(.067+.266*(1-p))*(1-.5*n),
    if n==0 then gold else pearl,.1+.9*p,if n==0 then .034 else .23)
  end
 end
 local count=if main then 8 else 5
 for i=1,count do
  local theta=TAU*(i+.19*step)/count+.21*sin(i*16)
  local radiusI=radius*(.48+.44*abs(sin(i*4.139)))
  local axis=unit(theta)
  local cross=axis:Cross(Y)
  local p=center+axis*.36
  for j=1,4 do
   local progress=sat(age*16-(j-1)*.87)
   if progress<=0 then break end
   local side=sin(i*14.13+j*7.715)
   local q=center+axis*(radiusI*j*.25)+cross*(side*radiusI*.119)
   local width=(.069+.163*(1-j*.19))*(if main then 1 else .72)*(1-.76*fadeOut)
   local stop=p:Lerp(q,progress)
   fissure(self,p,stop,width,if j<3 and pulse>.19 then pearl else gold,.065+.935*fadeOut)
   if j==2 and progress==1 then
    local off=cross*(if i%2==0 then -1 else 1)
    local tip=q+(axis*.08+off*.16)*radiusI
    local branch=sat(age*11-1.67)
    fissure(self,q,tip:Lerp(q,1-branch),width*.60,saffron,.12+.88*fadeOut)
    fissure(self,tip,tip+(off*.06+axis*.137)*radiusI*sat(age*11-2.67),width*.3,gold,.2+.8*fadeOut)
   end
   p=q
  end
 end
 for i=1,(if main then 19 else 12) do
  local theta=i*2.39996+step*1.37
  local speed=abs(sin(i*11.741))
  local life=.38+.52*speed
  local k=(age-.035*(i%4))/life
  if k>=0 and k<1 then
   local s=(.18+.44*abs(cos(i*7.24)))*(if main then 1 else .71)
   local height=(if main then 4.6 else 2.99)*(.25+.75*speed)
   local p=center+unit(theta)*(1.17+(.29+.38*speed)*radius*k)+Y*(s*.61+height*4*k*(1-k))
   local cf=C(p)*A(k*8.2+theta,theta*2,-k*6.6)
   local shade=if i%4==0 then clay elseif i%3==0 then ash else rock
   chip(self,cf,V(s*.81,s,s*1.45),shade,smooth((k-.71)/.29),slate)
   if i%2==0 then
    chip(self,cf*C(0,.13*s,-.74*s),V(s*.28,s*.20,s*.61),gold,smooth(k))
   end
  end
 end
end

local function trumpet(self,t,hit)
 local tip=node(self,"TrunkTip").Position
 for i=0,2 do
  local u=(t-hit+.068-i*.126)/.61
  if u>=0 and u<1 then
   local pos=tip+V(0,.22+u*2.6,-.75-6.5*u)
   ring(self,C(pos)*A(1.18,0,0)*A(0,u*1.4+i*.4,0),.45+2.19*u,.115*(1-.58*u),
    if i==1 then gold else pearl,.2+.8*u,.16)
  end
 end
end

local hits={attack=.42,Claw=.42,Heavy=.92,pounce=19/24,flare=34/24,sunfall=82/24,magic=.92}
local function hide(bank,last,used)
 for i=used+1,last do bank[i].Transparency=1 end
end

function Ivory.new(model,stage,named)
 local folder=Instance.new("Folder")
 folder.Name="Ivory"
 local anchor=part(folder,"Part","Curves")
 local strokes=table.create(16)
 for i=1,16 do
  local a,b=Instance.new("Attachment"),Instance.new("Attachment")
  a.Parent=anchor
  b.Parent=anchor
  local beam=Instance.new("Beam")
  beam.Attachment0=a
  beam.Attachment1=b
  beam.FaceCamera=true
  beam.Segments=12
  beam.LightInfluence=0
  beam.LightEmission=.49
  beam.Enabled=false
  beam.Parent=anchor
  strokes[i]=beam
 end
 return setmetatable({
  model=model,stage=stage,named=named,folder=folder,anchor=anchor,strokes=strokes,
  balls=bank(folder,"Part",11,"Plasma"),
  cracks=bank(folder,"Part",78,"Vein"),
  shards=bank(folder,"WedgePart",46,"Ejecta"),
  na=0,nb=0,nr=0,nw=0,
 },Ivory)
end

function Ivory:step(key,clock,enabled)
 if not self.folder then return end
 local hit=hits[key]
 local t=clock or 0
 local active=enabled and hit
 if active then
  local before,after=.25,.38
  if key=="sunfall" then before,after=.77,1.58
  elseif key=="flare" then before,after=hit-.30,1.045
  elseif key=="magic" then before,after=.068,.8 end
  active=t>=hit-before and t<=hit+after
 end
 if not active then
  if self.folder.Parent then self.folder.Parent=nil end
  return
 end
 local a,b,r,w=self.na,self.nb,self.nr,self.nw
 self.na,self.nb,self.nr,self.nw=0,0,0,0
 self.root=self.model:GetPivot()
 self.basis=self.root:Inverse()
 self.anchor.CFrame=self.root
 if key=="sunfall" then
  fault(self,1,t-hit+.42)
  fault(self,2,t-hit)
 elseif key=="flare" then orb(self,t,hit)
 elseif key=="magic" then trumpet(self,t,hit)
 else sweep(self,key,t,hit) end
 for i=self.na+1,a do self.strokes[i].Enabled=false end
 hide(self.balls,b,self.nb)
 hide(self.cracks,r,self.nr)
 hide(self.shards,w,self.nw)
 if not self.folder.Parent then self.folder.Parent=self.stage end
end

function Ivory:destroy()
 if self.folder then self.folder:Destroy() self.folder=nil end
end
return Ivory
