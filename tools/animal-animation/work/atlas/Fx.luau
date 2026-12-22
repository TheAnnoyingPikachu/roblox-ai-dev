-- Hand directed effects for the private creature viewer.
-- Coordinates use fractions of the fitted height. Rewinding evaluates the same
-- geometry from the same pose and clock, including during paused scrub.
local Fx = {}
Fx.__index = Fx
local V,C,A=Vector3.new,CFrame.new,CFrame.Angles
local X,Y,Z=Vector3.xAxis,Vector3.yAxis,Vector3.zAxis
local sin,cos,abs,pi=math.sin,math.cos,math.abs,math.pi
local tau=2*pi
local white=Color3.fromRGB(255,251,229)
local dark=Color3.fromRGB(31,22,47)
local stone=Color3.fromRGB(84,66,62)
local neon,soft=Enum.Material.Neon,Enum.Material.SmoothPlastic
local plain,sphere,wedge=Enum.PartType.Block,Enum.PartType.Ball,Enum.PartType.Wedge
-- Key light, fill light, ambient cue, first, second and third powers
local cues={
 cheetah={"88eaff","ffe59c","breeze","swipe","volley","surge"},
 cheetah_dino={"a1ef85","ff9542","scale","swipe","volley","surge"},
 cheetah_hurricane={"70faff","b099ff","orbit","vortex","vortex","storm"},
 cheetah_lightning={"f5ff70","64b9ff","static","zap","chain","surge"},
 cheetah_thunder={"89b6ff","d09dfa","static","swipe","storm","blast"},
 elephant={"62eaff","ffc671","breathe","tusk","orb","quake"},
 elephant_dino={"ffbd76","f6faf3","scale","tusk","spikes","quake"},
 elephant_frost={"a2f9ff","6da8ff","frost","tusk","wave","quake"},
 elephant_ocean={"5aefff","1888ff","water","tusk","wave","vortex"},
 elephant_sahara={"ffca75","ff8240","sand","tusk","vortex","quake"},
 elephant_war={"ffc563","e84143","scale","tusk","howl","quake"},
 flamingo={"ffa0ae","ffda8d","plumage","kick","volley","wings"},
 flamingo_dino={"a6f68c","ffd577","scale","kick","volley","wings"},
 flamingo_frost={"b5fcff","95a6ff","frost","swipe","wings","freeze"},
 flamingo_peacock={"49ffdb","9282ff","crown","swipe","fan","crown"},
 flamingo_phoenix={"ff7b37","ffe660","ember","volley","wings","rebirth"},
 flamingo_thunderbird={"c084ff","ffe782","static","howl","quake","storm"},
 giraffe={"ffc268","fff2ce","breathe","kick","beam","rain"},
 giraffe_acacia={"b9ef64","ffe483","leaf","swipe","grow","tree"},
 giraffe_amber={"ff8c29","ffe576","glint","smash","blast","swipe"},
 giraffe_diamond={"86f9ff","f7bcff","glint","swipe","cage","shatter"},
 giraffe_dino={"a0ffad","ff8940","scale","kick","beam","rain"},
 jackal={"ffbb6f","6ee7e2","breathe","bite","pack","surge"},
 jackal_dino={"ffd359","b1d76a","scale","bite","swipe","pack"},
 jackal_ocean={"86fbf7","3675ff","water","bite","howl","wave"},
 jackal_odin={"8eeaff","c7bbff","glyph","beam","ravens","storm"},
 jackal_pharaoh={"ffcb50","54ffeb","glyph","bite","crown","pack"},
 jackal_sphinx={"ffc974","b994ef","glyph","bite","vortex","swipe"},
 jackal_zeus={"fff176","8aabff","static","bite","zap","storm"},
 lion={"ffc765","fff0ad","breathe","swipe","howl","smash"},
 lion_dino={"b6ff84","ff9559","scale","swipe","howl","smash"},
 lion_moon={"b9c7ff","f3abff","moon","swipe","rain","eclipse"},
 lion_ocean={"55fff6","5498fa","water","swipe","howl","wave"},
 lion_sahara={"ffd58c","fe8547","sand","swipe","howl","vortex"},
 lion_shadow={"a184ff","483174","smoke","bite","swipe","echo"},
 lion_sun={"ffb932","ff754a","ember","swipe","blast","rain"},
 meerkat={"ffd95d","89f1e9","breathe","jab","orb","quake"},
 meerkat_blackhole={"b56eff","51c8ff","orbit","orb","pull","eclipse"},
 meerkat_dino={"cff06d","ff8644","scale","jab","blast","quake"},
 meerkat_star={"ffe984","5ceeff","orbit","surge","rain","comet"},
 meerkat_storm={"7bff9d","b986ff","static","beam","tractor","saucer"},
 rhino={"edaa62","ffe699","dust","smash","beam","surge"},
 rhino_crystal={"77e5ff","d293ff","glint","spikes","beam","shatter"},
 rhino_dino={"aec36a","ffbb60","scale","smash","quake","surge"},
 rhino_earth={"db934e","ffe87f","dust","spikes","quake","split"},
 rhino_lava={"ff6229","ffca3b","ember","smash","erupt","crater"},
 rhino_ocean={"41e8ff","5c92ff","water","smash","beam","wave"},
 rhino_sahara={"ffc865","ef8941","sand","smash","beam","split"},
 tortoise={"8ef0bc","ffe593","dust","vortex","blast","smash"},
 tortoise_dino={"ffaf50","bcff83","scale","vortex","blast","smash"},
 tortoise_gemshell={"ea94ff","72deff","glint","smash","blast","shatter"},
 tortoise_island={"6cffe8","87de52","leaf","smash","wave","breaker"},
 tortoise_mesa={"ffa650","ffda90","sand","surge","spikes","split"},
 tortoise_sahara={"f2d586","f58245","sand","vortex","spikes","rain"},
 tortoise_woodland={"c9e881","57d885","leaf","volley","grow","tree"},
}

