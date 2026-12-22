-- In-place travel test. Coordinates are measured from the elephant's pivot.
-- The strip moves by the same displacement used for stance locking.
local Ground={}
Ground.__index=Ground
local V,C=Vector3.new,CFrame.new
local gait={walk={.5,32/48,3.08},Trot={.75,.6,3.12},Run={1.2,.55,3.22},Sprint={4/3,.5,3.36},Reverse={2/4.5,37/54,-2.21}}
local function height(z)
 return .324+.179*math.sin(z*.604)+.092*math.cos(z*1.235)
end
local function surface(z)
 local i=math.floor(z)
 local a,b=height(i),height(i+1)
 return a+(b-a)*(z-i),math.atan(a-b)
end
function Ground.new(stage,names)
 local ids={}
 for i,n in names do ids[n]=i end
 return setmetatable({ids=ids,stage=stage,mode=false,active=false,total=0,locks={},tiles={}},Ground)
end
function Ground:advance(k,t,dt,mult)
 local tag=gait[k]
 self.active=self.mode and tag~=nil
 if self.key~=k then self.locks={} self.key=k self.head=nil end
 self.blend=math.clamp((self.blend or 0)+(if self.active then 1 else -1)*dt*6,0,1)
 if not self.active then
  if next(self.locks) then self.locks={} end
  if self.folder then self.folder.Parent=nil end
  return dt*mult
 end
 local nominal=(tag[1]*tag[3])/tag[2]
 local velocity=nominal*mult
 local travel=velocity*dt
 self.total+=travel self.velocity=velocity
 self.stage:SetAttribute("TrackDistance",self.total)
 return travel/nominal
end
function Ground:show(centre)
 if not self.active then return end
 if not self.folder then
  local folder=Instance.new("Folder") folder.Name="Rolling terrain"
  for i=-10,10 do
   local p=Instance.new("Part") p.Name="Rise" p.Anchored=true p.CastShadow=false
   p.CanCollide=false p.CanQuery=false p.CanTouch=false p.Material=Enum.Material.SmoothPlastic
   p.Parent=folder self.tiles[i]=p
  end
  self.folder=folder
 end
 self.folder.Parent=self.stage
 local whole=math.floor(self.total)
 for i,p in self.tiles do
  local lo=i-whole
  local h0,h1=height(lo)*self.blend,height(lo+1)*self.blend
  p.Size=V(10,.47,math.sqrt(1+(h1-h0)^2)+.011)
  p.Color=if lo%5==0 then Color3.fromRGB(89,142,119) else Color3.fromRGB(72,118,106)
  p.CFrame=C(centre+V(0,(h0+h1)*.5,lo+.5+self.total))*CFrame.Angles(math.atan(h0-h1),0,0)*C(0,-.235,0)
 end
end
function Ground:solve(q,key,at,dt)
 if not self.active then return end
 local ix=self.ids
 local function add(name,y)
  local i=ix[name] q[i]=q[i]+V(0,y,0)
 end
 local hips=surface(5.50-self.total)
 local chest=surface(-1.26-self.total)
 local back=(.65*hips+.35*chest)*self.blend
 local front=(.76*chest+.24*hips)*self.blend
 local mid=(front+back)*.5
 for _,n in {"body","tail","tail2","tail3","tail4","leg_bl","leg_br"} do add(n,back) end
 for _,n in {"spine","RibL","RibR","Thorax","Lumbar"} do add(n,mid) end
 for _,n in {"leg_fl","leg_fr","ScapulaL","ScapulaR","BladeL","BladeR","chest"} do add(n,front) end
 -- Let the neck absorb abrupt changes in shoulder height without separating the ruff.
 self.head=self.head or front
 self.head+=(front-self.head)*(1-math.exp(-dt*9))
 local gaze=math.clamp(self.head,front-.145,front+.145)
 for _,n in {"ear_l","ear_r","TuskL","TuskR","trunk1","TrunkA","trunk2","TrunkB","trunk3","TrunkC","trunk4","TrunkD","TrunkTip","neck1","Atlas","head","Jaw","Muzzle","BrowL","BrowR","RuffL","RuffR","Crest","Bib","EarL","EarR"} do add(n,gaze) end
 for _,d in {"fl","fr","bl","br"} do
  local fore=d:sub(1,1)=="f"
  local foot=ix["foot_"..d]
  local pad=q[foot].Position
  local rise=pad.Y-.625
  local anchor=self.locks[d]
  local fast=key=="Sprint" or key=="Run"
  local limit=if fast then .43 else .18
  if rise<.016 and not anchor then anchor=pad.Z-self.total self.locks[d]=anchor end
  if rise>.092 then self.locks[d]=nil anchor=nil end
  local w=math.clamp(1-(rise-.018)/.074,0,1)
  w=w*w*(3-2*w)
  local z=if anchor then math.clamp(anchor+self.total-pad.Z,-limit,limit)*w else 0
  self.stage:SetAttribute("Contact_"..d,anchor~=nil and w>.998)
  local floor,angle=surface(pad.Z+z-self.total)
  local nextY=surface(pad.Z+z-self.total-math.clamp(self.velocity*.095,-1.35,1.35))
  local lift=floor+math.max(0,nextY-floor)*(1-w)*.75
  local pitch=math.clamp(angle,-.18,.18)*(.5+.5*w)*self.blend
  local y=lift*self.blend+math.abs(pitch)*.6
  local delta=C(pad+V(0,y,z))*CFrame.Angles(pitch,0,0)*C(-pad)
  for _,prefix in {"foot_","Toe_","Cuff_"} do
   local id=ix[prefix..d] q[id]=delta*q[id]
  end
  local socket=ix["leg_"..d]
  local knee=ix["lower_"..d]
  local reach=q[foot].Position-q[socket].Position
  if reach.Magnitude>5.6 then
   q[socket]+=reach.Unit*math.min(.25,reach.Magnitude-5.6)
  end
  q[knee]+=V(0,(if fore then front else back)*.53+y*.47,z*.45)
  local hinge=ix[(if fore then "Wrist_" else "Hock_")..d]
  q[hinge]+=V(0,.21*(if fore then front else back)+.79*y,z*.78)
 end
end
function Ground:destroy()
 if self.folder then self.folder:Destroy() end
end
return Ground
