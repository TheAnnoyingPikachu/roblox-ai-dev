"""Regular jackal. All curves in native stud space, angles in degrees.
Frame indices in the gait score use a 24 fps clock. One row per paw, in
FL, FR, BL, BR order. A positive reach moves the pad towards the nose.
"""
from math import cos,sin,radians,pi,floor
from pathlib import Path
import json
feet=('fl','fr','bl','br')
g=json.loads(Path(__file__).with_name('guide.json').read_text(encoding='utf-8-sig'))
positions={name:(-x,y,z) for name,x,z,y in g['bind']}
pads={d:positions['foot_'+d][:2] for d in feet}
# cycle, number of repeats, stance duration, distance travelled in stance,
# swing clearance, peak toe pitch, and first touch of each paw
contacts={
 'walk':(24,4,14,1.26,.155,11,(6,18,0,12)),
 'Trot':(16,5,7,1.33,.232,15,(0,8,8,0)),
 'Run':(10,8,3,1.33,.271,18,(1,0,6,5)),
 'Sprint':(8,9,2,1.40,.288,21,(0,1,4,5)),
 'Reverse':(27,4,17,-1.02,.131,8,(0,13.5,7,20.5))}
speeds={k:24*r[3]/r[2] for k,r in contacts.items()}
def ease(x):
 x=min(1,max(0,x))
 return x*x*(3-2*x)
def mix(a,b,u):
 return (1-u)*a+u*b
def merge(a,b,u):
 return {k:mix(a.get(k,0.),b.get(k,0.),u) for k in sorted(set(a)|set(b))}
def at(track,t):
 """Monotonic Hermite interpolation, continuous across equal-speed keys."""
 if t<=track[0][0]:return track[0][1]
 if t>=track[-1][0]:return track[-1][1]
 lo=0;hi=len(track)-1
 while hi-lo>1:
  mid=(lo+hi)//2
  if track[mid][0]<=t:lo=mid
  else:hi=mid
 def slope(i):
  if i==0 or i==len(track)-1:return 0
  x,a=track[i-1];y,b=track[i];z,c=track[i+1]
  left=(b-a)/(y-x);right=(c-b)/(z-y)
  if left*right<=0:return 0
  return 2*left*right/(left+right)
 x,a=track[lo];y,b=track[hi]
 u=(t-x)/(y-x)
 return mix(a,b,ease(u))+(y-x)*u*(1-u)*mix(slope(lo),-slope(hi),u)
def sequence(times,rows,t):
 return {k:at(list(zip(times,vs,strict=True)),t) for k,vs in rows.items()}
def stroke(p,d,f,u,r=0,l=0,y=0):
 p[d+'f']=f;p[d+'u']=u;p[d+'r']=r;p[d+'l']=l;p[d+'y']=y
 # Shoulder and pelvis track loaded limbs. Lift through the scapula instead
 # of shortening a flexed elbow. Keep the narrow upper arms against the ribs.
 front=d[0]=='f'
 p[d+'F']=f*(.215 if front else .145)
 p[d+'L']=l*(.29 if front else .18)
 p[d+'U']=.225*u-.024*abs(f)
def direct(key,fn):
 duration=g['lens'][key]
 count=round(duration*48)
 poses=[fn(i/48) for i in range(count+1)]
 tracks={k:[(duration*(i/count),p.get(k,0.)) for i,p in enumerate(poses)] for k in sorted(set().union(*(p.keys() for p in poses)))}
 return duration,tracks