local opacity={}
for i=0,32 do opacity[i]=NumberSequence.new(i/32) end
local function cap(a) return math.clamp(a,0,1) end
local function smooth(a)
 a=cap(a)
 return a*a*(3-2*a)
end
local function unit(n) return V(cos(n),0,sin(n)) end
local function createPart(parent,name)
 local o=Instance.new("Part")
 o.Name=name o.Anchored=true o.CastShadow=false o.CanCollide=false o.CanTouch=false o.CanQuery=false
 o.Size=V(.02,.02,.02) o.Transparency=1 o.Parent=parent
 return o
end
local function piece(s,kind,cf,w,h,l,col,alpha,mat)
 if alpha>=.996 or math.min(w,h,l)<.00035 or s.count>=64 then return end
 s.count+=1
 local p=s.pool[s.count]
 if not p then
  p=createPart(s.folder,"Grit")
  s.pool[s.count]=p
 end
 p.Shape=kind p.Color=col p.Material=mat or neon
 p.CFrame=s.root*(cf.Rotation+cf.Position*s.h)
 p.Size=V(w,h,l)*s.h
 p.Transparency=cap(alpha)
end
local function dot(s,p,r,col,alpha,mat)
 piece(s,sphere,C(p),r,r,r,col,alpha,mat)
end
local function line(s,p,q,w,col,alpha,mat)
 local d=q-p
 if d.Magnitude<.0005 then return end
 piece(s,plain,CFrame.lookAt((p+q)*.5,q,if abs(d.Unit.Y)>.97 then Z else Y),w,w,d.Magnitude+.18*w,col,alpha,mat)
end
local function tangent(p,x)
 x=x.Unit
 return CFrame.fromMatrix(p,x,(if abs(x.Y)>.96 then Z else Y):Cross(x).Unit)
end
local function stroke(s,p,q,dp,dq,w0,w1,col,alpha)
 if alpha>=.98 or s.lines>=24 or dp.Magnitude<1e-5 or dq.Magnitude<1e-5 then return end
 s.lines+=1
 local b=s.beams[s.lines]
 if not b then
  b=Instance.new("Beam") b.Name="Ink"
  local a,c=Instance.new("Attachment"),Instance.new("Attachment")
  a.Parent=s.holder c.Parent=s.holder b.Attachment0=a b.Attachment1=c
  b.Enabled=false b.FaceCamera=true b.LightEmission=.4 b.LightInfluence=0 b.Segments=12
  b.Parent=s.holder s.beams[s.lines]=b
 end
 if not s.colors[col] then s.colors[col]=ColorSequence.new(col) end
 b.Attachment0.CFrame=tangent(p*s.h,dp)
 b.Attachment1.CFrame=tangent(q*s.h,dq)
 b.CurveSize0=dp.Magnitude*s.h b.CurveSize1=dq.Magnitude*s.h
 b.Width0=w0*s.h b.Width1=w1*s.h
 b.Transparency=opacity[math.round(cap(alpha)*32)]
 b.Color=s.colors[col] b.Enabled=true
end
local function loop(s,cf,r,w,col,alpha,cut)
 if r<.003 or w<.0006 then return end
 local da=pi/2-(cut or 0)
 local h=4/3*r*math.tan(da*.25)
 for i=0,3 do
  local a=i*pi*.5
  stroke(s,cf*(unit(a)*r),cf*(unit(a+da)*r),cf:VectorToWorldSpace(unit(a+pi*.5)*h),
   cf:VectorToWorldSpace(unit(a+da+pi*.5)*h),w,if cut then w*.07 else w,col,alpha)
 end
end
local function bolt(s,p,q,w,alpha,n,seed)
 local last=p
 local delta=q-p
 for i=1,n do
  local u=i/n
  local flicker=seed+i*10.751
  local a=delta.Magnitude*math.sin(pi*u)*.085
  local x=p+delta*u+V(cos(flicker),sin(flicker),sin(flicker*.37))*a
  line(s,last,x,w,if i%3==1 then white else s.a,alpha)
  if i==3 or i==6 then line(s,x,x+delta*.12+X*(cos(flicker)*a*1.5),w*.56,s.b,alpha+.14) end
  last=x
 end
end
local function burst(s,at,u,r,n)
 if u<0 or u>=1 then return end
 for i=1,n do
  local a=i*2.39996
  local dir=V(cos(a),sin(a),.71*sin(17.13*i)-.25).Unit
  local reach=(.56+.43*abs(cos(i*15.39)))*r
  local p=at+dir*reach*(.09+u*(2-u))-Y*(r*.53*u*u)
  local v=reach*(.187*(1-u)+.026)
  if p.Y>.02 then
   piece(s,wedge,CFrame.lookAt(p,p-dir,if abs(dir.Y)>.99 then Z else Y)*A(0,0,a),v*.19,v*.35,v,if i%3==1 then s.a else s.b,u*u)
  end
 end
end
local function node(s,name,fallback)
 local cf=s.pose[name]
 return if cf then cf.Position/s.h else fallback
