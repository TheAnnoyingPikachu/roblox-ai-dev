"""Movement scores. Distances in standing hip heights, positive left / forward / up.
Frames are 24 Hz. Contacts are specified as *integers* and phases refer to
touchdown, not peak lift. Stride speed is loop pitch / loop duration.
"""
import json
from pathlib import Path
from math import sin,cos,pi,radians,ceil,hypot,floor

TAU=2*pi
KEYS=('walk','Trot','Run','Sprint','Reverse')
FEET=('fl','fr','bl','br')
# Frames per full stride, planted frames, ground displacement over that
# plant, mid-swing clearance, FL FR BL BR offsets. First walking footfall
# in a four-beat walk is usually a hind. The fastest feline strides have
# trailing hind compression, extended suspension and collected suspension.
PATTERNS={
 'cheetah':[
 (26,16,.53,.106, 6,19,0,13),(18,9,.55,.143, 9,0,0,9),
 (14,5,.51,.191, 7,5,0,12),(12,3,.484,.227, 6,5,0,11),(30,20,-.376,.087, 0,15,8,23)],
 'lion':[
 (32,21,.505,.093, 8,24,0,16),(22,12,.526,.135, 11,0,0,11),
 (18,7,.545,.18, 10,7,0,15),(14,5,.56,.205, 8,6,0,12),(36,24,-.37,.079, 0,18,9,27)],
 'jackal':[
 (24,15,.497,.112, 6,18,0,12),(16,8,.528,.146, 8,0,0,8),
 (14,6,.543,.172, 8,5,0,11),(12,4,.532,.208, 7,5,0,10),(28,18,-.355,.09, 0,14,7,21)],
 'giraffe':[
 (40,26,.437,.082, 6,26,0,20),(28,16,.455,.098, 3,17,0,14),
 (22,10,.46,.125, 13,9,0,18),(18,7,.472,.142, 11,8,0,15),(46,32,-.31,.062, 0,23,9,32)],
 'elephant':[
 (48,32,.454,.043, 11,35,0,24),(32,19,.471,.052, 7,23,0,16),
 (24,13,.48,.058, 5,17,0,12),(18,9,.49,.066, 4,13,0,9),(54,37,-.318,.037, 0,27,13,40)],
 'rhino':[
 (38,25,.464,.074, 9,28,0,19),(26,14,.478,.102, 13,0,0,13),
 (20,10,.485,.133, 12,8,0,16),(16,7,.49,.154, 9,6,0,13),(42,29,-.328,.062, 0,21,10,31)],
 'tortoise':[
 (64,49,.332,.068, 16,48,0,32),(48,35,.355,.075, 12,36,0,24),
 (38,27,.385,.081, 9,28,0,19),(32,21,.39,.088, 8,24,0,16),(72,55,-.242,.061, 0,36,18,54)],
 'meerkat':[
 (20,12,.422,.134, 0,0,0,10),(16,8,.442,.157, 0,0,0,8),
 (14,6,.466,.178, 0,0,0,7),(12,5,.472,.21, 0,0,0,6),(26,17,-.295,.103, 0,0,0,13)],
 'flamingo':[
 (36,22,.36,.141, 0,0,0,18),(26,15,.385,.158, 0,0,0,13),
 (20,10,.409,.176, 0,0,0,10),(16,7,.419,.19, 0,0,0,8),(40,27,-.29,.105, 0,0,0,20)]}
