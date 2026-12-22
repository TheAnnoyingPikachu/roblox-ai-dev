"""Hurricane Cheetah / movement
Authoring in root-relative studs and degrees. The stance line measures ground travel.
Quarter/half-cycle offsets describe individual footfalls, not retimed source actions.
"""
from math import sin, cos, pi, radians, floor
feet=('fl','fr','bl','br')
pads={'fl':(1.55,-5.54),'fr':(-2.44,-5.22),'bl':(1.16,-.56),'br':(-2.06,1.53)}
# Left and right hind feet were sculpted over two studs apart along the body.
# A symmetric stance measured from the actual paw pivots, not the raw bone tips.
square={'fl':(1.8,-5.30),'fr':(-1.8,-5.30),'bl':(1.46,.46),'br':(-1.46,.46)}
home={d:(pads[d][1]-square[d][1],square[d][0]-pads[d][0]) for d in feet}
stance={d+s:home[d][j] for d in feet for j,s in enumerate('fl')}
def from_stance(D,dur):
 for key,bias in stance.items():
  D[key]=[(t,bias+value) for t,value in D.get(key,[(0.,0.),(dur,0.)])]
 return D
# frames in the period, number of repeats, support fraction, step length in stance,
# touchdown phases in fl fr bl br order. Forward gallop has two suspensions.
chart={
 'walk':(32,3,.625,2.5,(7/32,23/32,0,.5)),
 'Trot':(20,4,.45,2.56,(.50,0,0,.50)),
 'Run':(16,5,.25,2.40,(.125,0,.5,.625)),
 'Sprint':(12,6,5/24,2.42,(0,1/12,7/12,.5)),
 'Reverse':(36,3,2/3,-1.91,(0,.50,.295,.795))}
speeds={k:24*step/(period*duty) for k,(period,count,duty,step,contacts) in chart.items()}
def ease(u):
 u=max(0,min(1,u));return u*u*(3-2*u)
def v(a,b,u):return a+(b-a)*u
def at(points,t):
 # Shape-preserving cubic. Limit extrema and align endpoint velocities.
 if t<=points[0][0]:return points[0][1]
 if t>=points[-1][0]:return points[-1][1]
 i=0
 while points[i+1][0]<t:i+=1
 a,b=points[i];e,f=points[i+1]
 s=(f-b)/(e-a)
 def d(j):
  if j<0 or j+1>=len(points):return 0.
  h=(points[j+1][1]-points[j][1])/(points[j+1][0]-points[j][0])
  return 2*s*h/(s+h) if h*s>0 else 0
 u=(t-a)/(e-a)
 return b+(f-b)*ease(u)+(e-a)*u*(1-u)*((1-u)*d(i-1)-u*d(i+1))
def add(D,t,**vals):
 for k,x in vals.items():D.setdefault(k,[]).append((t,x))
def rows(D,times,**values):
 for k,x in values.items():
  assert len(times)==len(x),(k,len(times),len(x))
  D[k]=list(zip(times,x))
def loop(points,p):
 ext=[(x-1,y) for x,y in points[-3:-1]]+points+[(x+1,y) for x,y in points[1:3]]
 return at(ext,p%1)
def sample(dur,fn,rate=48):
 N=round(dur*rate)
 tracks=[fn(dur*j/N) for j in range(N+1)]
 D={name:[(dur*j/N,pose.get(name,0.)) for j,pose in enumerate(tracks)] for name in sorted(set().union(*(s.keys() for s in tracks)))}
 return dur,D