end
local function ambient(s,t)
 local style=s.cue[3]
 local chest,head,mid=s.chest,s.head,s.mid
 local crest=node(s,"Crest",head+Y*.12)
 local rear=node(s,"body",mid)
 if style=="breathe" then return end
 if style=="static" then
  local u=(t*.44+.138)%1
  if u<.26 then
   local f=1-.92*sin(u/.26*pi)
   local a=node(s,"EarL",head)-X*.076
   bolt(s,a,chest-X*.23,.007,f,6,math.floor(t*16))
   bolt(s,node(s,"RibR",mid)+X*.12,rear+X*.21,.005,f,5,math.floor(t*18))
  end
 elseif style=="moon" then
  local p=crest+V(0,.168+.023*sin(2*t),0)
  stroke(s,p+V(-.027,.061,0),p+V(.035,-.048,0),V(-.077,-.05,.062),V(.087,-.023,-.06),.003,.017,s.a,.09)
  stroke(s,p+V(.035,-.048,0),p+V(.054,.017,0),V(.043,.011,.019),V(.012,.019,-.016),.017,0,s.b,.15)
 elseif style=="orbit" then
  local origin=mid:Lerp(chest,.54)
  local plane=C(origin)*A(.36,.02*t,.22)
  for i=1,7 do
   local a=t*(1.37+.15*(i%2))+i*2.4
   local p=plane*(unit(a)*(.305+.055*sin(i*6.1)))
   dot(s,p,.014+i*.001,if i%2==0 then s.b else s.a,.14)
  end
  if s.k=="meerkat_blackhole" then loop(s,plane*A(0,-1.73*t,0),.325,.009,s.a,.5,.61) end
  return
 elseif style=="glyph" or style=="crown" then
  local p=crest+Y*(.154+.026*sin(t*1.8))
  loop(s,C(p)*A(.27,t,.14),.121,.011,s.a,.23,.27)
  for i=1,3 do
   local v=p+unit(i*tau/3-t)*.12
   piece(s,plain,C(v)*A(0,t+.7*i,.785),.031,.031,.014,if i==1 then s.b else s.a,.16)
  end
  return
 end
 if style=="glint" then
  local start=if s.species=="giraffe" then chest else rear
  local finish=if s.species=="giraffe" then head else chest
  local u=(t*.39)%1
  local p=start:Lerp(finish,u)+V(.127,.123,.01)
  if s.species=="tortoise" then p+=Y*.31 end
  if s.species=="rhino" then p+=Y*.19 end
  local k=sin(pi*u)^2
  line(s,p-Y*.065*k,p+Y*.065*k,.008,white,1-k)
  line(s,p-X*.061*k,p+X*.061*k,.008,s.a,1-k)
  dot(s,p,.027,s.b,1-k)
 end
 for i=1,7 do
  local sign=if i%2==0 then 1 else -1
  local u=(t*(.34+.062*(i%4))+i*.618033)%1
  local alpha=1-sin(u*pi)*.74
  local key=if i%3==1 then s.b else s.a
  local d=unit(t*.46+i*17.3)
  local sides=V(sign*(.18+.07*sin(t+i)),.08*cos(i),sin(i*14.17)*.26)
  if style=="smoke" then
   dot(s,mid+sides+V(.049*sign,.21*u-.17,.41*u),.09+u*.145,if i%3==0 then dark else s.b,.81+.19*alpha,soft)
  elseif style=="breeze" then
   local p=mid+sides+V(.062*sign,.06*u,.53*u-.23)
   stroke(s,p,p+Z*.23,Z*.09+Y*.028,Z*.09-Y*.028,.008,0,key,.58+.42*alpha)
  elseif style=="leaf" or style=="plumage" or (style=="ember" and s.species=="flamingo") then
   local base=if s.species=="tortoise" then mid+Y*.50 elseif s.species=="giraffe" then crest else chest
   local p=base+V(sign*(.17+.13*u),.14-.41*u,.24*sin(i)+.18*u)
   piece(s,wedge,C(p)*A(t*2+i,t+i*.43,u*5),.024,.012,.057,key,alpha,if style=="ember" then neon else soft)
  elseif style=="frost" then
   local x=(t*.38)%1
   if x<.61 then
    local p=s.nose+V(.043*sin(i),.044*cos(i)+u*.064,-u*.243)
    dot(s,p,.03+.072*u,s.a,.99-.37*sin(x*pi/.61)*sin(u*pi),soft)
   end
  elseif style=="sand" or style=="dust" then
   local p=mid+sides+X*(sign*.23)+Z*(u*.24)
   dot(s,V(p.X,.04+.12*u,p.Z),.013+.019*u,key,.48+.52*alpha,soft)
  elseif style=="water" then
   local p=mid+sides+d*.085+V(.13*sign,.21*sin(t*1.34+i),.03)
   dot(s,p,.022+.013*sin(i),key,.17+.83*alpha)
  elseif style=="ember" then
   local origin=if s.species=="lion" then head else mid
   dot(s,origin+sides+Y*(.48*u-.12)+Z*.14*u,.012+.017*(1-u),key,alpha)
  else
   local p=mid:Lerp(head,u)+sides+Y*.163
   piece(s,plain,C(p)*A(.785,t+i,.785),.012,.026,.012,key,.45+.55*alpha)
  end
 end
end

