"""Regular elephant. Native quadruped tracks in studs and degrees.
The default guide clock is 24 fps. The paw basis is FL, FR, BL, BR.
Positive f reaches towards the trunk. Every foot path starts at its own pad.
"""
import json
from pathlib import Path
from math import sin,cos,pi,radians,sqrt,floor
root=Path(__file__).resolve().parent
guide=json.loads((root/'guide.json').read_text(encoding='utf-8-sig'))
lengths=dict(idle=10,walk=4,Trot=4,Run=10/3,Sprint=3,Reverse=4.5,Turn=3,Left=4,Right=4,Sharp=4.5,Accel=4,Brake=3.5,Stop=2.5,Jump=2.25,Land=2.25)
positions={name:(-x,y,z) for name,x,z,y in guide['bind']}
feet=('fl','fr','bl','br')
pads={d:positions['foot_'+d][:2] for d in feet}
pivot=(0,2.1)
# Number of cycles, support fraction, ground travel during support,
# clearance, roll, footfall phases. Even the fastest pass always has a
# supporting foot, with near-side hind to fore transfers.
score={
 'walk':(2,32/48,3.08,.255,6.8,(11/48,35/48,0,.5)),
 'Trot':(3,.6,3.12,.305,8.4,(.21875,.71875,0,.5)),
 'Run':(4,.55,3.22,.328,9.2,(.2,.7,0,.5)),
 'Sprint':(4,.5,3.36,.366,9.8,(2/9,13/18,0,.5)),
 'Reverse':(2,37/54,-2.21,.234,5.4,(0,.5,13/54,40/54))}
contacts={key:(24*lengths[key]/n,n,d*24*lengths[key]/n,s,z,deg,tuple(p*24*lengths[key]/n for p in first)) for key,(n,d,s,z,deg,first) in score.items()}
speeds={k:n*travel/(lengths[k]*stance) for k,(n,stance,travel,*_) in score.items()}
def smooth(x):
 x=min(1,max(0,x))
 return x*x*(3-2*x)
def blend(a,b,u):
 return a+u*(b-a)
def between(a,b,u):
 return {k:blend(a.get(k,0.),b.get(k,0.),u) for k in sorted(a.keys()|b.keys())}
def at(curve,t):
 # Shape preserving Hermite, zero velocity on held intervals.
 if t<=curve[0][0]:return curve[0][1]
 if t>=curve[-1][0]:return curve[-1][1]
 l=0;r=len(curve)-1
 while r-l>1:
  m=(l+r)//2
  if curve[m][0]<t:l=m
  else:r=m
 x,y=curve[l];z,w=curve[r];u=(t-x)/(z-x)
 def tangent(j):
  if j<1 or j>=len(curve)-1:return 0.
  x0,y0=curve[j-1];x1,y1=curve[j];x2,y2=curve[j+1]
  left=(y1-y0)/(x1-x0);right=(y2-y1)/(x2-x1)
  return 2*left*right/(left+right) if left*right>0 else 0.
 return blend(y,w,smooth(u))+(z-x)*u*(1-u)*((1-u)*tangent(l)-u*tangent(r))
def passage(t,times,**channels):
 return {k:at(list(zip(times,v,strict=True)),t) for k,v in channels.items()}
def foot(p,d,f=0,h=0,tilt=0,side=0,spin=0):
 fore=d[0]=='f'
 p[d+'f']=f;p[d+'u']=h;p[d+'l']=side;p[d+'r']=tilt;p[d+'y']=spin
 # A slow scapular glide follows the planted forefoot. Keep the returning
 # heel clear of the belly, and leave reserve at full extension.
 p[d+'F']=f*(.173 if fore else .135)
 p[d+'U']=.31*h-.021*f*f
 p[d+'L']=side*(.31 if fore else .224)
def reserve(p):
 # Starting nearly straight, the column has little extension to spare.
 # Sink the shoulder into the load before the long leg could pull on a pad.
 for d in feet:
  a=positions['leg_'+d];b=positions['foot_'+d]
  g='c' if d[0]=='f' else 'h'
  dx=b[0]-a[0]+p.get(d+'l',0)-p.get(g+'l',0)-p.get(d+'L',0)
  dy=b[1]-a[1]-p.get(d+'f',0)+p.get(g+'f',0)+p.get(d+'F',0)
  dz=a[2]-b[2]+p.get(g+'u',0)+p.get(d+'U',0)-p.get(d+'u',0)
  over=dz-sqrt(max(1.,(5.625 if g=='c' else 5.79)**2-dx*dx-dy*dy))
  p[d+'U']=p.get(d+'U',0)-max(0.,over)
 return p