def rest():
 D={}
 rows(D,[0,.46,1.28,2.05,2.81,3.56,4.26,5.04,5.84,6.42,7.21,8],
  breath=[0,.37,.99,.46,-.64,-.3,.49,.87,.24,-.59,-.37,0],
  cu=[0,.026,.061,.016,-.049,-.036,.039,.063,.011,-.056,-.03,0],
  hu=[0,.009,.015,-.027,-.048,-.01,.016,.008,-.052,-.034,-.009,0],
  hl=[0,.007,.02,.095,.149,.113,.01,-.074,-.14,-.105,-.012,0],
  cl=[0,.012,.038,.136,.153,.08,-.02,-.144,-.185,-.094,-.012,0],
  chestroll=[0,-.15,.23,1.44,2.4,1.25,-.4,-1.6,-2.1,-.84,-.04,0],
  neck=[0,-.55,-1.3,-2.65,-.73,1.66,.23,-1.83,-2.66,-.04,.63,0],
  nod=[0,.03,.42,-3.,-1.9,-1.1,-.95,-2.8,-.3,.4,.55,0],
  look=[0,0,1.5,5.8,6.3,2.15,.16,-1.8,-5.1,-3.8,-.12,0],
  turn=[0,.6,2.3,8.8,7.8,1.95,-.86,-5,-7.2,-2.54,-.63,0],
  tilt=[0,0,-.92,-4.8,-2.6,.4,.03,1.25,3.6,1.8,.08,0],
  tail=[0,-2,-10,-6.5,5,12,14,6.5,-2.5,-4.4,-1,0],
  lift=[0,1.1,3.,.68,-2.,.54,2.55,3.25,1.45,-2.3,-1.45,0],
  curl=[0,3.,-5,-13,-7,6,13,15,10,-2,-5.8,0],
  tip=[0,-2,2,6,2,-3,-4,1,7,2,-3,0])
 D.update(earL=[(0,0),(1.03,0),(1.14,14),(1.22,-4),(1.38,5),(2.53,6),(3.51,0),(8,0)],
  earR=[(0,0),(4.31,0),(4.48,14),(4.56,-3),(4.76,3),(5.6,5),(6.7,0),(8,0)],
  jaw=[(0,0),(2.18,0),(2.86,2.7),(3.4,0),(5.45,0),(6,3.4),(6.82,0),(8,0)])
 return 8,from_stance(D,8)