local function ground(s,o,u,mode)
 local center=V(o.X,.012,o.Z)
 local fade=smooth((u-.47)/.53)
 local radius=.17+(.79+.065*s.tier)*(2-u)*u
 loop(s,C(center)*A(0,u,0),radius,.033*(1-u),s.b,.09+.91*u,.095)
 if mode=="quake" or mode=="crater" or mode=="split" then
  local n=if mode=="split" then 4 else 8
  for i=1,n do
   local a=i*tau/n+sin(i)*.31
   local v=if mode=="split" then unit(-pi*.5+.32*(i-2.5)) else unit(a)
   local p=center
   for j=1,4 do
    local f=cap((u-.046*(j-1))*10)
    if f<=0 then break end
    local q=center+(v*(radius*.29*j)+unit(a+pi*.5)*(.053*cos(i*7+j*17)))*f
    line(s,p,p:Lerp(q,f),.021-.002*j,if j==1 then white else s.a,.06+.94*fade)
    p=q
   end
  end
 end
 local tree=(mode=="tree" or mode=="grow")
 if tree then
  for i=1,5 do
   local dir=unit(i*2.4)
   local trunk=center+dir*.38
   local fork=trunk+Y*(.49+.12*sin(i))*smooth(5*u)
   line(s,trunk,fork,.022,s.b,.08+.92*fade)
   for j=-1,1 do
    local branch=fork+(dir*.154+X*(.13*j)+Y*(.06+.085*abs(j)))*smooth((u-.12)*5)
    line(s,fork,branch,.013,s.a,.12+.88*fade)
    piece(s,wedge,C(branch)*A(i,u*3+j,j),.093,.053,.136,s.a,.16+.84*fade,soft)
   end
  end
  return
 end
 for i=1,16 do
  local angle=i*2.39996
  local d=unit(angle)
  local h=sin(i*19.77)*.5+.5
  local a=cap((u-i%4*.026)*1.26)
  local high=mode=="spikes" or mode=="cage" or mode=="freeze" or mode=="split"
  if high then
   local hgt=(.19+.46*h)*smooth(a*4)*(1-smooth((a-.64)/.36))
   local at=center+d*(if mode=="cage" then .51 else .21+.46*h)
   local cf=C(at)*A(0,-angle,if mode=="cage" then .21 else -.23)
   piece(s,wedge,cf*C(0,hgt*.5,0),.067,hgt,.108,if i%2==0 then s.a else s.b,.12+.88*fade)
  elseif mode~="blast" then
   local size=(.035+.046*h)*(1-a*.55)
   local at=center+d*(.15+a*(.47+.41*h))+Y*(a*(1-a)*(.7+1.06*h)*(if mode=="erupt" then 1.79 else 1))
   piece(s,wedge,C(at)*A(i,angle+a*4,a*5),size,size*1.26,size*1.58,if i%3==0 then s.b else stone,.08+.92*a^3,if i%3==0 then neon else soft)
  end
 end
end
local function cut(s,o,u,dir,mode,force)
 local scale=if mode=="jab" or mode=="bite" then .66 else 1
 local length=(.4+.34*u)*force*scale
 local lift=if mode=="kick" then -.43 elseif mode=="bite" then .19 else .29
 local endPoint=o+V(-dir*.17*(u-.37),.18*(u-.37),-.09)
 for i=-1,1 do
  local target=if mode=="tusk" then endPoint+X*.16*i else endPoint+Y*(.045*i*scale)
  local swing=if mode=="bite" and i<0 then -lift else lift
  local from=target+V(dir*length,swing*length,.38*length)
  local wd=(if i==0 then .043 else .022)*force
  local alpha=1-.92*sin(pi*u)
  stroke(s,from,target,V(-.58*dir,swing,-.49)*length,V(-.26*dir,-swing*1.7,.21)*length,.0003,wd,if i==0 then white elseif i==1 then s.a else s.b,alpha)
 end