def sample(k,fn):
 t=lengths[k];n=round(48*t)
 stamps={i/n for i in range(n+1)}
 if k in score:
  repeat,duty,_,_,_,starts=score[k]
  for j in range(repeat):
   for a in starts:
    for b in [a,a+duty]:
     for e in [0.,-.001,.001]:
      u=round(((b+j+e)/repeat)%1,10)
      if .000001<u<.999999 and abs(u*n-round(u*n))>1e-6:stamps.add(u)
 stamps=sorted(stamps)
 poses=[reserve(fn(x)) for x in stamps]
 table={c:[(s*t,p.get(c,0.)) for s,p in zip(stamps,poses)] for c in sorted(set().union(*poses))}
 return t,table
def idle(x):
 # Unload the rear right, smell the air, fan one ear and then the other.
 p=passage(x,[0,.097,.191,.253,.334,.428,.492,.58,.655,.742,.835,.947,1],
   hl=[0,.035,.139,.185,.151,.058,.009,-.079,-.135,-.161,-.107,-.031,0],
   cl=[0,.036,.094,.096,.077,.003,-.049,-.112,-.162,-.144,-.076,-.029,0],
   neck=[0,.58,-.72,-1.21,-1.64,-.87,.43,.94,.37,-.5,-1,-.35,0],
   nod=[0,-.4,-.75,-1.03,.38,.14,.03,.47,-.23,.25,1.1,-.14,0],
   turn=[0,-1,1,3.7,3.3,1,.08,-1.9,-3.2,-4.9,-2,-.1,0],
   trunk=[0,1.2,2.5,5.4,6.8,3.5,.4,-.4,1.1,1.67,2.6,1.2,0],
   curlT=[0,2,3,10,16,12,4,0,-1,2,5,2,0],
   sway=[0,2,5,6,4,-1,-4,-5,-3,1,4,1,0],
   tail=[0,-3,-6,2,18,24,6,-9,-13,-8,2,3,0],
   curl=[0,1,-4,-9,5,13,16,3,-7,-10,-7,3,0],
   tip=[0,2,1,-3,-7,3,8,4,1,2,4,1,0])
 b=sin(4*pi*x)*(.84+.16*sin(2*pi*x))
 p.update(breath=b,cu=.025*b-.039*abs(sin(2*pi*x)),hu=.018*b-.052*abs(sin(2*pi*x)),
  chestroll=p['cl']*8,hiproll=p['hl']*6,look=p['turn']*.57,
  fanL=at([(0,0),(.143,0),(.191,8),(.23,2),(.285,4),(.336,1),(.71,0),(.756,5),(.813,0),(1,0)],x),
  fanR=at([(0,0),(.325,0),(.381,6),(.414,1),(.464,3),(.538,0),(.763,0),(.829,7),(.9,0),(1,0)],x))
 return p