# Hand-authored chest and haunch silhouettes. Keys on heels, wrists and scapula
# follow each limb's own contact arc, while the trunk anticipates the catches.
profiles={
'walk':dict(hu=[-.12,-.18,-.07,-.04,-.12,-.18,-.07,-.04,-.12],cu=[-.083,-.068,-.145,-.198,-.109,-.064,-.153,-.196,-.083],
 hl=[-.06,.032,.132,.115,.06,-.032,-.132,-.115,-.06],cl=[-.116,-.08,-.039,.059,.116,.08,.039,-.059,-.116],
 hipyaw=[-3,-2,0,2,3,2,0,-2,-3],chestyaw=[-.35,-2.5,-3,-2.6,.35,2.5,3,2.6,-.35],chestroll=[-1.3,-.8,0,.85,1.3,.8,0,-.85,-1.3],
 arch=[.03,0,-.025,0,.03,0,-.025,0,.03],neck=[.4,1.8,.4,-1.58,.4,1.4,.21,-1.75,.4],turn=[.46,1,1.3,.9,-.46,-1,-1.3,-.9,.46],tail=[-3,-7,-8,-5,3,7,8,5,-3],curl=[4,-1,-6,-8,-4,1,6,8,4],tip=[1,4,2,-1,-3,-4,-1,0,1]),
'Trot':dict(hu=[-.14,-.23,-.14,-.05,-.14,-.24,-.14,-.04,-.14],cu=[-.17,-.255,-.13,-.005,-.17,-.255,-.13,-.005,-.17],
 hl=[0,.105,.09,.01,0,-.105,-.09,-.01,0],cl=[-.03,-.12,-.105,-.038,.03,.12,.105,.038,-.03],hipyaw=[-4,-2.25,1,3.3,4,2.25,-1,-3.3,-4],chestyaw=[4.2,2.8,-1,-3.3,-4.2,-2.8,1,3.3,4.2],
 chestroll=[-.6,-1.6,-.98,.12,.6,1.6,.98,-.12,-.6],arch=[.02,-.06,.01,.082,.02,-.06,.01,.082,.02],neck=[3.2,.54,2.4,4.3,3.2,.54,2.4,4.3,3.2],nod=[-.8,1.25,-.19,-1.3,-.8,1.25,-.19,-1.3,-.8],tail=[-6,-8,-4,-1,6,8,4,1,-6],curl=[5,-2,-8,-9,-5,2,8,9,5],lift=[3,6,4,2,3,6,4,2,3],ears=[4,2,1,5,4,2,1,5,4]),
'Run':dict(hu=[.018,.068,.044,-.13,-.24,-.35,-.215,-.053,.018],cu=[-.23,-.32,-.218,-.082,.041,.08,.023,-.11,-.23],
 hf=[-.205,-.055,.15,.317,.249,.005,-.248,-.29,-.205],cf=[.152,.104,-.083,-.207,-.179,.01,.18,.226,.152],
 hl=[.094,.023,-.056,-.103,-.094,-.026,.035,.089,.094],cl=[-.078,-.064,.028,.089,.079,.016,-.058,-.083,-.078],
 hipnod=[3,1,-3,-6,-4,1,4,6,3],chestnod=[4,1,-3,-4,-3,1,3,5,4],arch=[-.123,-.042,.13,.27,.225,.107,-.071,-.158,-.123],
 neck=[5,4,7,10,11,9,8,6,5],nod=[1,2,1,-2,-3,-1,0,1,1],tail=[-7,-10,-6,0,7,10,6,0,-7],lift=[5,3,4,8,14,17,12,8,5],curl=[1,-5,-9,-7,-1,5,9,7,1],tip=[7,4,-2,-5,-3,3,7,9,7],ears=[-12,-15,-17,-13,-9,-11,-12,-12,-12],jaw=[4,5,4,3,2,3,4,4,4]),
'Sprint':dict(hu=[.05,.132,.045,-.196,-.337,-.401,-.246,-.061,.05],cu=[-.345,-.395,-.233,-.059,.104,.097,-.046,-.185,-.345],
 hf=[-.255,.037,.239,.361,.25,-.078,-.317,-.39,-.255],cf=[.199,.015,-.164,-.22,-.154,.052,.224,.262,.199],
 hl=[-.082,-.023,.058,.091,.089,.016,-.039,-.09,-.082],cl=[.075,.053,-.033,-.097,-.087,-.019,.057,.081,.075],
 hipnod=[4,0,-5,-8,-4,1,5,8,4],chestnod=[4,1,-3,-6,-3,1,3,5,4],arch=[-.165,.023,.245,.366,.3,.106,-.148,-.208,-.165],
 neck=[9,8,11,16,17,15,13,10,9],nod=[1,2,1,-2,-3,-1,0,1,1],tail=[6,9,8,2,-6,-9,-8,-2,6],lift=[7,3,5,11,17,20,16,11,7],curl=[-3,4,9,8,3,-4,-9,-8,-3],tip=[8,5,-1,-6,-5,1,8,11,8],ears=[-19,-21,-24,-22,-20,-17,-18,-19,-19],jaw=[6,7,6,5,4,5,6,7,6]),
'Reverse':dict(hu=[-.107,-.163,-.104,-.174,-.107,-.163,-.104,-.174,-.107],cu=[-.184,-.205,-.122,-.073,-.184,-.205,-.122,-.073,-.184],
 hl=[-.06,-.14,-.05,.053,.06,.14,.05,-.053,-.06],cl=[.022,.108,.117,.071,-.022,-.108,-.117,-.071,.022],hipyaw=[1,0,-2,-2, -1,0,2,2,1],chestyaw=[2.8,2,.05,-1.53,-2.8,-2,-.05,1.53,2.8],
 neck=[-4,-5,-3,-2,-4,-5,-3,-2,-4],look=[8,9,11,10,8,7,6,7,8],turn=[9,10,12,13,12,10,8,7,9],ears=[10,8,6,7,7,10,12,11,10],tail=[-6,-3,2,6,5,2,-3,-7,-6],lift=[4,5,7,6,4,5,7,6,4],curl=[-12,-11,-6,1,5,7,1,-9,-12])}

def recover(t,step,duty,fore,k):
 # The paw is still travelling back at toe-off and just before contact.
 # Hermite ends carry the exact speed of the planted pad onto the flight arc.
 v0=-step*(1-duty)/duty
 release={'walk':.126,'Trot':.113,'Run':.092,'Sprint':.079,'Reverse':.122}[k]
 catch=release*.88
 a=-.5*step;b=.5*step
 post=a+.5*release*v0;pre=b-.5*catch*v0
 if t<release:return a+v0*t*(1-.5*t/release)
 if t>1-catch:
  dt=1-t
  return b-v0*dt*(1-.5*dt/catch)
 return at([(release,post),(.285,.86*a),(.518,a*(.12 if fore else -.11)),(.776,.922*b),(1-catch,pre)],t)