end
local function power(s,mode,x,wind,life)
 local p=s.nose
 local chest=s.chest
 local mid=s.mid
 local t=s.t
 local pre=cap((x+wind)/wind)
 local u=cap(x/life)
 local prog=cap((x+wind)/(wind+life))
 local amp=smooth(pre)*(1-smooth(u))
 local dir=s.dir
 local tier=s.tier
 local force=.68+.155*tier
 local ink=s.a
 local fill=s.b
 local floor=V(0,.012,mid.Z)
 local o=p
 if mode=="swipe" and s.species=="lion" then o=s.paw
 elseif mode=="kick" or mode=="jab" then o=s.paw
 elseif mode=="tusk" or s.species=="elephant" then o=node(s,"trunk4",p)-Z*.083
 elseif s.species=="tortoise" and mode~="bite" and mode~="smash" then o=mid+Y*.39 end
 local groundMode=mode=="quake" or mode=="crater" or mode=="split" or mode=="erupt" or mode=="spikes" or mode=="freeze" or mode=="cage" or mode=="tree" or mode=="grow"
 if groundMode then o=floor-Z*.26+Y*.12 end
 -- The gathering light and the contact fan meet on the same posed joint.
 if tier>0 and x<.21 then
  for j=1,6+tier*2 do
   local f=(t*1.21+j*.61)%1
   local v=unit(j*2.372+t*.67)+Y*sin(j*1.36)
   local a=o+v*(1-f)*(.09+wind*.21)
   if a.Y>.025 then dot(s,a,.012+.011*f,if j%2==1 then ink else fill,1-amp*sin(pi*f)) end
  end
 end
 if x>=0 then
  local r=.23*force+.089*tier
  burst(s,o,x/(.275+.116*tier),r,8+tier*3)
  local f=cap(x/.24)
  dot(s,o,(.06+.045*tier)*(1-f),white,.04+.96*f)
 end
 if mode=="swipe" or mode=="bite" or mode=="kick" or mode=="tusk" or mode=="jab" then
  cut(s,o,prog,dir,mode,force)
 elseif groundMode then
  if x<0 then loop(s,C(o-Y*.108)*A(0,t,0),.51-.34*amp,.019,ink,1-.72*amp,.24)
  else ground(s,o,u,mode) end
 elseif mode=="blast" or mode=="smash" or mode=="howl" or mode=="wave" or mode=="breaker" then
  local roar=mode=="howl" or mode=="smash"
  if x>=0 then
   if not roar then ground(s,mid,u,"blast") end
   for i=0,2 do
    local f=cap(u*1.24-i*.12)
    local origin=if roar then o-Y*.029-Z*(f*.84) else floor+Y*(.02+i*.061)
    local r=(.11+f*(if roar then .42 else .8))*force
    loop(s,C(origin)*A(if roar then 1.48 else .061*i,f*.7,0),r,.036*(1-f),if i==0 then ink else fill,.14+.86*f,.07)
   end
   if mode=="wave" or mode=="breaker" then
    for i=1,19 do
     local phi=pi+i*pi/20
     local v=unit(phi)
     local a=cap(u*1.33-.104*(i%3))
     local tip=floor+v*(.213+a*.91)+Y*(.087+(.8+.93*abs(sin(i)))*a*(1-a))
     dot(s,tip,.036+.036*(1-a),if i%2==1 then white else ink,a*a)
     stroke(s,tip-v*.12-Y*(.04+.21*sin(a*pi)),tip,Y*.17,v*.094,.035,.004,fill,.32+.68*a)
    end
   end
  end
 elseif mode=="beam" or mode=="zap" or mode=="chain" or mode=="storm" then
  local reach=smooth((x+.146)/.145)
  local goal=o-Z*(.94*reach)
  if mode=="storm" then o=goal+Y*(1.4*reach) goal=V(goal.X,.029,goal.Z) end
  if mode=="beam" then
   line(s,o,goal,.073*amp,ink,1-.45*amp)
   line(s,o,goal,.029*amp,white,1-.99*amp)
   loop(s,C(o)*A(1.43,t*4,0),.143*amp,.01,fill,1-amp,.16)
  else
   bolt(s,o,goal,.021*amp,1-amp,10,math.floor(t*22))
   local fork=o:Lerp(goal,.58)+X*.12
   for side=-1,1,2 do
    local v=goal+X*(side*.26)+Y*(if mode=="storm" then .032 else .17*side)
    bolt(s,fork,v,.012*amp,1-.82*amp,6,math.floor(t*25)+side)
   end
  end
  if x>=0 then burst(s,goal,u,.31,9) end
 elseif mode=="wings" or mode=="fan" or mode=="rebirth" or mode=="ravens" then
  for side=-1,1,2 do
   local anchor=if mode=="ravens" then chest+V(.41*side,.31+.11*cos(t*7),-.72*u) else node(s,if side==-1 then "leg_fl" else "leg_fr",chest)
   for j=1,8 do
    local a=j*.156+.07*side
    local fin=V(cos(a)*side,sin(a),.2)
    if mode=="ravens" then fin=V(side*(j-4)*.14,.56*abs(cos(a*2.33))*sin(t*8),.03) end
    local endPoint=anchor+fin*(.24+.34*amp+.04*cos(3*j))*(if mode=="ravens" then .7 else 1)
    stroke(s,anchor,endPoint,V(side*.213,.06,.08),V(side*.121,.182,-.073),.043*amp,.001,if j%2==0 then ink else fill,1-.9*amp)
    if mode=="fan" then dot(s,endPoint,.052,fill,1-amp) end
   end
  end
  if mode=="rebirth" and x>=0 then ground(s,mid,u,"blast") end
 elseif mode=="orb" or mode=="comet" or mode=="pull" or mode=="eclipse" or mode=="tractor" or mode=="saucer" then
  local black=mode=="eclipse" or mode=="pull" or s.k=="meerkat_blackhole"
  local saucer=mode=="saucer" or mode=="tractor"
  local center=if saucer then mid+Y*.67 else o+V(0,.081,-.147)
  if mode=="orb" or mode=="comet" then center+=V(0,if mode=="comet" then .65*(1-pre) else .1*u,-.93*u) end
  local r=(.108+.023*tier)*amp
  if saucer then
   piece(s,sphere,C(center),.62*amp,.139*amp,.62*amp,fill,.14)
   line(s,center,chest,.194*amp,ink,1-.43*amp)
  end
  dot(s,center,2*r,if black then dark else white,1-amp,if black then soft else neon)
  dot(s,center,2.43*r,ink,1-.36*amp)
  loop(s,C(center)*A(if saucer then 0 else .45,t*3,.17),r*1.71,.017,ink,1-amp)
  loop(s,C(center)*A(if saucer then .04 else -1.14,-t*4,0),r*1.96,.012,fill,1-amp,.11)
  if black then
   for j=1,11 do
    local a=(j*.618+t*.93)%1
    local m=unit(j*3.64+t*4)
    dot(s,center+(m+Y*(.33*sin(j*13)))*r*(3.8-a*2.6),.023,ink,1-amp*sin(pi*a))
   end
  end
 elseif mode=="shatter" or mode=="rain" or mode=="volley" then
  local shatter=mode=="shatter"
  for i=1,15 do
   local b=sin(i*7.53)
   local a=cap((prog-.04*(i%4))*1.21)
   local delta=if mode=="rain" then V(.071*b,-1.07,-.27) elseif shatter then unit(i*2.40)+Y*(.47+.28*b) else V(.42*b,.22*cos(i),-1)
   local base=if mode=="rain" then floor+V(b*.49,1.08,-.093*(i%9)) else o
   local pos=base+delta*(if shatter then .74*u else a)
   local visible=sin(pi*a)
   if pos.Y>.029 then
    line(s,pos-delta*(.063+.136*visible),pos,.018*visible,if i%2==0 then ink else fill,1-visible)
    piece(s,wedge,CFrame.lookAt(pos,pos+delta)*A(0,0,i+a*4),.029,.05,.108,if i%3==0 then white else ink,1-visible)
   end
  end
 elseif mode=="vortex" or mode=="crown" then
  local crown=mode=="crown"
  for i=0,3 do
   local at=if crown then s.head else mid
   local pos=at+Y*(if crown then .146+i*.038 else .18*(i-1))
   local r=if crown then .16+.036*i else .39+.074*i+.21*u
   loop(s,C(pos)*A(.14*sin(i+t*4),4*t+i,.07),r,.023,if i%2==0 then ink else fill,1-.92*amp,.16)
   for j=1,3 do
    local v=unit(j*tau/3+4*t+i)
    piece(s,wedge,C(pos+v*r)*A(i,4*t,.15),.024,.081,.023,ink,1-amp)
   end
  end
 elseif mode=="pack" or mode=="echo" then
  for j=1,3 do
   local sign=if j%2==0 then 1 else -1
   local offset=V(sign*(.29+.083*j),.032,-.95*u+.117*j)
   local alpha=1-.61*amp
   local tone=if mode=="echo" then dark elseif sign==1 then ink else fill
   local p=s.head+offset
   piece(s,sphere,C(p),.27,.25,.32,tone,alpha,soft)
   piece(s,sphere,C(mid+offset),.32,.36,.77,tone,alpha+.1,soft)
   for l=-1,1,2 do
    piece(s,wedge,C(p+V(.074*l,.136,.03))*A(.15,0,-.18*l),.053,.119,.084,tone,alpha)
    dot(s,p+V(.065*l,.031,-.143),.027,white,1-amp)
    line(s,p+V(.053*l,-.071,-.08),mid+offset+X*l*.09,.017,ink,alpha)
   end
  end
 else
  for j=1,11 do
   local side=if j%2==0 then 1 else -1
   local q=mid+V((.23+.18*abs(sin(j)))*side,.243*cos(j*3.18),.81-u*1.57)
   stroke(s,q+Z*.41,q-Z*.128,Z*-.161+Y*.093,Z*-.11-X*.052*side,.001,.031,if j%2==0 then ink else fill,1-amp)
  end
 end