def still(t):
 # Listen with the far ear, locate a scent, then check over the near shoulder.
 p=sequence([0,.65,1.12,1.48,2.05,2.64,3.05,3.73,4.18,4.66,5.2,5.6,6.04,6.9,7.54,8],dict(
  look=[0,0,-2,-6,-7,-5,-1,2,3,4,11,12,9,3,-1,0],
  turn=[0,1,-5,-9,-11,-6,-1,2,5,7,13,8,7,3,-1,0],
  tilt=[0,0,1,4,6,2,0,-1,-2,0,-5,-4,-1,0,0,0],
  neck=[0,-1,-3,-5,-3,4,7,3,2,-1,-4,-6,-4,3,1,0],
  nod=[0,.5,-3,-2,1,2,5,1,-2,0,-2,2,2,0,-1,0],
  cl=[0,-.006,-.023,-.05,-.068,-.04,-.013,0,.017,.02,.046,.06,.055,.016,0,0],
  earR=[0,2,-15,-9,-2,3,6,7,5,4,8,-4,0,2,0,0],
  earL=[0,1,6,4,2,-2,0,4,0,-13,-9,0,7,4,0,0],
  tail=[0,3,5,9,14,8,1,-2,3,6,3,-9,-13,-4,1,0],
  curl=[0,-3,1,2,6,8,2,-6,3,-4,5,3,-8,-6,-1,0],
  lift=[0,1,6,10,7,2,-1,1,2,1,4,7,9,3,0,0]),t)
 b=sin(t*pi*.75)*(.88-.12*cos(t*pi*.5))
 p.update(breath=b,cu=.032*b,hu=.013*b,hl=.53*p['cl'],chestroll=26*p['cl'],
  tip=3*sin(pi*t),jaw=at([(0,0),(2.71,0),(3.13,3.9),(3.34,1.5),(3.62,3.2),(4,0),(8,0)],t))
 return p
def carriage(k,x):
 # Wave crests follow take-off. Diagonal trot has two clean suspensions,
 # canter leads with the left hand, the fast bound with the right.
 a=2*pi*x;s=sin(a);c=cos(a);w=sin(2*a);b=cos(2*a)
 if k=='walk':
  return dict(cl=.061*sin(a-1.73),hl=.057*sin(a-.14),cu=-.039+.041*b,hu=-.035-.032*b,
   chestroll=-2.2*c,hiproll=1.9*s,hipyaw=-2.8*c,chestyaw=-3*s,neck=1.7+1.34*b,nod=-.91*w,
   turn=1.1*c,earL=2.7*w,earR=-2*s,tail=-5.4*c+3.5*s,curl=-6*s,tip=4*c,lift=2+1.8*w)
 if k=='Trot':
  return dict(cl=.038*s,hl=-.034*s,cu=-.059-.077*w,hu=-.045-.07*w,
   arch=.031*b,chestyaw=-3.3*c,hipyaw=3.1*c,chestroll=1.52*s,neck=4-1.65*w,
   nod=.93*w+.81*b,ears=-4+2.4*b,tail=-8*s,curl=7*c,tip=-4*b,lift=5+2*w,jaw=3-b)
 if k=='Reverse':
  return dict(cl=.067*s,hl=-.056*c,cu=-.053-.032*w,hu=-.049+.029*w,chestyaw=2.2*c,hipyaw=2*s,
   neck=-3.8-.8*w,turn=-12+2*c,look=-7+s,tilt=3-1.2*s,earL=4+s,earR=-9+3*w,tail=9+4*c,
   curl=7*s,tip=-4*c,lift=1.5*w-2)
 if k=='Run':
  return dict(cu=-.088-.117*s,hu=-.071+.112*s,hf=-.091*c+.038*s,cf=.079*c-.041*s,
   cl=.036*c,hl=-.043*c,arch=-.082*c+.024*w,chestnod=3.2*c-1.85*s,hipnod=3*c-2.6*s,
   neck=9-2.88*s,nod=-3+2.53*s,tilt=-1.1*c,ears=-14-4*s,tail=5*c,curl=5*s,
   lift=4-4*c+3*s,tip=4*s,jaw=5+.91*c)
 return dict(cu=-.138-.132*sin(a+.33),hu=-.112+.143*sin(a+.33),hf=-.105*c+.062*s,cf=.102*c-.05*s,
   cl=-.028*c,hl=.032*c,arch=-.126*c+.029*w,chestnod=3.8*c-2.64*s,hipnod=4.8*c-3*s,
   neck=16.3-3.51*s,nod=-8.2+3.17*s,tilt=1.34*c,ears=-25-5*s,tail=-4*c,
   lift=3-5*c+3*s,curl=-4*s,tip=6*s,jaw=7+1.8*c)