def weight(k,p):
 # The shoulder and haunch rise separately as the load passes along each
 # side. The free ear lags the shoulder and the trunk balances the stride.
 a=2*pi*p;s=sin(a);c=cos(a);h=sin(2*a);r=cos(2*a)
 if k=='walk':
  return dict(cl=-.195*c,hl=.165*s-.036*c,hu=-.165-.087*h,cu=-.176+.078*h-.027*r,
   chestroll=-1.04*c,hiproll=1.13*s,chestyaw=-1.83*s,hipyaw=-1.54*c,
   neck=.16+.68*h,nod=-.85*h+.41*r,turn=.72*c,tilt=.56*s,
   trunk=3+1.9*r,curlT=4+2.6*h,sway=5.7*s-1.4*c,
   fanL=2.7+2.4*c,fanR=2.6-2.4*c,tail=-7*s+4*c,curl=6*c+2*s,lift=2+h,tip=-6*s)
 if k=='Trot':
  return dict(cl=-.171*c-.039*s,hl=.156*s,cu=-.206+.106*h-.022*r,hu=-.194-.098*h+.037*r,
   cf=.066*h,hf=-.068*h,chestroll=-1.27*c,hiproll=1.3*s,chestyaw=-2.47*s,hipyaw=-2.1*c,
   neck=-.32+.87*h,nod=-.97*h+.28*r,turn=.87*c,tilt=.47*s,
   trunk=5+1.94*r,curlT=8+3.61*h,sway=4.24*s-2.5*c,ears=2+1.8*h,fanL=2.8*c,fanR=-2.8*c,
   tail=-8*s+4*c,lift=5+1.68*h,curl=7*c,tip=5*s)
 if k=='Run':
  return dict(cl=-.145*c-.035*s,hl=.129*s-.024*c,hu=-.205-.121*h+.057*r,cu=-.209+.094*h-.074*r,
   cf=.102*h,hf=-.081*h,arch=.058*h,chestroll=-1.35*c,hiproll=1.18*s,chestyaw=-2.75*s,hipyaw=-2.43*c,
   neck=-.78+1.26*h,nod=-.21-1.15*h+.72*r,tilt=.37*s,turn=.5*c,trunk=7.8+2.26*r,
   curlT=12.7+3.9*h,sway=3.1*s-2.43*c,ears=4+1.71*r,fanL=2.53*c,fanR=-2.53*c,
   tail=6*c-8.5*s,lift=9+2*h,curl=8*c+3*s,tip=-4*s)
 if k=='Sprint':
  return dict(cl=-.117*c-.048*s,hl=.108*s-.045*c,cu=-.252+.122*h-.065*r,hu=-.236-.142*h+.04*r,
   cf=.133*h,hf=-.119*h,arch=.08*h,chestroll=-1.3*c,hiproll=1.4*s,chestyaw=-3.11*s,hipyaw=-2.88*c,
   neck=-1+1.38*h,nod=-.46-1.11*h+.76*r,tilt=.49*s,turn=.7*c,trunk=10.1+2.3*r,
   curlT=15+4.4*h,sway=3*s-2.4*c,ears=6+2.31*r,fanL=3.4*c,fanR=-3.4*c,
   tail=6*c-9*s,lift=13+2.7*h,curl=8*c+3*s,tip=-6*s)
 return dict(cl=.197*s-.06*c,hl=-.181*c-.027*s,cu=-.153-.081*h+.021*r,hu=-.136+.062*h-.034*r,
  chestroll=1.09*s,hiproll=-1.16*c,chestyaw=1.33*c,hipyaw=1.81*s,neck=-1+.64*h,nod=-.67*h,turn=5.6-1.1*c,look=3.6,
  trunk=4.6+1.31*r,curlT=5+2*h,sway=4.6*c,fanL=6+s,fanR=1.54*c,tail=-9+4*c,curl=8*s,tip=3*c)
def stride(k,p):
 count,duty,travel,lift,roll,phases=score[k]
 row=weight(k,p)
 for j,d in enumerate(feet):
  phi=round(p-phases[j],11)%1
  if phi<duty+1.e-10:
   foot(row,d,travel*(.5-phi/duty))
   continue
  # Continuous pad velocity through contact. A little heel rise precedes
  # the swing. The broad pad comes close to level before loading.
  u=(phi-duty)/(1-duty)
  v=-travel*(1-duty)/duty
  side=1 if d[1]=='l' else -1
  edge=.135 if j<2 else .147
  trailing=-travel*.5
  peak=trailing+.5*v*edge
  if u<edge:f=trailing+v*u*(1-.5*u/edge)
  elif u>1-edge:f=-trailing-v*(1-u)*(1-.5*(1-u)/edge)
  else:f=at([(edge,peak),(.305,.782*trailing),(.49,(.04 if j<2 else -.105)*trailing),(.691,-.802*trailing),(1-edge,-peak)],u)
  arc=at([(0,0),(.15,.186),(.33,.776),(.51,1),(.704,.695),(.895,.123),(1,0)],u)
  pitch=roll*(1 if travel>0 else -1)*(1 if j<2 else .88)*at([(0,0),(.181,-.89),(.283,-1),(.54,-.17),(.774,.54),(.904,.29),(1,0)],u)
  foot(row,d,f,lift*arc*(1 if j<2 else .91),pitch,side*arc*(.091 if j<2 else .137),side*2.24*arc)
 return row