end

local hands={lion="swipe",cheetah="swipe",rhino="smash",elephant="tusk",giraffe="swipe",jackal="bite",meerkat="jab",tortoise="bite",flamingo="swipe"}
local skills={pounce=1,flare=2,sunfall=3}
local melee={attack=.42,Claw=.42,Heavy=.92,magic=.92}
local function frame(s,key,t)
 s.t=t
 s.head=node(s,"head",Y*.7)
 s.mid=node(s,"spine",Y*.5)
 s.chest=node(s,"chest",s.mid)
 local jaw=node(s,"Jaw",s.head-Z*.059)
 local forward=if s.species=="rhino" then .31 elseif s.species=="flamingo" then .083 else .11
 s.nose=jaw-Z*forward+Y*.026
 if s.species=="rhino" then s.nose+=Y*.138 end
 local tier=skills[key]
 local when=if tier then s.book[tier].hit else melee[key]
 s.tier=tier or 0
 s.dir=if key=="Claw" then -1 else 1
 local limb=if s.species=="flamingo" then "b" else "f"
 s.paw=node(s,"Toe_"..limb..(if s.dir==1 then "r" else "l"),node(s,"Forearm"..(if s.dir==1 then "R" else "L"),s.nose))
 if s.species=="meerkat" then s.paw-=Z*.09 end
 ambient(s,t)
 if when then
  local age=t-when
  local wind=if tier then ({.36,.65,1.22})[tier] else .206
  local life=if tier then ({.52,.86,1.37})[tier] else .357
  if age>=-wind and age<=life then
   local mode=if tier then s.cue[tier+3] elseif key=="magic" then "howl" elseif key=="Heavy" then "smash" else hands[s.species]
   power(s,mode,age,wind,life)
  end
 elseif key=="hit" or key=="RecoilR" or key=="Knockout" then
  local side=if key=="hit" then 1 else -1
  burst(s,s.chest+X*(side*.17),t/.35,if key=="hit" then .18 else .33,10)
 end
end
function Fx.new(stage,k,height,book)
 local folder=Instance.new("Folder")
 folder.Name="Creature light study"
 local c=assert(cues[k],"No preview FX for "..tostring(k))
 return setmetatable({stage=stage,folder=folder,holder=createPart(folder,"Curves"),book=book,
  species=k:match("^[^_]+"),k=k,h=height,cue=c,a=Color3.fromHex(c[1]),b=Color3.fromHex(c[2]),
  beams={},pool={},colors={},count=0,lines=0},Fx)