def beat(k,cycle):
 frames,count,stance,stride,clear,pitch,on=contacts[k]
 p=carriage(k,cycle)
 for i,d in enumerate(feet):
  ph=round(cycle*frames-on[i],11)%frames
  side=1 if d[1]=='l' else -1
  if ph<=stance+1e-9:
   stroke(p,d,stride*(.5-ph/stance),0)
   continue
  z=(ph-stance)/(frames-stance)
  # A light backwards flick from the wrist, quick recovery under the elbow,
  # and a forward reach that begins retracting before the toes load.
  w=.104 if k in ('walk','Reverse') else .091
  start=-.5*stride
  velocity=-stride*(frames-stance)/stance
  apex=start+.5*w*velocity
  if z<w:f=start+velocity*z*(1-.5*z/w)
  elif z>1-w:f=-(start+velocity*(1-z)*(1-.5*(1-z)/w))
  else:
   f=at([(w,apex),(.275,.79*start),(.49,(.07 if i<2 else -.14)*start),(.725,-.866*start),(1-w,-apex)],z)
  height=at([(0,0),(.18,.385),(.4,.958 if i<2 else .871),(.51,1),(.738,.59),(.913,.129),(1,0)],z)
  u=clear*height*(1 if i<2 else .94)
  r=pitch*(1 if stride>0 else -1)*at([(0,0),(.203,-.92),(.311,-1),(.574,-.233),(.808,.478),(.916,.28),(1,0)],z)
  stroke(p,d,f,u,r if i<2 else r*.72,.045*side*height,side*height*2.4)
 return p
def pivot(k,t):
 # Step around the root. A planted toe counter-rotates against the chest.
 duration=g['lens'][k];x=t/duration
 degrees,steps={'Left':(74,4),'Right':(-74,4),'Sharp':(115,5),'Turn':(42,3)}[k]
 sign=1 if degrees>0 else -1
 def facing(q):
  return degrees*at([(0,0),(.088,.012),(.283,.214),(.748,.847),(.949,.997),(1,1)],q)
 yaw=facing(x)
 watch=at([(0,0),(.09,.78),(.184,1),(.41,.82),(.785,.43),(.932,-.067),(1,0)],x)
 pressure=at([(0,0),(.139,.85),(.39,1),(.71,.9),(.901,.46),(1,0)],x)
 lean=sign*pressure
 footbeat=cos(2*pi*x*steps)
 p=dict(yaw=yaw,look=11*sign*watch,turn=13*sign*watch,tilt=2.5*lean,neck=1.65*pressure,nod=-3.5*watch,
  chestroll=lean*(3+1.15*footbeat),cl=lean*(.036-.032*footbeat),hl=.045*lean*footbeat,
  cu=pressure*(-.084+.034*footbeat),hu=pressure*(-.067-.028*footbeat),chestyaw=4*sign*watch,hipyaw=-2*lean,
  tail=-(15 if k=='Sharp' else 10)*lean-4*lean*footbeat,curl=-8*lean,lift=5*pressure,earL=-9*watch if sign==1 else 4*watch,earR=-9*watch if sign==-1 else 4*watch)
 for j,d in enumerate(('fl','br','fr','bl') if sign>0 else ('fr','bl','fl','br')):
  # Successive prints straddle a stationary phase centered between two lifts.
  start=.083+.18*j
  rate=steps+.112
  n=floor(x*rate-start);s=x*rate-start-n
  def print_at(i):
   if i<0:return 0.
   if i>=steps-1:return degrees
   return facing((start+i+.692)/rate)
  z=min(1,s/.385)
  u=sin(pi*z)**2 if 0<=n<steps and z<1 else 0
  a=mix(print_at(n-1),print_at(n),ease(z))-yaw
  c,sn=cos(radians(a)),sin(radians(a))
  X,Y=pads[d];Y+=.72
  f=(1-c)*Y-sn*X
  l=(c-1)*X-sn*Y
  stroke(p,d,f,(.227 if k=='Sharp' else .184)*u,u*(17*z-10),l+u*(.029 if d[1]=='l' else -.029),a)
 return p