# An animal in heavy armour or with an ornate silhouette has a shorter,
# lower carriage. The air, light and electrical coats gain clearance and
# wider secondary movement instead. Stance timing remains frame exact.
# reach, clearance, idle accent, gait tail / ear follow, left preference
COATS={
 'dino':(.89,.89,.83,.76,-1),'war':(.87,.79,.74,.76,1),
 'ocean':(.98,1.04,1.18,1.23,-1),'frost':(.95,1.13,.89,1.07,1),
 'sahara':(.86,.86,1.15,.9,-1),'thunder':(1.02,1.09,1.21,1.13,1),
 'lightning':(1.05,1.14,1.15,1.25,-1),'hurricane':(1,1.12,1.12,1.14,-1),
 'diamond':(.954,.95,.85,.81,1),'amber':(.96,.936,.93,.91,-1),
 'acacia':(.925,.907,.79,.73,-1),'shadow':(.99,.91,1.25,.98,-1),
 'moon':(1.018,1.059,.85,1.29,1),'sun':(1,1,1,1,-1),
 'blackhole':(.938,1.095,.87,1.08,-1),'storm':(1.034,1.12,1.25,1.21,-1),
 'star':(1,1.171,1.13,1.22,1),'phoenix':(1.04,1.11,1.09,1.25,1),
 'thunderbird':(.99,1.09,1.18,1.15,-1),'peacock':(.93,1.125,.91,.86,-1),
 'zeus':(1.02,1.081,1.26,1.23,1),'odin':(.94,.98,.84,.89,-1),
 'sphinx':(.846,.895,.83,.79,1),'pharaoh':(.949,.934,1.15,.94,1),
 'earth':(.92,.89,.86,.84,1),'crystal':(.94,.935,.992,.91,-1),
 'lava':(.979,1.077,1.16,1.09,-1),'island':(.916,.95,.88,.72,1),
 'mesa':(.90,.92,.92,.80,-1),'woodland':(.973,.987,.96,.79,-1),
 'gemshell':(.875,.931,.917,.84,1)}
# Eye line, ear set, neck and body phrasing at rest. Timestamps sit inside
# one loop. A pause before the small second look keeps awareness irregular.
# duration, first glance, second glance, yaw, pitch, tilt, lateral sway, tail
IDLES={
 'cheetah':(6,.189,.563,15,-5,3,.034,18),'lion':(8,.312,.76,10,4,2,.035,15),
 'jackal':(6.5,.147,.676,18,5,6,.043,21),'giraffe':(9,.293,.717,13,3,4,.026,16),
 'rhino':(8,.358,.773,6,-5,2,.043,10),'elephant':(9,.237,.683,6,-2,1,.021,18),
 'tortoise':(10,.35,.705,8,5,1,.032,4),'meerkat':(5.5,.17,.51,23,6,7,.068,12),
 'flamingo':(7.5,.201,.662,14,-7,6,.046,8)}

def clip(x):return max(0., min(1.,x))
def ease(x):
 x=clip(x)
 return x*x*(3.-2.*x)
def gate(x,a,b,c,d):return ease((x-a)/(b-a))*(1.-ease((x-c)/(d-c)))
def blend(a,b,u):return {n:(1-u)*a.get(n,0)+u*b.get(n,0) for n in a.keys()|b.keys()}
def mix(a,b,u):return a+(b-a)*u
def write(table,key,label,n,fn,edges=()):
 # Dense keys preserve exact stance velocity after downstream shape-
 # preserving interpolation. Add a pair immediately beside each contact.
 times={i*.5 for i in range(2*n+1)}
 for t in edges:
  for dt in (-.025,.025):
   if 0<t+dt<n:times.add(t+dt)
 frames=sorted(times)
 poses=[fn(f/n) for f in frames]
 channels=sorted(set().union(*(p.keys() for p in poses)))
 tracks={c:[(f/24,p.get(c,0.)) for f,p in zip(frames,poses)] for c in channels}
 table[key]=n/24,tracks,label
def specs(k):
 species,_,variant=k.partition('_')
 reach,h,accent,trail,side=COATS.get(variant,(1,1,1,1,1))
 return {key:(N,M,D*reach,H*h,phase) for key,(N,M,D,H,*phase) in zip(KEYS,PATTERNS[species])}
def speeds(k):return {n:24*D/M for n,(N,M,D,H,phase) in specs(k).items()}