end
-- Contact map extracted from the gait score. Loop rows record the stride in
-- seconds and the four phase offsets. Non-loop rows give normalised touchdown
-- times per foot. The score keeps the same clock across all fitted coats.
local contactMap={
 cheetah={walk={1.083333,{1,0.25},{2,0.79167},{3,0.0},{4,0.54167}},
  Trot={0.75,{1,0.375},{2,0.0},{3,0.0},{4,0.375}},
  Run={0.583333,{1,0.29167},{2,0.20833},{3,0.0},{4,0.5}},
  Sprint={0.5,{1,0.25},{2,0.20833},{3,0.0},{4,0.45833}},
  Reverse={1.25,{1,0.0},{2,0.625},{3,0.33333},{4,0.95833}},
  Accel={0.0,{1,0.81707},{2,0.7561},{3,0.57317},{3,1.0},{4,0.47561},{4,0.95122}},
  Brake={0.0,{1,0.17949},{1,0.73077},{2,0.14103},{2,0.73077},{3,0.38462},{3,1.0},{4,0.34615},{4,1.0}},
  Land={0.0,{1,0.38889},{2,0.38889},{3,0.5},{4,0.5}}},
 lion={walk={1.333333,{1,0.33333},{2,1.0},{3,0.0},{4,0.66667}},
  Trot={0.916667,{1,0.45833},{2,0.0},{3,0.0},{4,0.45833}},
  Run={0.75,{1,0.41667},{2,0.29167},{3,0.0},{4,0.625}},
  Sprint={0.583333,{1,0.33333},{2,0.25},{3,0.0},{4,0.5}},
  Reverse={1.5,{1,0.0},{2,0.75},{3,0.375},{4,1.125}},
  Accel={0.0,{1,0.5},{1,0.87681},{2,0.39855},{2,0.82609},{3,0.69565},{3,1.0},{4,0.63043},{4,0.95652}},
  Brake={0.0,{1,0.1875},{1,0.71875},{2,0.13542},{2,0.6875},{3,0.35417},{3,1.0},{4,0.30208},{4,1.0}},
  Land={0.0,{1,0.375},{2,0.375},{3,0.5},{4,0.5}}},
 jackal={walk={1.0,{1,0.25},{2,0.75},{3,0.0},{4,0.5}},
  Trot={0.666667,{1,0.33333},{2,0.0},{3,0.0},{4,0.33333}},
  Run={0.583333,{1,0.33333},{2,0.20833},{3,0.0},{4,0.45833}},
  Sprint={0.5,{1,0.29167},{2,0.20833},{3,0.0},{4,0.41667}},
  Reverse={1.166667,{1,0.0},{2,0.58333},{3,0.29167},{4,0.875}},
  Accel={0.0,{1,0.50926},{1,0.88889},{2,0.38889},{2,0.82407},{3,0.69444},{3,1.0},{4,0.61111},{4,0.94444}},
  Brake={0.0,{1,0.2},{1,0.7875},{2,0.1375},{2,0.6875},{3,0.375},{3,1.0},{4,0.3},{4,1.0}},
  Land={0.0,{1,0.39474},{2,0.39474},{3,0.5},{4,0.5}}},
 giraffe={walk={1.666667,{1,0.25},{2,1.08333},{3,0.0},{4,0.83333}},
  Trot={1.166667,{1,0.125},{2,0.70833},{3,0.0},{4,0.58333}},
  Run={0.916667,{1,0.54167},{2,0.375},{3,0.0},{4,0.75}},
  Sprint={0.75,{1,0.45833},{2,0.33333},{3,0.0},{4,0.625}},
  Reverse={1.916667,{1,0.0},{2,0.95833},{3,0.375},{4,1.33333}},
  Accel={0.0,{1,0.50602},{1,0.88554},{2,0.39759},{2,0.83133},{3,0.68675},{3,1.0},{4,0.61446},{4,0.95181}},
  Brake={0.0,{1,0.20161},{1,0.75},{2,0.14516},{2,0.66935},{3,0.35484},{3,1.0},{4,0.28226},{4,1.0}},
  Jump={0.0,{1,0.46809},{2,0.8617}},
  Land={0.0,{1,0.38298},{2,0.65957},{3,0.17021},{3,0.8617},{4,0.41489},{4,0.97872}}},
 elephant={walk={2.0,{1,0.45833},{2,1.45833},{3,0.0},{4,1.0}},
  Trot={1.333333,{1,0.29167},{2,0.95833},{3,0.0},{4,0.66667}},
  Run={1.0,{1,0.20833},{2,0.70833},{3,0.0},{4,0.5}},
  Sprint={0.75,{1,0.16667},{2,0.54167},{3,0.0},{4,0.375}},
  Reverse={2.25,{1,0.0},{2,1.125},{3,0.54167},{4,1.66667}},
  Accel={0.0,{1,0.73494},{2,0.50602},{2,0.91566},{3,0.6506},{3,1.0},{4,0.36747},{4,0.84337}},
  Brake={0.0,{1,0.08491},{1,0.59434},{2,0.29245},{2,1.0},{3,0.59434},{4,0.18868},{4,1.0}},
  Jump={0.0,{1,0.47059},{2,0.86275}},
  Land={0.0,{1,0.38235},{2,0.65686},{3,0.16667},{3,0.86275},{4,0.42157},{4,0.98039}}},
 rhino={walk={1.583333,{1,0.375},{2,1.16667},{3,0.0},{4,0.79167}},
  Trot={1.083333,{1,0.54167},{2,0.0},{3,0.0},{4,0.54167}},
  Run={0.833333,{1,0.5},{2,0.33333},{3,0.0},{4,0.66667}},
  Sprint={0.666667,{1,0.375},{2,0.25},{3,0.0},{4,0.54167}},
  Reverse={1.75,{1,0.0},{2,0.875},{3,0.41667},{4,1.29167}},
  Accel={0.0,{1,0.50667},{1,0.88667},{2,0.38667},{2,0.82667},{3,0.68667},{3,1.0},{4,0.6},{4,0.94667}},
  Brake={0.0,{1,0.17857},{1,0.67857},{2,0.11607},{2,0.65179},{3,0.34821},{3,1.0},{4,0.26786},{4,1.0}},
  Jump={0.0,{1,0.46809},{2,0.8617}},
  Land={0.0,{1,0.38298},{2,0.65957},{3,0.17021},{3,0.8617},{4,0.41489},{4,0.97872}}},
 tortoise={walk={2.666667,{1,0.66667},{2,2.0},{3,0.0},{4,1.33333}},
  Trot={2.0,{1,0.5},{2,1.5},{3,0.0},{4,1.0}},
  Run={1.583333,{1,0.375},{2,1.16667},{3,0.0},{4,0.79167}},
  Sprint={1.333333,{1,0.33333},{2,1.0},{3,0.0},{4,0.66667}},
  Reverse={3.0,{1,0.0},{2,1.5},{3,0.75},{4,2.25}},
  Accel={0.0,{1,0.74219},{2,0.5},{2,0.92188},{3,0.64062},{3,1.0},{4,0.33203},{4,0.83984}},
  Brake={0.0,{1,0.08252},{1,0.5534},{2,0.27184},{2,1.0},{3,0.5534},{4,0.1699},{4,0.74272}},
  Jump={0.0,{1,0.46491},{2,0.85965}},
  Land={0.0,{1,0.37719},{2,0.65789},{3,0.16667},{3,0.85965},{4,0.42105},{4,0.97368}}},
 meerkat={walk={0.833333,{3,0.0},{4,0.41667}},
  Trot={0.666667,{3,0.0},{4,0.33333}},
  Run={0.583333,{3,0.0},{4,0.29167}},
  Sprint={0.5,{3,0.0},{4,0.25}},
  Reverse={1.083333,{3,0.0},{4,0.54167}},
  Accel={0.0,{3,0.5},{3,1.0},{4,0.7973}},
  Brake={0.0,{3,0.34524},{3,1.0},{4,0.15476},{4,0.66667}},
  Land={0.0,{3,0.38889},{4,0.38889}}},
 flamingo={walk={1.5,{3,0.0},{4,0.75}},
  Trot={1.083333,{3,0.0},{4,0.54167}},
  Run={0.833333,{3,0.0},{4,0.41667}},
  Sprint={0.666667,{3,0.0},{4,0.33333}},
  Reverse={1.666667,{3,0.0},{4,0.83333}},
  Accel={0.0,{3,0.5},{3,1.0},{4,0.79245}},
  Brake={0.0,{3,0.34821},{3,1.0},{4,0.16071},{4,0.65179}},
  Land={0.0,{3,0.38},{4,0.38}}},
}
local feet={"fl","fr","bl","br"}
local ochre,sand=Color3.fromRGB(190,142,96),Color3.fromRGB(234,201,154)
local blue,foam=Color3.fromRGB(94,208,254),Color3.fromRGB(202,245,255)
local function drinks(s,key,t,d,bowl)
 if not bowl then return end
 local surface=bowl/s.h+Y*.0018
 local arcs=if key=="Drink" then {{.186,.394},{.548,.748}} else {{.32,.61}}
 for _,window in arcs do
  local start=window[1]*d
  local stop=window[2]*d
  if t<start or t>stop+.55 then continue end
  -- Rings and drops are evaluated analytically, without particle history.
  for i=0,4 do
   local born=start+i*.343
   if born>stop then break end
   local u=(t-born)/.542
   if u<0 or u>=1 then continue end
   local radius=.009+.082*(1-(1-u)^1.5)
   loop(s,C(surface)*A(0,u*.98,0),radius,.0056*(1-u)+.0008,if i%2==0 then foam else blue,.14+.86*u*u,.063)
  end
  for i=1,6 do
   local u=(t-stop-.027*i)/.285
   if u<0 or u>=1 then continue end
   local drop=surface+unit(i*2.4)*(.009+.041*u)+Y*(.007+.029*i*.37)*(1-u*u)
   piece(s,sphere,C(drop),.008,.013,.008,if i%2==1 then foam else blue,.075+.925*u*u)
  end
 end