def stridepose(k,p):
 period,count,duty,step,touch=chart[k]
 values={name:loop([(j/8,value) for j,value in enumerate(track)],p) for name,track in profiles[k].items()}
 fast=k in ('Run','Sprint')
 for i,d in enumerate(feet):
  fore=i<2;s=1 if d[-1]=='l' else -1
  ph=(p-touch[i])%1
  # Step backwards relative to the body while on the floor.
  if ph<=duty+1.e-9:
   F=step*(.5-ph/duty);U=R=L=0
  else:
   t=(ph-duty)/(1-duty)
   dr=1 if step>0 else -1
   F=recover(t,step,duty,fore,k)
   reach={'walk':.34,'Trot':.487,'Run':.66,'Sprint':.766,'Reverse':.28}[k]
   if not fore:reach*=.91
   U=reach*at([(0,0),(.135,.264),(.32,.878 if fore else .666),(.482,1),(.65,.703 if fore else .823),(.848,.289),(.957,.062),(1,0)],t)
   R=dr*(1 if fast else .67)*at([(0,0),(.112,-11),(.287,-28 if fore else -20),(.515,-17 if fore else -9),(.717,2),(.85,10.4),(.942,6),(1,0)],t)
   L=s*at([(0,0),(.19,.08),(.546,.12 if fore else .15),(.87,.035),(1,0)],t)
  j=home[d]
  values[d+'f']=j[0]+F;values[d+'l']=j[1]+L;values[d+'u']=U;values[d+'r']=R
  values[d+'y']=L*35*dr if L else 0.
  values[d+'F']=(.214 if fore else .18)*F
  values[d+'U']=.093*U-.035*abs(F)
  values[d+'L']=j[1]*.41+L*.47
 return values

def cycle(k):
 frames,count,duty,step,onsets=chart[k];T=frames/24
 # Evaluate the authored gait arcs at twice the Studio sample rate. Extra stance
 # keys around the contacts force exact travel despite spline easing on reversal.
 keys={j/(2*frames) for j in range(2*frames)}
 for phase in onsets:
  for end in [phase,phase+duty]:
   for t in [-.0005,0,.0005]:keys.add((end+t)%1)
 keys=sorted(set(round(u,8) for u in keys if u<1-1.e-8))
 samples=[(u,stridepose(k,u)) for u in keys]
 D={}
 for j in range(count):
  for u,pose in samples:add(D,T*(j+u),**pose)
 add(D,T*count,**samples[0][1])
 return T*count,D

def steps(k):
 # Each step is planned as an arc between world-space foot prints. While
 # planted rotate the footprint against body yaw to cancel motion at the floor.
 dur,total,beats,lead={
   'Left':(2.5,73,3,('fl','br','fr','bl')),
   'Right':(2.5,-76,3,('fr','bl','fl','br')),
   'Sharp':(2.5,119,4,('fl','br','fr','bl')),
   'Turn':(2.,43,2,('fl','br','fr','bl'))}[k]
 sgn=1 if total>0 else -1
 sharp=k=='Sharp'
 def facing(u):return total*at([(0,0),(.11,.027),(.265,.186),(.737,.803),(.91,.982),(1,1)],u)
 def body(t):
  u=t/dur;yaw=facing(u)
  prep=at([(0,0),(.095,1),(.266,.35),(.72,.25),(.9,.85),(1,0)],u)
  commit=at([(0,0),(.1,.4),(.33,1),(.684,.93),(.87,.62),(1,0)],u)
  eye=at([(0,0),(.08,.78),(.20,1),(.53,.76),(.85,.34),(.934,-.04),(1,0)],u)
  phase=loop([(0,-1),(.27,0),(.5,1),(.75,0),(1,-1)],u*beats-.06)
  shoulder=phase*commit
  drift=sgn*(.088*commit+.093*shoulder)
  P=dict(yaw=yaw,look=12*sgn*eye,turn=10*sgn*eye,tilt=sgn*2.7*commit,neck=1.7*commit+3.7*prep,nod=-3*eye,
     cu=-.18*prep-.143*commit+.04*shoulder,hu=-.146*prep-.112*commit-.054*shoulder,
     cl=drift,hl=-.104*sgn*shoulder,chestroll=sgn*(2.6*commit+1.7*shoulder),chestyaw=sgn*4*eye,
     hipyaw=-sgn*3.1*commit,tail=-sgn*((21 if sharp else 14)*commit+5*shoulder),
     lift=7*commit,tip=-4*prep+3*shoulder,curl=-sgn*14*at([(0,0),(.22,.1),(.43,1),(.8,.74),(.93,.26),(1,0)],u),
     ears=-11*prep if sharp else 7*eye)
  for j,d in enumerate(lead):
   phase=(beats+.12)*u-.193*j-.03
   index=floor(phase)
   f=phase-index
   w=.43 if sharp else .39
   def anchor(n):
    if n<0:return 0.
    if n>=beats-1:return total
    return facing((.193*j+.03+n+.5*(1+w))/(beats+.12))
   progress=ease(f/w)
   if index<0 or index>=beats:angle=0 if index<0 else total;U=0.
   else:
    angle=v(anchor(index-1),anchor(index),progress)
    U=at([(0,0),(.23,.43),(.52,1),(.73,.72),(1,0)],min(f/w,1))
   a=radians(angle-yaw)
   x,y=square[d];y+=2.36
   l=x*(cos(a)-1)-y*sin(a)
   fo=-(x*sin(a)+y*(cos(a)-1))
   side=1 if d[1]=='l' else -1
   P[d+'f']=home[d][0]+fo;P[d+'l']=home[d][1]+l+side*.061*U;P[d+'y']=angle-yaw
   P[d+'u']=U*(.46 if j%2==0 else .398)*(1.21 if sharp else 1.)
   P[d+'r']=U*(11 if f>w*.53 else -7)*ease(abs(f/w-.53)*5)
   P[d+'L']=l*.38;P[d+'F']=fo*.27;P[d+'U']=U*.064
  return P
 return sample(dur,body)