def launch(t):
 # Compress the haunches then spring off both. First bound carries the
 # body under the lifted forepaws before the lead hand opens.
 if t<.69:
  p=sequence([0,.121,.255,.397,.524,.69],dict(hu=[0,-.018,-.116,-.244,-.231,-.154],
    cu=[0,-.075,-.175,-.142,-.053,.01],neck=[0,3.7,9.1,10.7,11.4,10],
    nod=[0,-1.5,-3,-4,-4,-4],ears=[0,3,-4,-9,-12,-15],hf=[0,-.031,-.089,-.127,-.063,.081],
    cf=[0,-.054,-.073,.013,.068,-.033],cl=[0,.018,.041,.08,.045,0],tail=[0,-4,-6,-1,4,3],
    lift=[0,-3,-8,-1,6,8],arch=[0,.028,.09,.118,.074,.03]),t)
  end=beat('Run',.75)
  for j,d in enumerate(feet):
   if j<2:
    start=(.364,.212)[j];z=max(0,(t-start)/(.69-start))
    stroke(p,d,mix(0,end[d+'f'],ease(z))+.159*sin(pi*z)**2,end[d+'u']*ease(z)+.078*sin(pi*z)**2,
     end[d+'r']*ease(z)-7*sin(pi*z),end[d+'l']*ease(z),end[d+'y']*ease(z))
   elif j==2:
    z=max(0,(t-.336)/.354)
    stroke(p,d,end[d+'f']*ease(z)+.136*sin(pi*z)**2,.169*sin(pi*z)**2,-6*sin(pi*z)**2)
   else:stroke(p,d,end[d+'f']*ease((t-.361)/.329),0)
  return merge(p,end,ease((t-.547)/.143))
 u=(t-.69)/(8/3-.69)
 # Last velocity equals the Run phase rate, 2.4 strides/second.
 phase=-3.25+u*(3.25+(2.4*(8/3-.69)-3.25)*(u-1))
 p=beat('Run',phase)
 wind=1-ease(u/.79)
 p['neck']+=2.32*wind*sin(pi*u)
 p['hipnod']-=2.7*wind*sin(pi*u);p['tail']+=5.7*wind*sin(pi*u)
 return p
brace=dict(cu=-.145,hu=-.078,hf=.039,cf=.066,arch=.039,neck=4,nod=-2,lift=9,curl=-6,tail=2,jaw=4,ears=-9)
def brake(t):
 # Ease from three cycles/s to stationary. Place the hind pair a little
 # closer on the final catch so both support the same decelerating body.
 u=min(1,t/1.75)
 q=2.625*u*(2-u)
 p=beat('Sprint',q)
 settle=ease((q-1.64)/.896)
 p['neck']-=10*settle;p['nod']+=5*settle;p['lift']+=8*settle
 p['hu']-=.084*settle;p['hf']-=.067*settle
 for d,offset in [('bl',0),('br',-.7)]:
  p[d+'f']+=offset*ease((q-1.91)/.48)
  p[d+'F']=.145*p[d+'f']
 if t<=1.75:return p
 v=(t-1.75)/.5
 z=merge(p,brace,ease(v))
 for d,arrival in [('fl',.585),('fr',.779)]:
  w=min(1,v/arrival)
  stroke(z,d,p[d+'f']*(1-ease(w)),p[d+'u']*(1-ease(w))+.072*sin(pi*w)**2,
   p[d+'r']*(1-ease(w))+5*sin(pi*w)**2,p[d+'l']*(1-ease(w)),p[d+'y']*(1-ease(w)))
 z['cu']-=.073*sin(pi*v)**2
 return z