end
local function presence(s,key,t,cfg,bowl)
 if not cfg or not cfg.clips or not cfg.clips[key] then return end
 local d=cfg.clips[key][2]
 if not d or d<=0 then return end
 if key=="Drink" or key=="Sip" then drinks(s,key,t,d,bowl) return end
 local beats=contactMap[s.species][key]
 if not beats then return end
 local speeds=cfg.speeds or {}
 local top=math.max(math.abs(speeds.Sprint or s.h),.001)
 local speed=speeds[key] or 0
 local period=beats[1]
 local jumping=key=="Land" or key=="Jump"
 local landing=key=="Land" and not contactMap[s.species].Jump
 local wet=s.cue[3]=="water"
 local frost=s.cue[3]=="frost"
 local accent=wet or frost or s.k=="lion_sun"
 for j=2,#beats do
  local i,offset=beats[j][1],beats[j][2]
  local foot=feet[i]
  local pos=node(s,"foot_"..foot,nil)
  if not pos then continue end
  local impact=if period>0 then offset else offset*d
  local age=t-impact
  if period>0 then age%=period end
  if age<0 or age>.44 then continue end
  local velocity=speed
  if key=="Accel" then velocity=(speeds.Run or .74*top)*offset
  elseif key=="Brake" then velocity=top*(1-offset) end
  local strength=if landing then 1 elseif jumping then .32 else cap(abs(velocity)/top)
  if strength<.035 then continue end
  -- Do not drag a dust puff up into the next swing. Limit its life by
  -- planted time on fast cycles and keep the particles on the floor.
  local life=if landing then .37 else .17+.124*strength
  if period>0 then life=math.min(life,period*.33) end
  if age>=life then continue end
  local progress=age/life
  local sign=if i%2==1 then -1 else 1
  local speedSign=if velocity<0 then -1 else 1
  local center=V(pos.X,.003,pos.Z)
  local amount=if landing then 10 else 2+math.floor(5*strength)
  for n=1,amount do
   local phi=n*2.39996+i*.871
   local dir=unit(phi)+V(.36*sign,0,.57*speedSign)
   local u=progress
   local opacity=sin(pi*u)^.57
   local drift=(.045+.153*u)*(.67+.5*strength)
   local rise=(.44+.55*abs(sin(n*6.835)))*u*(1-u)*(.103+.216*strength)
   local p=center+dir*drift+Y*(.005+rise)
   local radius=(.012+.014*strength)*(1+1.48*u)
   local col=if accent then (if n%2==0 then s.a else white) else (if n%2==0 then ochre else sand)
   if wet then
    piece(s,sphere,C(p+Y*rise),radius*.4,radius*.72,radius*.4,col,1-.87*opacity)
   else
    dot(s,p,radius,col,1-opacity*(.31+.37*strength),soft)
   end
  end
  if landing or wet then
   loop(s,C(center)*A(0,sign*progress,0),.04+.15*progress,.009*(1-progress),if wet then foam else sand,.37+.63*progress,.16)
  elseif frost or s.k=="lion_sun" then
   piece(s,sphere,C(center),.097,.004,.123,s.a,.44+.56*progress)
  end
 end
end

function Fx:step(key,t,enabled,root,pose,config,bowl)
 if not self.folder then return end
 if not enabled then self.folder.Parent=nil return end
 self.root=root self.pose=pose self.holder.CFrame=root
 local lastCount,lastLines=self.count,self.lines
 self.count,self.lines=0,0
 frame(self,key,t)
 presence(self,key,t,config,bowl)
 for i=self.count+1,lastCount do self.pool[i].Transparency=1 end
 for i=self.lines+1,lastLines do self.beams[i].Enabled=false end
 local active=if self.count>0 or self.lines>0 then self.stage else nil
 if self.folder.Parent~=active then self.folder.Parent=active end
end
function Fx:destroy()
 if not self.folder then return end
 self.folder:Destroy()
 self.folder,self.holder,self.pose=nil,nil,nil
 table.clear(self.pool)
 table.clear(self.beams)
end
return Fx