def mix(a,b,w):
 return {n:v(a.get(n,0.),b.get(n,0.),w) for n in sorted(a.keys()|b.keys())}
catch=dict(stance,cu=-.326,hu=-.123,hf=.06,cf=.152,arch=.137,neck=7,nod=-2,ears=-9,jaw=5,tail=-7,curl=-12,lift=13,tip=4)
def launch(t):
 # Compress, unweight one forefoot at a time, then two widening bounds.
 # The last bound is timed to hand off straight into the first Run footprint.
 if t<=.48:
  u=t/.48
  front=at([(0,0),(.58,.99),(.92,.47),(1,.36)],u)
  back=at([(0,0),(.28,.12),(.88,1),(1,.945)],u)
  paw=at([(0,0),(.28,.0),(.82,.66),(1,.77)],u)
  return dict(stance,hu=-.49*back,cu=-.5*front,hf=-.177*back,cf=-.18*front,
    hipnod=-6*back,chestnod=4*front,cl=-.139*front,hl=.08*back,
    neck=11*back,nod=-3*front,arch=.18*back,tail=12*back,lift=9*front,curl=4*front,
    ears=-14*back,flf=stance['flf']+.48*paw,flu=.49*paw,flr=-14*paw,flF=.119*paw)
 if t<.81:
  first=launch(.48);last=launch(.81)
  y=mix(first,last,ease((t-.48)/.33))
  u=(t-.48)/.33
  z=at([(0,0),(.34,1),(.65,.47),(1,0)],u)
  # The left hind stays loaded through the first gathering step. The right
  # hooks forward, then both hips drive into the first trailing extension.
  y['cu']+=.093*z;y['fru']+=.195*z;y['flu']+=.202*z
  y['brf']+=.381*z;y['bru']+=.271*z
  y['brr']+=at([(0,0),(.19,-6),(.41,-3),(.635,4),(1,0)],u)
  return y
 # The stride length and torso drive increase together; each catch is a
 # different key with the long, extended phase held over the last bounds.
 phase=at([(.81,-2.25),(1.18,-1.98),(1.58,-1.57),(2,-.986),(2.6666666666666665,0),(3.33,1)],t)
 pose=stridepose('Run',phase)
 force=at([(.81,1.),(1.15,.67),(1.68,.32),(2.12,.08),(2.52,0)],t)
 # Preserve stagger spacing between overlapping contacts. Length is allowed
 # to change under both paws together, never between supporting feet.
 held=at([(-2.25,1),(-2.125,1),(-2,.647),(-1.625,.647),(-1.5,.25),(-1.125,.25),(-1,.062),(-.625,.062),(-.50,0)],phase)
 for d,offset in zip(feet,[.6,-.6,-.6,.6]):
  homef=home[d][0]
  pose[d+'f']=v(pose[d+'f'],homef,force*.28)+offset*.28*(force-held)
  pose[d+'u']*=1-.118*force
 pose['hf']-=.081*force;pose['cf']+=.159*force;pose['hu']-=.162*force;pose['neck']+=4.78*force
 pose['hipnod']-=2.6*force;pose['tail']+=8*force
 return pose