def build(k,animal,book,pivots=None):
 a=animal
 biped=a in ('meerkat','flamingo')
 feet=FEET[2:] if biped else FEET
 bird=a=='flamingo'
 cat=a in ('cheetah','lion','jackal')
 hard=a in ('tortoise','elephant','rhino')
 coat=k.partition('_')[2]
 reach,rise,alert,follow,hand=COATS.get(coat,(1.,1.,1.,1.,1))
 table={}
 profiles=specs(k)
 # Fit the turning radius to the actual foot ring of this mesh.
 bind=Path(__file__).with_name(k)/'orig.json'
 if pivots is not None or bind.exists():
  P=pivots if pivots is not None else json.loads(bind.read_text(encoding='utf-8-sig'))
  height=(P['leg_bl'][2]+P['leg_br'][2])*.5
  pads={d:(P.get('foot_'+d,P['leg_'+d])[0]/height,-P.get('foot_'+d,P['leg_'+d])[1]/height) for d in feet}
 else:
  pads={d:((.36 if d[1]=='l' else -.36),(.65 if d[0]=='f' else -.65)) for d in feet}
 cx=sum(p[0] for p in pads.values())/len(feet)
 cf=sum(p[1] for p in pads.values())/len(feet)
 radius=max(hypot(x-cx,f-cf) for x,f in pads.values())

 def foot(p,d,f=0,u=0,left=0,toe=0,turn=0):
  p[d+'F']=f;p[d+'U']=u;p[d+'L']=left;p[d+'r']=toe;p[d+'y']=turn
  p[d+'s']=f*((.255 if cat else .176) if d[0]=='f' else .122)

 # Idles breathe through a long quiet exhale. Each species gets a second
 # task: ranging scent, watching a herd, flicking a fly or balancing a fan.
 def idle(x):
  dur,t,v,yaw,nod,tilt,weight,tail=IDLES[a]
  lookWidth=.047 if a in ('meerkat','jackal') else .079 if cat else .13
  lead=gate(x,t-lookWidth,t,t+.047,t+.177)
  check=gate(x,v-lookWidth*1.26,v,v+.041,v+.208)
  notice=(lead-.81*check)*alert*hand
  breath=(1-cos(4*pi*x))*.43*(.91+.09*sin(TAU*x))
  blink=gate(x,t+.088,t+.088+.105/dur,t+.088+.16/dur,t+.088+.345/dur)
  blink+=gate(x,.864,.864+.13/dur,.864+.18/dur,.864+.302/dur)
  p=dict(breath=breath,blink=blink,look=yaw*notice,nod=nod*(lead-.45*check)+breath*1.2,tilt=tilt*notice,
    U=-weight*(.35*breath+.22*abs(notice)),L=weight*hand*sin(TAU*x),roll=hand*.88*sin(TAU*x),
    chestU=.011*breath,hipL=-.32*weight*notice,hipU=-.24*weight*check,
    tail=tail*hand*follow*(sin(TAU*x)*.55+sin(4*pi*x)*.19-.69*check+.62*lead),wag=4*lead)
  if cat or a in ('rhino','elephant','giraffe'):
   p.update(earL=follow*(13*gate(x,.088,.104,.107,.146)+6*check),
            earR=follow*(11*gate(x,.419,.443,.45,.493)+5*lead))
  if a=='cheetah':
   p.update(neck=-3.5*lead-2*check,arch=2*check,F=.032*(lead-check),chestU=-.045*lead)
   p['tail']+=9*hand*sin(10*pi*x)*gate(x,.6,.732,.842,.975)
  elif a=='lion':p.update(crest=4*breath-5*lead+3*check,neck=2.5*lead-1.3*check,jaw=4*breath)
  elif a=='jackal':p.update(earR=p['earR']-8*check,neck=3.5*lead,bend=5*notice,nod=7*lead+3*sin(22*pi*x)*check)
  elif a=='giraffe':p.update(neck=2.5*lead-2*check,bend=3.5*notice,jaw=(2-2*cos(16*pi*x))*check)
  elif a=='elephant':p.update(trunk=4*breath+9*lead,sway=6*hand*sin(TAU*x),earR=p['earR']+7*lead,earL=p['earL']+6*lead)
  elif a=='meerkat':
   scan=gate(x,.658,.684,.759,.795)
   p.update(look=p['look']+scan*13*hand,neck=4*lead-3*scan,reachL=7*lead+3*breath,reachR=6*check+3*breath)
  elif bird:p.update(neck=-3*lead+4*check,bend=6*notice,flapL=6*lead+2*breath,flapR=8*check+2*breath)
  elif a=='tortoise':p.update(retract=.18*check,neck=4*lead-2*check,crest=2*breath)
  else:
   sniff=gate(x,.56,.601,.676,.711)
   p.update(F=.026*lead,neck=-3*lead,nod=p['nod']+1.4*sin(26*pi*x)*sniff,chestU=-.043*lead,jaw=3.5*sniff)
  return p
 write(table,'idle',dict(cheetah='Range scan',lion='Proud idle',jackal='Listen',giraffe='Survey',elephant='Quiet sway',
        rhino='Test the air',meerkat='On watch',flamingo='Poise',tortoise='Breathe')[a],int(IDLES[a][0]*24),idle)

 def stride(key,phase):
  N,M,D,H,starts=profiles[key]
  duty=M/N
  phase=round(phase%1,11)
  kspeed=(.16,.49,.78,1.,.10)[KEYS.index(key)]
  backwards=key=='Reverse'
  fast=key in ('Run','Sprint')
  gallop=fast and (cat or a in ('giraffe','rhino'))
  row={};load={}
  alpha=TAU*phase
  s=sin(alpha);c=cos(alpha);wave=sin(2*alpha);bob=cos(2*alpha)
  for d in feet:
   sign=1 if d[1]=='l' else -1
   fore=d[0]=='f'
   theta=round(phase-starts[FEET.index(d)]/N,10)%1
   load[d]=max(0.,sin(pi*clip(theta/duty)))**1.16
   u=clip((theta-duty)/(1-duty))
   if theta<=duty+1e-9:
    foot(row,d,D*(.5-theta/duty))
    continue
   # Small, smooth reversal lobes keep pad velocity continuous at either
   # end of support. Recovery rolls from toe push through a level landing.
   ramp=.096 if gallop else .134
   lead=-D*(1-duty)/duty
   bottom=-.5*D+.5*lead*ramp
   if u<ramp:f=-D*.5+lead*u*(1-.5*u/ramp)
   elif u>1-ramp:f=D*.5-lead*(1-u)*(1-.5*(1-u)/ramp)
   else:
    w=(u-ramp)/(1-2*ramp)
    w+=sin(pi*w)*(.027 if fore else -.028)
    f=mix(bottom,-bottom,ease(w))
   peak=.415 if fore else .493
   arc=gate(u,0,peak,peak,1)
   h=H*arc*(1 if (fore or biped) else .935)
   spread=(.058 if hard else .031 if cat else .022)*arc*sign
   strength=22 if cat else 15 if biped else 10.5 if a=='giraffe' else 7
   pitch=strength*(.75+.39*kspeed)*(-gate(u,0,.246,.268,.56)+.54*gate(u,.54,.741,.789,1))
   foot(row,d,f,h,spread,pitch*(-1 if backwards else 1),sign*arc*(2.6 if hard else 1.61))
  # The weighted pair drives the sideways shift. In a suspended rotary
  # gallop the two body halves gather and lengthen on opposite beats.
  back=load['bl']-load['br'];front=load.get('fl',0)-load.get('fr',0)
  drive=.5*((load.get('fl',0)+load.get('fr',0))-(load['bl']+load['br']))
  span=sin(alpha-.37) if gallop else -.35*wave
  pulse=-cos(alpha-.48) if gallop else -bob
  bend=(.021+.055*kspeed) if cat else .015+.011*kspeed
  limit=.047+.024*kspeed if not cat else .063+.047*kspeed
  row.update(U=-limit+(.012+.014*kspeed)*pulse,
    chestU=-.016*drive-.011*wave,hipU=.019*drive+.009*wave,
    chestL=.033*front,hipL=.028*back,L=.016*(front+back),roll=.83*(front+back),
    pitch=-1.21*drive, yaw=1.24*(back-front), chestF=bend*span,hipF=-.86*bend*span,
    arch=(6.7 if cat else 2.5)*kspeed*span,breath=.34+.21*pulse,
    neck=-.68*wave+.56*bob,nod=.85*wave-.615*bob+.5*drive,tilt=.59*s,
    look=(6.6*hand if backwards else .68*s),bend=1.43*c,
    earL=3.4*kspeed+2.46*wave,earR=3.4*kspeed+1.81*bob,
    tail=follow*(8*s-4*c),wag=kspeed*(11+4*pulse))
  if gallop:
   row.update(pitch=-3.7*drive,neck=1.52*drive-2.5*kspeed,nod=1.9*drive+1.8*kspeed,
              tail=follow*(4.9*c+2.12*s),wag=11*kspeed-5.7*span)
  if cat:
   row['earL']+=11*kspeed;row['earR']+=10*kspeed
   row['jaw']=max(0,kspeed-.47)*(6+2.1*pulse)
   if a=='cheetah':
    row.update(F=.019*span,neck=row['neck']-4.2*kspeed,tail=follow*(12.6*s-7.51*c)*(1-.47*kspeed),
               arch=(8.8 if fast else 3.3)*span)
   elif a=='lion':row.update(crest=(1.34+3.65*kspeed)*cos((1 if gallop else 2)*alpha-.82),tail=row['tail']*1.27)
   else:row.update(wag=16+kspeed*6+3*s,look=row['look']+.76*wave,tail=row['tail']*1.26)
  elif a=='giraffe':
   row.update(roll=1.25*(back+front),neck=(-2.5*wave if not gallop else 3.94*drive)-2.8*kspeed,
    nod=(1.8*wave if not gallop else -2.1*drive)+kspeed,bend=1.8*s,tail=follow*(9*c-3*wave))
  elif a=='elephant':row.update(trunk=3+9*kspeed+2.36*bob,sway=follow*(5*s-2*c),earL=5*kspeed+4*s,earR=5*kspeed-4*s)
  elif a=='rhino':row.update(neck=row['neck']-5.8*kspeed,nod=row['nod']-2.68*kspeed,tail=row['tail']*.81,chestU=row['chestU']-.025*kspeed)
  elif a=='tortoise':row.update(arch=0,roll=.71*(front+back),yaw=1.82*s,tail=row['tail']*.4,neck=1.71*wave,retract=.11*(1+bob) if backwards else .035*(1-pulse))
  elif bird:
   row.update(neck=-2.8*kspeed-1.2*wave,nod=2.5*kspeed+1.42*wave,
    L=.047*back,roll=1.97*back,flapL=4+kspeed**2*follow*(24+11*sin(alpha-.76))+3*s,
    flapR=4+kspeed**2*follow*(24+11*sin(alpha-.76))-3*s,tail=row['tail']*.41)
  elif a=='meerkat':row.update(L=.059*back,roll=1.48*back,reachL=4+(8+12*kspeed)*sin(alpha-.69),reachR=4-(8+12*kspeed)*sin(alpha-.69),pitch=-3.72*kspeed+.78*wave,tail=follow*(6*s-4.2*c))
  return row

 names=('Walk','Trot','Run','Sprint','Back up')
 if bird:names=('Wade','High step','Run','Wing dash','Back up')
 elif a=='giraffe':names=('Walk','Pace','Run','Gallop','Back up')
 elif a=='rhino':names=('Walk','Trot','Run','Charge','Back up')
 elif a=='elephant':names=('Walk','Amble','Run','Charge','Back up')
 elif a=='tortoise':names=('Walk','Hustle','Scurry','Rush','Back up')
 for key,label in zip(KEYS,names):
  N,M,D,H,starts=profiles[key]
  n=N*ceil(47/N)
  edge=[t for t in range(n+1) if any((t-start)%N in (0,M) for start in starts)]
  write(table,key,label,n,lambda x:stride(key,x*(n//N)),edge)

 # Accelerate in stride-space. For q integrated cycles the floor moves
 # D*q/duty. Each first print starts under the hip, leaves the floor on
 # its own beat and joins the regular trajectory in the air. Reversing
 # the construction captures the last print on braking without a skid.
 brace=dict(U=-.058 if hard else -.081,chestU=-.017,hipU=.007,F=.026,
            neck=-1.2,nod=2.1,tail=-4*hand,earL=2,earR=3,arch=.73)
 if a=='elephant':brace.update(trunk=6,sway=2.5*hand)
 if bird:brace.update(flapL=12,flapR=12)
 if a=='meerkat':brace.update(reachL=8,reachR=6)
 def transition(label,key,reverse):
  N,M,D,H,starts=profiles[key]
  duty=M/N;step=1-duty
  sign=-1 if reverse else 1
  # Pick an initial phase with well separated releases and no long
  # over-extension. Integer frame duration gives exact final cadence.
  choices=[]
  for frames in range(2*N+2,4*N+1):
   count=frames/(2*N)
   plan={}
   for d in feet:
    landing=(count+sign*starts[FEET.index(d)]/N-(duty if reverse else 0))%1
    if landing<.085:landing+=1
    release=min(.493*duty,max(0,landing-step))
    plan[d]=release,landing
   releases=[t[0] for t in plan.values()]
   touches=[t[1] for t in plan.values()]
   error=sum((landing-release-step)**2 for release,landing in plan.values())
   error+=sum(max(0,.23-tt)**2*5 for tt in touches)
   error+=2*max(0,min(touches)-max(releases))**2
   error+=.14*(count-1.52)**2
   choices.append((error,frames,count,plan))
  _,frames,count,plan=min(choices)
  def roll(x):
   value=1-x if reverse else x
   q=count*value*value
   phase=sign*(q-count)
   target=stride(key,phase)
   p=blend(brace if reverse else {},target,ease(value/.57))
   power=gate(value,0,.23,.373,.877)
   p['chestU']-=.029*power
   p['F']=p.get('F',0)+sign*.035*power
   p['neck']-=sign*(2.85 if cat else 1.6)*power
   p['hipL']+=.018*hand*power
   p['wag']+=4.2*power
   for d in feet:
    start,end=plan[d]
    if q>end:
     for suffix in ('U','F','L','s','r','y'):p[d+suffix]=target[d+suffix]
     continue
    # A sole at constant ground velocity at both ends. Swing in time
    # instead of distance near zero speed to avoid a last-frame snap.
    a0=(start/count)**.5;a1=(end/count)**.5
    t=clip((value-a0)/(a1-a0))
    arc=gate(t,0,.439,.487,1)
    ramp=min(.05*duty,.143*(end-start))
    if q<start:f=-q/duty
    elif q<start+ramp:f=-(q-.5*(q-start)**2/ramp)/duty
    elif q>end-ramp:f=.5+(end-q)*(1-.5*(end-q)/ramp)/duty
    else:
     lo=((start+ramp)/count)**.5;hi=((end-ramp)/count)**.5
     f=mix(-(start+.5*ramp)/duty,.5+.5*ramp/duty,ease((value-lo)/(hi-lo)))
    f*=sign*D
    left=1 if d[1]=='l' else -1
    foot(p,d,f,H*.91*arc,.027*left*arc,sign*(t-.544)*33*arc,1.42*left*arc)
   return p
  write(table,label,'Brake' if reverse else 'Accelerate',frames,roll)
 transition('Accel','Run',False)
 transition('Brake','Sprint',True)
 def stop(x):
  p=blend(brace,{},ease(x/.87));w=gate(x,0,.126,.166,.37)
  ring=sin(4*pi*x)*gate(x,0,.059,.21,.92)
  p.update(chestU=p['chestU']-.024*w+.009*ring,neck=p['neck']-.89*ring,nod=p['nod']+1.22*ring,
           bend=hand*1.84*ring,tilt=-.97*ring,tail=p['tail']-7*hand*ring,L=.018*hand*ring,
           breath=.67*gate(x,.132,.39,.44,.955))
  if a=='elephant':p['sway']+=hand*8*ring
  if bird:p['flapR']+=5*gate(x,.16,.42,.451,.76)
  return p
 write(table,'Stop','Settle',round(18+.57*profiles['walk'][0]),stop)

 def turn(key,amount):
  # Pivot around the middle of the feet, which is seldom the asset
  # origin. Contact angles are world angles. A foot draws the arc to
  # its next print only during that foot's swing.
  sign=1 if amount>0 else -1
  stepAngle=min(41 if biped else 32, 26/max(.12,radius))
  rounds=max(2,ceil(abs(amount)/stepAngle))
  fast=key=='Sharp'
  frames=round(rounds*(max(16,min(33,profiles['walk'][0]*.77)) if fast else max(21,min(44,profiles['walk'][0]*.94))))
  def course(t):
   t=clip(t)
   if t<.18:u=.5*t*t/.18
   elif t>.82:u=.82-.5*(1-t)**2/.18
   else:u=t-.09
   return amount*u/.82
  order=('bl','br') if biped else ('fl','br','fr','bl')
  if sign<0:order=tuple(d[0]+('r' if d[1]=='l' else 'l') for d in order)
  airborne=.382 if biped else .316 if not hard else .277
  interval=rounds+(airborne-.78/len(order))+.136
  beats={}
  for j,d in enumerate(order):
   first=(.058+.82*j/len(order))
   beats[d]=[]
   for i in range(rounds):
    begin=(first+i)/interval
    end=(first+i+airborne)/interval
    goal=course((first+i+(1+airborne)*.5)/interval) if i<rounds-1 else amount
    beats[d].append((begin,end,goal))
  def pivot(x):
   spin=course(x);theta=radians(spin);c=cos(theta);s=sin(theta)
   anticipate=gate(x,0,.131,.634,.986)
   lean=gate(x,.011,.184,.721,1)
   step=sin(TAU*rounds*x)*lean
   p=dict(turn=spin,strafe=cx*(1-c)-cf*s,travel=cf*(1-c)+cx*s,
     U=-.052*lean+.009*step,hipU=.012*step,chestU=-.011*step,
     L=sign*(.026*lean-.024*step),hipL=sign*.017*step,
     yaw=sign*2.17*anticipate,roll=sign*1.72*lean,neck=-1.4*lean,
     look=sign*(11 if cat or biped else 5.66)*anticipate,bend=sign*4.42*anticipate,
     tilt=-sign*1.31*anticipate,tail=sign*follow*(-10.9*lean-3.8*step),wag=4.2*lean,
     earL=(7 if sign>0 else 2)*anticipate,earR=(7 if sign<0 else 2)*anticipate)
   if bird:p.update(flapL=(12-7*sign)*lean,flapR=(12+7*sign)*lean)
   if a=='elephant':p.update(trunk=5*lean,sway=sign*(5*anticipate-3*step))
   if a=='meerkat':p.update(reachL=6*lean+5*step,reachR=6*lean-5*step)
   for d in feet:
    last=0;u=0;at=0
    for begin,end,goal in beats[d]:
     if x<begin:break
     u=clip((x-begin)/(end-begin));at=mix(last,goal,ease(u))
     last=goal
    arc=sin(pi*u)**2 if 0<u<1 else 0.
    off=at-spin
    z=radians(off);c=cos(z);s=sin(z)
    left,fw=pads[d];left-=cx;fw-=cf
    out=1 if d[1]=='l' else -1
    foot(p,d,fw*(c-1)-left*s,profiles['walk'][3]*(1.18 if fast else 1.)*arc,
         left*(c-1)+fw*s+out*.015*arc,(u-.53)*17*arc,off)
   return p
  write(table,key,{'Turn':'Step turn','Left':'Turn left','Right':'Turn right','Sharp':'Cut back'}[key],frames,pivot)
 sweep=1 if a!='tortoise' else .68
 for key,angle in (('Turn',34*hand),('Left',63),('Right',-63),('Sharp',93*hand)):turn(key,angle*sweep)

 # The two halves share one timed score. Large column-legged species
 # negotiate a low obstacle with overlapping support rather than fly.
 if hard or a=='giraffe':
  def clear(x):
   look=gate(x,0,.132,.61,.98)
   load=gate(x,0,.142,.882,1)
   rock=sin(4*pi*x)*load
   p=dict(U=-.053*load+.008*rock,F=.028*load-.035*rock,L=-.034*rock,
     chestU=-.023*rock,hipU=.023*rock,chestL=-.014*rock,hipL=.014*rock,
     tilt=rock,neck=-2.1*look+1.52*rock,nod=-2.82*look,bend=1.64*rock,
     tail=follow*(9*rock-4*look),wag=3*look)
   if a=='elephant':p.update(trunk=14*look,sway=-5*rock,earL=5*look,earR=3*look)
   if a=='tortoise':p.update(neck=4*look,retract=.15*gate(x,0,.082,.137,.321))
   factor=dict(elephant=.81,rhino=1.,tortoise=.70,giraffe=1.01)[a]
   for d,start,end,off,finish,dx in (('fl',.043,.232,.553,.688,.205),('fr',.245,.427,.716,.828,.177),
                            ('bl',.438,.581,.831,.93,.117),('br',.59,.707,.904,.986,.099)):
    u=clip((x-start)/(end-start)); v=clip((x-off)/(finish-off))
    high=gate(u,0,.398,.549,1)
    reset=sin(pi*v)**2
    clear=(.163*high+.055*reset)*factor
    foot(p,d,dx*(ease(u)-ease(v))*factor,clear,(1 if d[1]=='l' else -1)*clear*.212,
         ((u-.409)*22*high+3*reset)*factor)
   return p
  f=round(31+.412*profiles['walk'][0])
  write(table,'Jump','Step over',f,lambda x:clear(x*.5))
  write(table,'Land','Step down',f,lambda x:clear(.5+x*.5))
 else:
  jump,land,high={'lion':(24,24,.33),'cheetah':(18,18,.47),'jackal':(18,19,.396),
                   'meerkat':(17,18,.41),'flamingo':(23,25,.348)}[a]
  def spring(t):
   # t=0 at apex. Forefeet leave first and touch first. The hinds do
   # most of the pushing while the chest starts to recover.
   up=gate(t,-1,-.566,-.47,-.265);down=gate(t,.265,.471,.507,.926)
   air=max(0.,1.-(t/.348)**2)
   coil=up+down
   sweep=gate(t,-.66,-.235,.108,.441)
   lean=gate(t,-.58,-.262,-.213,.052)-gate(t,.013,.309,.38,.653)
   p=dict(U=-(.14 if cat else .104)*coil-.028*air,lift=high*air,
    F=-.033*up+.031*down,chestU=.03*lean-.017*down,hipU=-.031*lean,
    pitch=3.1*lean,neck=-3.95*coil+1.5*lean,nod=-2*lean+1.6*air,
    arch=4.1*coil-1.65*air,tail=6.42*hand*lean*follow, wag=11*sweep-6*down,
    earL=10*sweep,earR=9*sweep,crest=4*lean-2*down)
   if bird:
    wing=follow*(42*gate(t,-.837,-.441,-.398,-.042)+28*gate(t,-.025,.306,.367,.821))
    p.update(flapL=wing,flapR=wing)
   if a=='meerkat':p.update(reachL=16*sweep-6*down,reachR=13*sweep-5*down)
   for d in feet:
    fore=d[0]=='f';left=1 if d[1]=='l' else -1
    start=-.496 if fore else -.373
    end=.373 if fore or biped else .497
    v=gate(t,start,-.148,.108,end)
    extend=gate(t,start,-.24,.019,end)
    f=.176*extend if fore else -.12*v+.185*gate(t,-.09,.197,.251,end)
    foot(p,d,f,(.131 if fore else .155)*v,.033*left*v,(-14*v+19*gate(t,.008,.18,.21,end)))
   return p
  write(table,'Jump','Leap' if cat else 'Lift off',jump,lambda x:spring(x-1))
  write(table,'Land','Land',land,spring)
 return table