def negotiate(k,x):
 degrees,count={'Turn':(38,2),'Left':(68,3),'Right':(-68,3),'Sharp':(93,4)}[k]
 sign=1 if degrees>0 else -1
 def orientation(t):return degrees*at([(0,0),(.152,.047),(.376,.294),(.672,.706),(.907,.977),(1,1)],t)
 yaw=orientation(x)
 look=at([(0,0),(.082,.61),(.229,1),(.641,.77),(.866,.28),(1,0)],x)
 push=at([(0,0),(.103,.63),(.231,1),(.675,.91),(.866,.68),(1,0)],x)
 rock=push*cos(2*pi*count*x)
 p=dict(yaw=yaw,cu=-.21*push+.046*rock,hu=-.144*push-.057*rock,cl=sign*(.081*push-.095*rock),
  hl=sign*.107*rock,hipyaw=-1.59*sign*push,chestyaw=2.34*sign*look,chestroll=sign*.96*push,
  neck=-.81*push,nod=-.49*look,look=5*sign*look,turn=6*sign*look,tilt=.87*sign*push,
  trunk=4.24*push,curlT=7*push,sway=sign*(7*look-3*rock),ears=3*push,
  fanL=5*look if sign==1 else .4*rock,fanR=5*look if sign==-1 else .4*rock,
  tail=sign*(-14*push-2*rock),curl=-5*sign*look,lift=2.6*push)
 for j,d in enumerate(('fl','br','fr','bl') if sign>0 else ('fr','bl','fl','br')):
  start=.069+.213*j
  scale=count+.114
  phase=x*scale-start
  index=floor(phase);t=phase-index
  def marked(i):
   if i<0:return 0.
   if i>=count-1:return degrees
   return orientation((i+start+.651)/scale)
  u=min(1,t/.303)
  height=sin(pi*u)**2 if 0<=index<count and u<1 else 0.
  off=blend(marked(index-1),marked(index),smooth(u))-yaw
  c=cos(radians(off));s=sin(radians(off))
  X,Y=pads[d];X-=pivot[0];Y-=pivot[1]
  side=1 if d[1]=='l' else -1
  foot(p,d,Y*(1-c)-X*s,(.291 if k=='Sharp' else .232)*height,(u-.57)*13*height,
    X*(c-1)-Y*s+.058*side*height,off)
 return p
def starting(x):
 # Begin by lifting the right hind, then bringing the forefoot through.
 # Integrate increasing cadence, resolving each initial track only in swing.
 q=x*x*(3-.4*x)
 p=q-2.6
 goal=stride('Run',p)
 lean=smooth(x/.311)
 out=between({},goal,lean)
 impulse=at([(0,0),(.126,1),(.238,.82),(.431,.39),(.75,0)],x)
 out['cf']+=.198*impulse;out['cu']-=.073*impulse
 out['cl']+=.137*impulse;out['hl']+=.165*impulse
 out['trunk']+=3.2*impulse;out['fanR']+=5*impulse;out['fanL']+=3*impulse
 for j,d in enumerate(feet):
  if q>.8:continue
  phase=(.4-score['Run'][-1][j])%1
  raw=goal[d+'f']
  extra=0.
  if phase<.55:
   release=.55-phase
   drift=3.22*(.5-phase/.55)
   f=raw-drift*(1-smooth((q-release)/.368))
   k=1.
  else:
   begin=.104 if j==1 else 0.
   u=min(1.,max(0.,(q-begin)/(1-phase-begin)))
   if j==3:u=sqrt(u)
   k=smooth(u)
   f=blend(-q*3.22/.55,raw,k)
   extra=(.126 if j==1 else .214)*sin(pi*u)**2
  foot(out,d,f,goal[d+'u']*k+extra,goal[d+'r']*k,goal[d+'l']*k,goal[d+'y']*k)
 return out
caught=dict(cu=-.271,hu=-.139,cf=.116,hf=.025,nod=.71,neck=-.9,trunk=8.6,curlT=12.6,sway=-2.5,
  chestroll=.77,ears=2.5,fanL=2.4,tail=6,curl=6,lift=4)
def braking(x):
 # A decelerating stride ending on four flat feet. Each last print is
 # chosen while the leg is clear, so planted toes share the same velocity.
 t=1-x
 left=t*t*((3*2.31-14/3)+t*(14/3-2*2.31))
 phase=2.31-left
 row=stride('Sprint',phase)
 w=smooth((x-.62)/.38)
 p=between(row,caught,w)
 effort=at([(0,0),(.271,.58),(.532,1),(.732,.84),(.907,.43),(1,0)],x)
 p['cu']-=.064*effort;p['cf']-=.165*effort;p['lift']+=3.65*effort
 p['fanL']=p.get('fanL',0)+3.5*effort;p['fanR']=p.get('fanR',0)+4.12*effort
 for j,d in enumerate(feet):
  offset=(2.31-score['Sprint'][-1][j])%1
  f=row[d+'f']
  extra=0.
  if offset<.5:
   f-=3.36*(.5-offset/.5)*(1-smooth((left-offset)/.454))
   k=1.
  else:
   u=sqrt(min(1.,left/(offset-.5)))
   k=smooth(u)
   f=blend(left*3.36/.5,f,k)
   extra=(.167 if j==1 else .077)*sin(pi*u)**2
  foot(p,d,f,row[d+'u']*k+extra,row[d+'r']*k,row[d+'l']*k,row[d+'y']*k)
 return p