def stop(t):
 p=merge(brace,{},ease(t/1.55))
 p['cl']=at([(0,0),(.245,.059),(.742,-.036),(1.29,.013),(1.75,0)],t)
 p['hl']=-.61*p['cl']
 p['cu']+=at([(0,0),(.125,-.055),(.458,.083),(.77,-.014),(1.28,.016),(1.75,0)],t)
 p['nod']+=at([(0,0),(.17,5),(.61,-4),(1.064,.65),(1.75,0)],t)
 p['tail']+=at([(0,0),(.129,-4),(.44,8),(.913,-7),(1.46,3),(1.75,0)],t)
 p['earR']=at([(0,0),(.91,0),(.98,-9),(1.152,4),(1.37,0),(1.75,0)],t)
 return p
def hop(t):
 # Common vertical trajectory preserves limb proportions during the flight.
 # Wrists unweight first, folded hocks open later, forefeet receive the drop.
 z=max(0.,1.077*(1-((t-1)/.389)**2))
 p=sequence([0,.147,.32,.469,.611,.772,.926,1.074,1.241,1.389,1.515,1.705,1.99,2.25],dict(
  cu=[0,-.073,-.25,-.175,.087,.096,0,-.074,-.121,-.159,-.254,-.082,.017,0],
  hu=[0,-.02,-.141,-.285,-.09,-.029,.01,.073,.149,.114,-.172,-.131,-.008,0],
  cf=[0,-.043,-.095,-.043,.051,.106,.051,.061,.094,.092,.065,.015,0,0],
  hf=[0,-.02,-.126,-.139,-.032,.012,.047,.076,.112,.037,-.034,.01,0,0],
  arch=[0,.021,.062,.124,-.014,-.099,-.031,.073,.071,-.017,.066,.024,0,0],
  neck=[0,3,8,2,-6,-7,-1,5,8,11,7,1,-2,0],
  nod=[0,0,-2,-3,-1,1,2,1,-2,-2,3,2,0,0],
  chestnod=[0,2,3,-3,-6,-4,-2,4,6,4,2,0,0,0],
  hipnod=[0,0,-2,-4,-3,1,3,1,-3,-2,4,3,0,0],
  tail=[0,3,8,11,4,-3,-7,-9,-2,4,6,1,-3,0],
  lift=[0,2,6,11,7,-3,-7,-2,4,10,14,8,-2,0],
  ears=[0,4,6,1,-13,-18,-11,-5,-8,-14,-6,6,-3,0]),t)
 p['cu']+=z;p['hu']+=z
 for i,d in enumerate(feet):
  if i<2:
   a=.449+.037*i
   end=1.389+.031*i
   f=at([(0,0),(a,0),(.707,.537),(.94,.107),(1.037,.048),(1.216,.619),(end,0),(2.25,0)],t)
   u=at([(0,0),(a,0),(.578,.127),(.754,.261),(.992,.305),(1.157,.127),(end,0),(2.25,0)],t)
   r=at([(0,0),(a,0),(.603,-12),(.741,-3.4),(.99,-17),(1.251,7),(end,0),(2.25,0)],t)
  else:
   delay=.029*(i-2)
   a=.611+delay;end=1.472+delay
   f=at([(0,0),(a,0),(.792,-.602),(.918,-.421),(1.127,.137),(1.278,.374),(end,0),(2.25,0)],t)
   u=at([(0,0),(a,0),(.811,.038),(.972,.184),(1.087,.312),(1.294,.194),(end,0),(2.25,0)],t)
   r=at([(0,0),(a,0),(.764,-19),(.911,-13),(1.223,7),(end,0),(2.25,0)],t)
  stroke(p,d,f,u,r)
  p[d+'u']+=z
 return p
def build():
 bank={k:direct(k,lambda t:beat(k,t*24/row[0])) for k,row in contacts.items()}
 for k in ('Turn','Right','Left','Sharp'):bank[k]=direct(k,lambda t:pivot(k,t))
 for k,fn in [('idle',still),('Accel',launch),('Brake',brake),('Stop',stop),('Jump',hop),('Land',lambda t:hop(1+t))]:
  bank[k]=direct(k,fn)
 return bank