def braking(t):
 # Two successive shorter braking reaches. Lower shoulders against the last
 # forefeet then bring the hind feet under the chest for the loaded stop.
 if t<=1.62:
  p=at([(-.5,-1),(0,0),(.51,1.01),(1.02,1.82),(1.62,2.41),(2.1,2.74)],t)
  w=at([(0,0),(.27,.31),(.96,.87),(1.42,1),(1.62,.85)],t)
  q=stridepose('Sprint',p)
  held=at([(0,0),(.292,0),(.5,.382),(.792,.382),(1,.623),(1.292,.623),(1.5,.812),(1.792,.812),(2,1),(2.292,1),(2.41,.85)],p)
  for d,offset in zip(feet,[-.484,.484,.484,-.484]):
   q[d+'f']=home[d][0]+(q[d+'f']-home[d][0])*(1-.34*w)+(.126 if d[0]=='f' else .243)*w+offset*.34*(w-held)
   q[d+'u']*=1-.39*w
  q['cu']-=.134*w;q['hu']-=.12*w;q['neck']-=5*w;q['lift']+=5*w
  q['chestnod']+=4.1*w;q['arch']+=.09*w;q['cf']-=.09*w;q['yaw']=0
  return q
 q=braking(1.62)
 u=(t-1.62)/.63
 h=mix(q,catch,ease(u))
 # The trailing right hind catches first. Both hinds then share one
 # decelerating ground velocity. The forefeet pass forward and catch last.
 for d,b in [('br',.145),('bl',.274),('fl',.782),('fr',.912)]:
  z=min(1.,u/b)
  for suffix in ('l','r','u','y'):
   key=d+suffix
   h[key]=v(q.get(key,0),catch.get(key,0),ease(z))
  if d[0]=='b':
   qf=q[d+'f']-home[d][0]
   rear_at_plant=.863*((.782-b)/(.782-.145))**2
   # A short Hermite curve brings each pad down already moving back.
   velocity=-2*rear_at_plant/(.782-b)
   lead=.74 if d=='bl' else .42
   h[d+'f']=home[d][0]+(v(qf,rear_at_plant,ease(z))+b*z*(1-z)*((1-z)*lead-z*velocity) if u<b else .863*(max(0,.782-u)/(.782-.145))**2)
  else:
   h[d+'f']=v(q[d+'f'],home[d][0],ease(z))+.124*z*(1-z)
   arc=at([(0,0),(.24,1),(.612,.72),(1,0)],z)
   h[d+'u']+=arc*(.135 if d=='fl' else .235)
   h[d+'r']+=5.4*arc
  for suffix in ('L','U','F'):
   key=d+suffix
   h[key]=v(q.get(key,0),catch.get(key,0),ease(min(1,u/max(.77,b))))
 h['hu']-=.173*at([(0,0),(.313,1),(.613,.54),(1,0)],u)
 h['cu']-=.131*at([(0,0),(.46,1),(.66,.75),(1,0)],u)
 return h

def stopping(t):
 # The last footprint has been placed. Let weight roll through the forefeet
 # and into the haunches without another four in-place steps.
 u=t/1.75
 h=mix(catch,stance,ease(u/.917))
 h['cl']=at([(0,0),(.133,.084),(.378,-.105),(.522,-.074),(.754,.037),(1,0)],u)
 h['hl']=-.68*h['cl']
 h['cu']+=at([(0,0),(.092,-.1),(.35,.062),(.61,-.056),(.78,.04),(1,0)],u)
 h['nod']+=at([(0,0),(.12,7),(.36,-4),(.68,.88),(1,0)],u)
 h['tail']+=at([(0,0),(.216,-4),(.57,8),(1,0)],u)
 return h