def settle(x):
 # Keep all four pads loaded while the head, ear sails and trunk recover.
 p=between(caught,{},smooth(x/.91))
 p['cl']=at([(0,0),(.117,-.097),(.345,.087),(.682,-.055),(1,0)],x)
 p['hl']=-.51*p['cl']
 p['cu']+=at([(0,0),(.097,-.072),(.3,.125),(.49,-.046),(.783,.019),(1,0)],x)
 p['nod']+=at([(0,0),(.138,1.43),(.354,-1.47),(.61,.76),(1,0)],x)
 p['sway']+=at([(0,0),(.26,5.22),(.64,-2.4),(1,0)],x)
 p['tail']+=at([(0,0),(.234,-11),(.588,6),(1,0)],x)
 return p

def ledge(t):
 # A deliberate high step. One forefoot tests the space beyond the lip,
 # the next receives weight, then each hind clears before the pads reset.
 p=passage(t,[0,.074,.167,.252,.381,.483,.554,.687,.776,.901,1],
  hu=[0,-.117,-.138,-.217,-.092,-.161,-.216,-.125,-.169,-.11,0],
  cu=[0,-.152,-.122,-.203,-.114,-.228,-.156,-.117,-.211,-.137,0],
  hf=[0,-.117,-.133,-.051,.114,.179,.078,.143,.081,.04,0],
  cf=[0,-.142,.048,.141,.193,.23,.128,.094,.033,-.046,0],
  hl=[0,-.076,-.112,.08,.139,-.127,-.257,.084,.192,-.061,0],
  cl=[0,-.24,-.237,.167,.22,-.034,-.081,.046,.112,-.026,0],
  neck=[0,-1.8,-2.4,-.32,-1.21,.16,-1,-.4,.9,-.63,0],
  nod=[0,-.62,-1.23,.27,-.92,.75,-.54,.71,.48,-.74,0],
  trunk=[0,4,9,12,10,8,8,6,4,3,0],
  curlT=[0,2,9,14,18,15,11,8,6,3,0],
  sway=[0,3,4,-5,-4,1,5,-3,-2,1,0],
  tail=[0,-4,-8,6,9,1,-6,9,11,-4,0],
  ears=[0,2,4,3,5,3,1,3,2,1,0])
 for d,a,b,c,e,reach,height in [('fl',.047,.226,.621,.764,1.32,.605),('fr',.246,.454,.801,.912,1.11,.568),
                                 ('bl',.462,.615,.807,.909,.756,.54),('br',.631,.792,.921,.997,.532,.487)]:
  left=1 if d[1]=='l' else -1
  step=at([(0,0),(a,0),(a+.37*(b-a),reach*.29),(a+.774*(b-a),reach*1.066),(b,reach),(c,reach),(e,0),(1,0)],t)
  h=at([(0,0),(a,0),(a+.42*(b-a),height),(a+.63*(b-a),height*.92),(b,0),(c,0),((c+e)*.5,.185),(e,0),(1,0)],t)
  r=at([(0,0),(a,0),(a+.205*(b-a),-4.3),(a+.686*(b-a),8.2),(b,0),(c,0),((c+e)*.5,3.2),(e,0),(1,0)],t)
  foot(p,d,step,h,r,left*.162*h,left*3.4*h)
 return p
def build():
 data={k:sample(k,lambda t:stride(k,t*v[0])) for k,v in score.items()}
 for k in ['Turn','Left','Right','Sharp']:data[k]=sample(k,lambda t:negotiate(k,t))
 for k,fn in [('idle',idle),('Accel',starting),('Brake',braking),('Stop',settle),('Jump',lambda x:ledge(.5*x)),('Land',lambda x:ledge(.5+.5*x))]:
  data[k]=sample(k,fn)
 return data