def leaps():
 # Single continuous score split exactly at the apex. Heights apply equally
 # to the body and weight-bearing paws. Additional offsets are the tucked feet.
 T=[0,.17,.32,.45,.56,.67,.78,.91,1.,1.09,1.23,1.34,1.46,1.58,1.77,2.04,2.25]
 D={}
 rows(D,T,
  hf=[0,-.07,-.22,-.24,-.11,.045,.092,.14,.15,.133,.082,.06,.12,.16,.09,0,0],
  cf=[0,-.12,-.24,-.13,.067,.17,.207,.163,.128,.131,.182,.18,.14,.093,.014,0,0],
  hu=[0,-.085,-.37,-.655,-.42,.025,.83,1.49,1.63,1.58,1.18,.62,.035,-.434,-.174,.023,0],
  cu=[0,-.27,-.62,-.47,.109,.72,1.27,1.615,1.65,1.505,.85,.05,-.506,-.369,-.096,-.01,0],
  arch=[0,.027,.142,.197,.041,-.12,-.154,-.03,.117,.157,.032,-.014,.096,.17,.041,0,0],
  neck=[0,4,7,1,-6,-7,-3,0,3,8,10,7,5,4,-1,.15,0],
  nod=[0,-1,-3,-5,-2,0,2,1,.9,-1,-2,-1,3,5,2,-.88,0],
  chestnod=[0,2,4,-3,-7,-8,-5,-2,1,5,8,7,4,-2,-1,0,0],
  hipnod=[0,2,-2,-6,-4,2,4,5,1,0,-2,-1,3,7,1,0,0],
  ears=[0,5,8,-4,-11,-18,-21,-20,-13,-11,-8,-3,-7,-1,8,3,0],
  tail=[0,-5,-9,-11,-7,-3,5,9,13,11,6,-1,-4,-11,-7,3,0],
  lift=[0,0,8,13,8,1,-6,-9,-5,2,12,17,21,17,7,-1,0],
  curl=[0,2,-3,-8,-12,-8,-4,1,7,13,12,9,7,2,-9,-2,0],
  tip=[0,3,6,1,-5,-9,-11,-6,-1,4,5,9,7,3,1,-3,0])
 for d,delay,reach,s in [('fl',0,.94,1),('fr',.035,1.,-1)]:
  D[d+'f']=[(0,0),(.417+delay,0),(.6+delay,.48*reach),(.777,.93*reach),(.97,.39*reach),(1.173,1.015*reach),(1.337+delay,.291*reach),(1.54+delay,.291*reach),(1.84+delay,0),(2.25,0)]
  D[d+'u']=[(0,0),(.417+delay,0),(.569,.48),(.731,1.376),(.93,2.04),(1,2.095),(1.17,1.33),(1.255,.53),(1.337+delay,0),(1.54+delay,0),(1.682+delay,.181),(1.84+delay,0),(2.25,0)]
  D[d+'r']=[(0,0),(.417+delay,0),(.62,-18),(.792,3),(.941,-22),(1,-27),(1.182,-6),(1.29,7),(1.337+delay,0),(2.25,0)]
  D[d+'F']=[(0,0),(.568,.096),(.748,.182),(.941,-.09),(1.211,.18),(1.442,.105),(1.86,0),(2.25,0)]
  D[d+'l']=[(0,0),(.417+delay,0),(.91,-.149*s),(1.337+delay,.12*s),(1.54+delay,.12*s),(1.84+delay,0),(2.25,0)]
 for d,delay,neutral in [('bl',0,-.145),('br',.036,.105)]:
  D[d+'f']=[(0,0),(.62+delay,0),(.782,neutral-.726),(.948,neutral-.385),(1.16,neutral+.44),(1.353,neutral+.656),(1.48+delay,0),(2.25,0)]
  D[d+'u']=[(0,0),(.62+delay,0),(.791,.756),(.951,1.52),(1,1.763),(1.156,1.81),(1.364,.703),(1.48+delay,0),(2.25,0)]
  D[d+'r']=[(0,0),(.62+delay,0),(.807,-27),(.945,-23),(1.09,-13),(1.24,9),(1.371,13),(1.48+delay,0),(2.25,0)]
  D[d+'F']=[(0,0),(.641,-.084),(.811,-.18),(1.,-.054),(1.344,.137),(1.73,.056),(2.14,0),(2.25,0)]
 from_stance(D,2.25)
 def part(a,b):
  return b-a,{k:[(0,at(q,a))]+[(t-a,z) for t,z in q if a<t<b]+[(b-a,at(q,b))] for k,q in D.items()}
 return part(0.,1.),part(1.,2.25)

def build():
 actions={k:cycle(k) for k in chart}
 actions.update({k:steps(k) for k in ['Left','Right','Sharp','Turn']})
 actions['Accel']=sample(64/24,launch)
 actions['Brake']=sample(2.25,braking)
 actions['Stop']=sample(1.75,stopping)
 actions['idle']=rest()
 actions['Jump'],actions['Land']=leaps()
 return actions
