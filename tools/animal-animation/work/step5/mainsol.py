import bpy as b, os,sys,math,json,numpy as np,time
from mathutils import Vector as V, Matrix as M, Quaternion as Q, Euler as E
from math import pi,sin,cos,radians as R
D=os.path.abspath('work/sol')
b.ops.wm.open_mainfile(filepath=D+'/SunLion_Fit.blend',use_scripts=False)
sc=b.context.scene
rig=next(o for o in sc.objects if o.name.startswith("02 •"))
mesh=next(o for o in sc.objects if o.type=='MESH' and o.name.startswith('Sun Lion'))
guide=json.load(open(D+'/guide.json'))
def xyz(a):return V((-a[0],a[2],a[1]))
names=[a[0] for a in guide['bind']]
P={n:xyz(v) for n,*v in guide['bind']}
idx={n:i for i,n in enumerate(names)}
pb=rig.pose.bones
ctrl=['torso','chest','hips','neck','head','jaw_master','tail_master.001']
for n in ('foot_ik','hand_ik','shoulder','ear'):ctrl.extend([n+'.L',n+'.R'])
game=['SOL-'+n for n in names]
channels=[pb[n] for n in ctrl+game]
for o in channels:o.rotation_mode='QUATERNION'
driven=[(pb['SOL-'+n],pb['SOL-'+n].parent) for n in names]
def rot(x=0,y=0,z=0):return E((R(x),R(y),R(z)),'XYZ').to_quaternion()
def axis(v):
 return Q(v.normalized(),v.length) if v.length>1.e-7 else Q()
def soft(x):
 x=min(1,max(0,x));return x*x*(3-2*x)
def beat(t,a,b,c,d):return soft((t-a)/(b-a))*soft((d-t)/(d-c))
def apply(n,p=V((0,0,0)),q=Q()):
 obj=pb[n]
 obj.location=p
 obj.rotation_quaternion=q
def write_action(key,T,poses):
 ac=b.data.actions.new('SOL  |  '+key);ac.use_fake_user=True
 slot=ac.slots.new(id_type='OBJECT',name=rig.name)
 layer=ac.layers.new('Performance')
 strip=layer.strips.new(type='KEYFRAME')
 bag=strip.channelbag(slot,ensure=True)
 T=np.asarray(T,dtype='f')
 for i,o in enumerate(channels):
  x=poses[:,i,:]
  for j in range(1,len(T)):
   if np.dot(x[j-1,3:],x[j,3:])<0:x[j,3:]*=-1
  for k in range(7):
   field='location' if k<3 else 'rotation_quaternion'
   constant=np.ptp(x[:,k])<.000002
   c=bag.fcurves.new(o.path_from_id(field),index=k if k<3 else k-3)
   ids=[0,len(T)-1] if constant else slice(None)
   c.keyframe_points.add(len(T[ids]))
   c.keyframe_points.foreach_set('co',np.column_stack([T[ids],x[ids,k]]).ravel())
   for pt in c.keyframe_points:pt.interpolation='LINEAR'
   c.update()
 return ac
labels=['Watchful idle','Walk','Run','Sprint','Stepping turn','Brake','Lie down','Sleep','Wake and rise','Rest','Drink','Eat','Groom','Stretch','Look around','Mane shake','Claw strike','Heavy slam','Solar Pounce','Solar Flare','Sunfall','Roar','Recoil','Defeat','Victory','Knockout']
# Evaluate the actual skinned surface, including the lower fringe of the mane.
vertices=np.array([v.co[:] for v in mesh.data.vertices])
weights=np.zeros((len(vertices),len(names)))
for v in mesh.data.vertices:
 for g in v.groups:weights[v.index,idx[mesh.vertex_groups[g.group].name[4:]]]=g.weight
influences=[]
for i,k in enumerate(names):
 inds=np.where(weights[:,i]>0)[0]
 influences.append((k,inds,vertices[inds]-np.array(P[k]),weights[inds,i]))
chestSupport=['leg_fr','leg_fl','lower_fr','lower_fl','BladeR','BladeL','chest','spine','RibL','RibR']
def surface(body,ang):
 y=np.zeros(len(vertices))
 for node,ids,offset,amount in influences:
  y[ids]+=(offset@np.array(ang[node].to_matrix()[2])+body[node].z)*amount
 return y
def lift(body,height,group,maximum):
 strength=np.sum(weights[:,[idx[k] for k in group]],axis=1)
 sel=(strength>.08)&(height<.035)
 if not np.any(sel):return
 correction=min(maximum,float(np.max((.035-height[sel])/strength[sel])))
 if correction>0:
  for k in group:body[k].z+=correction
  height+=correction*strength

def calculate(key,n,length):
 takeName=key
 key={"Alert":"idle","Drowsy":"idle","LieCurl":"Lie","SleepCurl":"Sleep","Rise":"Wake","Scratch":"Groom","Chew":"Eat","Sip":"Drink","Yawn":"idle","Shake":"idle","Sniff":"idle","Battle":"idle","Claw":"attack","Guard":"idle","RecoilR":"hit"}.get(takeName,key)
 raw=auth(key,n,length)
 out=np.zeros((n+1,len(names),6),float);bars=np.zeros((n+1,len(channels),7),dtype='f')
 loops=key in ('walk','Run','Sprint','idle','Sleep','Watch')
 locomotion=key in ('walk','Run','Sprint','Trot','Accel','Brake','Reverse')
 fast=key in ('Run','Sprint')
 # Filter knee jitter before contact solving. Keep paw and cuff tracks together.
 limbs=[idx[k] for k in names if k.startswith(('leg_','lower_'))]
 if key in ('walk','Run','Sprint','idle','Sleep','Trot','Reverse'):
  width=min(9,n//5)
  for h in range(width):
   a=.5*(1-soft(h/width))
   diff=(raw[-1-h]-raw[h])*a
   if key!='idle' and key!='Sleep':
    diff[:12]=0;diff[16:]=0
   raw[h]+=diff;raw[-1-h]-=diff
 padded=np.pad(raw[:,limbs],((2,2),(0,0),(0,0)),mode='edge')
 if key in ('walk','Run','Sprint','Trot','Reverse'):
  padded[:2]=raw[-3:-1,limbs]
  padded[-2:]=raw[1:3,limbs]
 softened=sum(padded[i:i+n+1]*w for i,w in enumerate([1,4,6,4,1]))/16
 raw[:,limbs]=softened*.75+raw[:,limbs]*.25
 if key in ('Jump','Land'):
  raw[:,limbs]=padded[2:-2]
 # Lateral weight carried across the stance diagonal, then a softer trailing recovery.
 for j,frame in enumerate(raw):
  t=j*length/n;u=j/n
  body={k:P[k]+xyz(r[:3]) for k,r in zip(names,frame)}
  ang={k:axis(xyz(r[3:])) for k,r in zip(names,frame)}
  if key=='walk': stride=u*6
  elif fast:
   a=min(t,8-t,.86);x=.5*a+.25*a*a/.86
   stride=u*(17 if key=='Sprint' else 14)
  elif key=='Trot':stride=5*u
  elif key=='Reverse':stride=3*u
  elif key in ('Accel','Brake'):stride=3.84*u
  else: stride=0
  w=stride*2*pi
  cycle=2*pi*u
  breath=sin(cycle*(3 if key=='Sleep' else 2))
  shift=cos(w-.74)
  power=key in ('attack','Heavy','pounce','flare','sunfall','win','magic')
  strike=beat(t,.225,.42,.465,.81) if key=='attack' else 0
  tuck=beat(t,.05,.19,.24,.388) if key=='attack' else 0
  hit={'Heavy':.92,'pounce':19/24,'sunfall':82/24,'flare':34/24,'magic':.92}.get(key,0)
  impact=beat(t,hit-.15,hit+.02,hit+.09,hit+.43) if hit else 0
  calm=key in ('idle','Watch','Sleep')
  awake=key in ('idle','Watch')
  if awake:
   glance=beat(u,.025,.162,.31,.49)-.74*beat(u,.5,.68,.77,.96)
   headExtra=rot(1.55*breath,1.8*glance,7.1*glance)
  else:headExtra=Q()
  if locomotion:headExtra=rot((2.5 if fast else 1.5)*sin(2*w-.41),-1.3*shift,1.5*shift)
  if power:headExtra=rot(-5.4*tuck+3.6*strike+2*impact,1.5*strike,6.4*tuck-8.7*strike)
  # Keep features and mane in skull space. Never let eyes follow separate world tracks.
  def orbit(pivot,delta,q,bones):
   pv=body[pivot].copy()
   for k in bones:
    body[k]=pv+delta+q@(body[k]-pv);ang[k]=q@ang[k]
  face=['head','Jaw','Muzzle','EarL','EarR','BrowL','BrowR','RuffL','RuffR','Bib','Crest']
  if awake or power or locomotion:
   orbit("neck1",V((0,0,0)),headExtra,face)
   ang['neck1']=headExtra@ang['neck1']
  if locomotion or awake or power:
   sway=(.105*shift if locomotion else .09*sin(cycle) if awake else .16*tuck-.24*strike)
   load=(.064*sin(2*w-.6) if locomotion else .039*breath if awake else -.082*tuck-.115*impact)
   shift3=V((sway,0,load))
   for k in ['neck1','chest','BladeL','BladeR']+face:body[k]+=shift3
   for k in ['RibL','RibR','spine']:body[k]+=shift3*.46
   ang['chest']=rot(-2.2*impact,-sway*10,3*tuck-4*strike)@ang['chest']
  if awake or locomotion or power:
   for side,sgn in [('L',1),('R',-1)]:
    bld='Blade'+side
    load=(sgn*cos(w-.95) if locomotion else sgn*(strike-tuck))
    body[bld]+=V((sgn*.024*breath,-.085*load,-.075*load))
    ang[bld]=rot(load*2.9,0,sgn*1.8*load)@ang[bld]
    flick=beat(u,.22,.239,.251,.282) if side=='L' else beat(u,.71,.739,.745,.79)
    ang['Ear'+side]=ang['Ear'+side]@rot(10*flick,sgn*4*flick,sgn*10*flick)
    ang['Ruff'+side]=ang['Ruff'+side]@rot(1.25*load,-1.1*sgn*breath,sgn*(2*impact+strike))
   ang['Crest']=ang['Crest']@rot(2.5*sin(w-1.2) if locomotion else 1.5*breath,1.5*strike,3*tuck-3.5*strike)
   ang['Jaw']=ang['Jaw']@rot(3.1*strike+2.7*impact+(.65*(1+breath) if awake else 0))
  if key=='Groom':
   # Small licks at the raised inside paw without turning the muzzle away from the jaw.
   ang['Jaw']=ang['Jaw']@rot(1.8*(1+cos(6.3*(t-1.27)))*beat(t,.3,1,4,4.8))
  if locomotion or awake or power:
   for r,bn in enumerate(['tail','tail2','tail3','tail4']):
    a=2.4*sin((cycle*2 if awake else w)-r*.68)+4.5*strike-3*tuck
    orbit(bn,V((0,0,0)),rot(.34*a,0,a),['tail','tail2','tail3','tail4'][r:])
  if key in ('Lie','Rest','Sleep','Wake','Knockout','die'):
   for side,s in [('bl',1),('br',-1)]:
    amount=soft((3.75-body['leg_'+side].z)/1.56)
    if key in ('die','Knockout'):amount*=.9
    foot='foot_'+side;cuff='Cuff_'+side
    shiftfoot=V((-s*.23,.39,.0))*amount
    body[foot]+=shiftfoot
    body[cuff]+=shiftfoot
    ang[cuff]=ang[cuff].slerp(rot(-23,1*s,5*s),amount)
    ang[foot]=ang[foot].slerp(rot(-3,0,12*s),amount)
    body[cuff].y-=.12*amount
    body[cuff].z-=.04*amount
    shin='lower_'+side
    body[shin].z-=.315*amount
    body[shin].y+=.185*amount
    ang[shin]=ang[shin].slerp(rot(-6,0,0),amount)
    body['body'].z+=.207*amount
  # Counterweights stay attached to the same pivot throughout every variation.
  if takeName in ('Alert','Drowsy','Sniff','Yawn','Shake'):
   watch=beat(u,.055,.225,.68,.96)
   if takeName=='Alert':
    orbit('neck1',V((0,.02,.16))*watch,rot(-8*watch,0,14*watch-19*beat(u,.42,.49,.67,.88)),face)
    ang['EarL']=ang['EarL']@rot(17*watch,8*watch,0)
    ang['EarR']=ang['EarR']@rot(7*watch,-6*watch,23*watch)
   if takeName=='Drowsy':
    blink=beat(u,.16,.42,.6,.8)
    orbit('neck1',V((-.08,0,-.36))*watch,rot(13*watch+6*blink,-4*watch,-9*watch),face)
    for r,nm in enumerate(['tail','tail2','tail3','tail4']):body[nm].z-=.19*r*watch
    for nm in ['BrowL','BrowR']:body[nm].z-=.074*watch
   if takeName=='Sniff':
    scent=watch*(.5-.5*cos(u*9*pi))
    orbit('neck1',V((.05,-.17,.13))*watch,rot(-7*watch-3*scent,0,11*sin(cycle)*watch),face)
    body['Muzzle'].z+=.067*scent
    for nm in ['RibL','RibR']:body[nm].x+=.06*scent*(1 if nm=='RibL' else -1)
   if takeName=='Yawn':
    gape=beat(u,.18,.416,.58,.8)
    orbit('neck1',V((0,.09,.1))*watch,rot(-12*gape+4*beat(u,.66,.78,.81,.97),-2*gape,0),face)
    ang['Jaw']=ang['Jaw']@rot(24*gape);body['Jaw'].z-=.112*gape
    for s,q in [('L',1),('R',-1)]:ang['Ear'+s]=ang['Ear'+s]@rot(-14*gape,0,q*19*gape)
   if takeName=='Shake':
    wave=beat(u,.13,.29,.57,.88)*sin(7.8*pi*u)
    orbit('neck1',V((.089*wave,0,0)),rot(1.8*wave,8.3*wave,15*wave),face)
    for r,nm in enumerate(['Crest','RuffL','RuffR','Bib']):
     delay=watch*sin(7.8*pi*u-.57-r*.17)
     ang[nm]=rot(2*delay,2.5*delay,3.8*delay)@ang[nm]
  if takeName in ('LieCurl','SleepCurl','Rise'):
   tuck=soft((u-.23)/.36) if takeName=='LieCurl' else (1-soft((u-.045)/.355)) if takeName=='Rise' else 1.
   orbit('neck1',V((.28,.155,-.014))*tuck,rot(2*tuck,8*tuck,19*tuck),face)
   orbit('tail',V((0,0,0)),rot(0,0,15*tuck),['tail','tail2','tail3','tail4'])
   orbit('tail2',V((0,0,0)),rot(0,0,24*tuck),['tail2','tail3','tail4'])
   orbit('tail3',V((0,0,0)),rot(0,0,21*tuck),['tail3','tail4'])
   for nm in ['RibL','RibR','spine','body']:body[nm].x+=.113*tuck
   for part in ['foot_fl','Cuff_fl','lower_fl']:body[part].y+=.44*tuck;body[part].x+=.17*tuck
   if takeName=='Rise':
    arch=beat(u,.33,.5,.59,.8)
    for nm in ['spine','RibL','RibR']:body[nm].z+=.25*arch
    orbit('neck1',V((0,0,.145))*arch,rot(-8*arch),face)
  if takeName=='Scratch':
   lick=beat(u,.21,.26,.69,.79)
   taps=sin(20*pi*u)*lick
   for nm in ['foot_fr','Cuff_fr','lower_fr']:body[nm].z+=.185*taps;body[nm].x-=.094*lick
   orbit('neck1',V((0,0,.07*taps)),rot(1*taps,-6*lick,3*lick),face)
   ang['EarR']=ang['EarR']@rot(-9*lick,3*taps,10*taps)
  if takeName in ('Chew','Sip'):
   feed=beat(u,.24,.34,.7,.82)
   chew=feed*(.5+.5*cos((14 if takeName=='Chew' else 20)*pi*u))
   ang['Jaw']=ang['Jaw']@rot((6.9 if takeName=='Chew' else 3.4)*chew)
   body['Jaw'].x+=.04*chew if takeName=='Chew' else 0
   swallow=beat(u,.58,.67,.7,.81)
   body['Bib'].z+=.109*swallow
   orbit('neck1',V((0,.042,.12))*swallow,rot(-5*swallow),face)
  if takeName in attackMarkers:
   a,l,r,c,f,rec,end=attackMarkers[takeName]
   prepare=beat(t,a,l,l+(r-l)*.19,r)
   load=beat(t,l,l+.7*(r-l),r,c)
   release=beat(t,r,(r+c)*.5,c,f)
   strike=beat(t,(r+c)*.5,c,c+.68*(f-c),rec)
   follow=beat(t,c,f,f+.54*(rec-f),end)
   recover=beat(t,rec,rec+.61*(end-rec),end,length)
   pressure=.45*prepare+load-.36*recover
   depth=.1 if takeName in ('attack','Claw') else .16
   magical=takeName in ('sunfall','flare','magic')
   pitch=-8.1*release if magical else -4.8*load+5*strike+3*follow
   if takeName=='Heavy':pitch+=5.2*follow
   if takeName=='sunfall':pitch-=4.1*prepare
   twist=(6*load-5*strike-3*follow) if key=='attack' else 2*follow
   extra=V((.078*twist/6,.093*pressure-.15*strike,-depth*pressure+.057*release-.105*follow))
   orbit('neck1',extra,rot(pitch,twist*.32,twist),face)
   for nm in ['neck1','chest','BladeL','BladeR']:body[nm]+=extra
   for nm in ['spine','RibL','RibR']:body[nm]+=extra*.45
   body['body'].z-=.082*load
   ang['Jaw']=ang['Jaw']@rot((8 if magical else 4.1)*(strike+.46*release))
   for side,sgn in [('L',1),('R',-1)]:
    ang['Ear'+side]=ang['Ear'+side]@rot(-13*load,0,sgn*14*strike)
    ang['Ruff'+side]=ang['Ruff'+side]@rot(3*follow,-2*release,sgn*(4*strike-3*pressure))
    body['Brow'+side].z-=.026*prepare+.035*load
   ang['Crest']=ang['Crest']@rot(5*follow-3*load)
   for i,nm in enumerate(['tail','tail2','tail3','tail4']):
    trail=beat(t-.043*i,r,c,f,rec)
    body[nm].x+=i*.073*(load-trail)
   if key=='attack':
    for nm in ('foot_fr','Cuff_fr','lower_fr'):
     body[nm]+=V((-.15*load+.195*strike,-.22*strike,.18*load+.065*release))*(.57 if nm=='lower_fr' else 1)
  if takeName in ('Battle','Guard'):
   brace=beat(u,.045,.32,.65,.95) if takeName=='Guard' else .62+.28*sin(cycle)
   for nm in ['chest','neck1','BladeL','BladeR','leg_fr','leg_fl']+face:
    body[nm].z-=.27*brace
    body[nm].y-=.14*brace
   orbit('neck1',V((0,0,0)),rot(3.5*brace,0,6*sin(cycle)*brace),face)
   for side,s in [('l',1),('r',-1)]:
    for nn in ['foot_f','Cuff_f','lower_f']:
     body[nn+side].x+=s*.17*brace
    ang['Ear'+side.upper()]=ang['Ear'+side.upper()]@rot(-13*brace,0,18*s*brace)
   ang['Jaw']=ang['Jaw']@rot(6*brace)
  if takeName in ('Claw','RecoilR'):
   def swapped(z):
    if z.endswith(('L','R')):return z[:-1]+('L' if z[-1]=='R' else 'R')
    if z.startswith(('foot_','Cuff_','leg_','lower_')):return z[:-1]+('l' if z[-1]=='r' else 'r')
    return z
   delta={};turns={}
   for nn in list(body):
    twin=swapped(nn)
    p=body[twin]-P[twin]
    delta[nn]=P[nn]+V((-p.x,p.y,p.z))
    qq=ang[twin];turns[nn]=Q((qq.w,qq.x,-qq.y,-qq.z))
   body=delta;ang=turns
  # Align the wrist and gold band with the loaded forearm rather than pinching the carpus.
  if key in ('attack','pounce','sunfall','Heavy','Jump','Land','Groom'):
   for s in ('fl','fr'):
    fn='foot_'+s;cn='Cuff_'+s;ln='lower_'+s
    forward=soft((body[ln].y-body[fn].y-.39)/1.1)
    high=soft((body[fn].z-P[fn].z-.07)/.8)
    ratio=forward*(.22+.78*high)
    if ratio>.001:
     ang[cn]=ang[cn].slerp(ang[ln],.55*ratio)
     ang[fn]=ang[fn].slerp(ang[ln],.416*ratio)
     body[cn]=body[cn].lerp(body[fn],.6*ratio)
     body[ln].y-=.097*ratio
  def detail():
   def carry(src,x):
    return body[src]+ang[src]@(P[x]-P[src])
   def between(x,a,b,f):
    body[x]=carry(a,x).lerp(carry(b,x),f)
    ang[x]=ang[a].slerp(ang[b],f)
   between('Lumbar','body','spine',.48)
   between('Thorax','spine','chest',.52)
   between('Atlas','neck1','head',.56)
   # Compression builds before launch. The thorax follows the lumbar wave.
   recoil=beat(t,.04,.23,.28,.43) if key=='attack' else 0
   spring=1 if fast else .4 if locomotion else 0
   flex=spring*sin(w-.52)+recoil-.87*strike+.46*impact
   body['Lumbar'].z+=.135*flex+.025*breath
   body['Lumbar'].y-=.078*flex
   body['Thorax'].z-=.063*flex-.033*breath
   ang['Lumbar']=rot(5.3*flex,1.6*shift*spring,1.2*spring*sin(w))@ang['Lumbar']
   ang['Thorax']=rot(-3.8*flex,-1.6*shift*spring,0)@ang['Thorax']
   ang['Atlas']=rot(-1.5*flex,0,0)@ang['Atlas']
   for side,s in (('L',1),('R',-1)):
    blade='Scapula'+side;upper='leg_f'+side.lower()
    between(blade,'chest','Blade'+side,.63)
    excursion=body['foot_f'+side.lower()].y-P['foot_f'+side.lower()].y-(body['chest'].y-P['chest'].y)
    glide=math.tanh(excursion*.78)*(.245 if locomotion else .144)
    body[blade]+=V((.048*s*breath,glide,-.22*glide+.06*spring*cos(w)*s))
    ang[blade]=rot(-27*glide,2.3*breath*s,3.2*glide*s)@ang[blade]
    for end in 'fb':
     digit=end+side.lower();pad='foot_'+digit;low='lower_'+digit
     joint=('Wrist_' if end=='f' else 'Hock_')+digit
     toe='Toe_'+digit
     between(joint,low,pad,.45 if end=='b' else .64)
     # Hock stands behind the stifle. The flexor line stays within the cuff at full tuck.
     liftAmt=soft((body[pad].z-P[pad].z-.012)/(.42 if locomotion else .56))
     advance=math.tanh((body[pad].y-P[pad].y-(body['body'].y-P['body'].y))*.77)
     if end=='b':
      body[joint].y+=.135*liftAmt
      body[joint].z+=.104*liftAmt
      ang[joint]=rot(-7.5*liftAmt+4*advance,0,0)@ang[joint]
     else:
      body[joint].y+=.091*liftAmt
      ang[joint]=rot(11*advance*liftAmt,0,0)@ang[joint]
     body[toe]=carry(pad,toe)
     turn=liftAmt*((6.5+5.4*advance) if locomotion else 4.8 if power else 1.6)
     ang[toe]=ang[pad]@rot(turn)
  detail()
  if key in ('Lie','Rest','Sleep','Wake','die','Knockout','Drink','Eat','Stretch','attack','Heavy','Groom','pounce','sunfall','flare','win'):
   y=surface(body,ang)
   if np.min(y)<.028:
    if key in ('Lie','Rest','Sleep','Wake','die','Knockout','Drink','Eat','Stretch'):
     mask=(weights[:,idx['Bib']]>.1)
     low=max(0,float(-np.min(y[mask]))+.036)
     if low>0:
      if key in ('Drink','Eat'):
       lift(body,y,['Bib'],1.54)
       lift(body,y,['RuffL','RuffR'],.48)
      else:
       # Settle on the forelegs with the chin clear of the floor.
       rise=min(low*.63,.32)
       for a in ['neck1']+face:body[a].z+=rise
       y+=rise*np.sum(weights[:,[idx[nm] for nm in ['neck1']+face]],axis=1)
       lift(body,y,['Bib'],.68)
     if key in ('Stretch','die','Knockout'):
      frontmask=((weights[:,idx["leg_fl"]]+weights[:,idx["leg_fr"]])>.2)
      amount=soft(max(0,-np.min(y[frontmask])+.07)*3.7)*.38
      for nm in chestSupport:body[nm].z+=amount
    for side in ['br','bl']:
     lift(body,y,['foot_'+side,'Cuff_'+side],.115)
    if key in ('Lie','Wake','Rest'):
     for side in ('fr','fl'):
      dy=max(0.,-np.min(y[weights[:,idx['foot_'+side]]>.95]))
      for nm in ['foot_'+side,'Cuff_'+side]:body[nm].z+=dy
    if key=='attack':
     fmask=weights[:,idx['foot_fr']]>.5
     rise=max(0.,-np.min(y[fmask]))
     if rise>0:
      for nm in ['foot_fr','Cuff_fr']:body[nm].z+=rise
  def d(k):return body[k]-P[k]
  apply('torso',d('body')*.6+d('chest')*.4)
  apply('hips',q=ang['body'].slerp(Q(),.4))
  apply('chest',q=ang['chest'].slerp(Q(),.34))
  apply('neck',q=ang['neck1'].slerp(Q(),.46))
  apply('head',q=ang['head'].slerp(Q(),.2))
  apply('jaw_master',q=ang['head'].inverted()@ang['Jaw'])
  apply('tail_master.001',q=ang['tail'].slerp(Q(),.75))
  for side,sgn in [('L',1),('R',-1)]:
   apply('ear.'+side,q=ang['head'].inverted()@ang['Ear'+side])
   apply('shoulder.'+side,(d('Blade'+side)-d('chest'))*.45)
   for end,c in [('f','hand_ik'),('b','foot_ik')]:
    digit=end+side.lower();pad='foot_'+digit
    q=ang[pad]
    lever=pb[c+'.'+side].bone.head_local-P[pad]
    apply(c+'.'+side,d(pad)+(q@lever)-lever,q)
  b.context.view_layer.update()
  # Solve the two-segment game leg against Rigify's planted IK toe and flexing shoulder.
  for side in ('L','R'):
   for end,toe,upper in [('f','ORG-f_toe','ORG-upper_arm'),('b','ORG-r_toe','ORG-thigh')]:
    digit=end+side.lower();pad='foot_'+digit
    a1,a2='leg_'+digit,'lower_'+digit
    foot,old=body[pad],body[a1]
    base=pb[upper+'.'+side].head
    solved=pb[toe+'.'+side].head
    coeff=.34 if locomotion else .23 if awake or power else .065
    vec=base-old
    socket=old+vec*(coeff/max(1,vec.length/.59))
    if locomotion and foot.z>P[pad].z+.095:
     correction=solved-foot
     correction*=min(.31,.041/max(.0001,correction.length))*soft((foot.z-P[pad].z-.095)/.19)
     foot+=correction
     body['Cuff_'+digit]+=correction
    line=foot-socket
    axisL=line.normalized()
    l1=(P[a2]-P[a1]).length;l2=(P[pad]-P[a2]).length
    dist=min(l1+l2-.006,max(abs(l1-l2)+.1,line.length))
    socket=foot-axisL*dist
    adj=(l1*l1-l2*l2+dist*dist)/(2*dist)
    pole=body[a2]-old
    v=(pole-axisL*pole.dot(axisL)).normalized()
    joint=socket+axisL*adj+v*math.sqrt(max(0,l1*l1-adj*adj))
    gate=soft((.55-(joint-body[a2]).length)/.3)*soft((joint.z-.49)/.18)
    gate*=.22+.78*soft((l1+l2-line.length)/.14)
    joint=body[a2].lerp(joint,gate)
    socket=old.lerp(socket,gate)
    ang[a1]=(body[a2]-old).rotation_difference(joint-socket)@ang[a1]
    ang[a2]=(foot-body[a2]).rotation_difference(foot-joint)@ang[a2]
    body[a1]=socket;body[a2]=joint
  detail()
  # Last contact solve uses the deformed support points, including the new toe joints.
  height=surface(body,ang)
  if min(height)<-.0004:
   for d in ('fl','fr','bl','br'):
    pt=['foot_'+d,'Cuff_'+d,'Toe_'+d]
    msk=(weights[:,idx[pt[0]]]+weights[:,idx[pt[2]]])>.88
    dy=min(.124,max(0.,-np.min(height[msk])))
    if dy>0:
     for nm in pt:body[nm].z+=dy
  if key in ('Left','Right','Sharp'):
   spin=rot(0,0,(129 if key=='Sharp' else 75 if key=='Left' else -75)*soft((u-.085)/.815))
   center=V((0,-2.36,0))
   for k in names:
    body[k]=center+spin@(body[k]-center);ang[k]=spin@ang[k]
  # Store the residual in the local spaces of the real Rigify parents.
  for i,(o,parent) in enumerate(driven):
   nn=names[i];q=ang[nn].normalized()
   m=M.LocRotScale(body[nn],q@o.bone.matrix_local.to_quaternion(),None)
   local=o.bone.convert_local_to_pose(m,o.bone.matrix_local,parent_matrix=parent.matrix,parent_matrix_local=parent.bone.matrix_local,invert=True)
   bars[j,len(ctrl)+i,:3]=local.translation
   bars[j,len(ctrl)+i,3:]=local.to_quaternion()
   vec=body[nn]-P[nn]
   av=q.to_exponential_map()
   out[j,i]=[-vec.x,vec.z,vec.y,-av.x,av.z,av.y]
  for i,name in enumerate(ctrl):
   o=pb[name];bars[j,i,:3]=o.location;bars[j,i,3:]=o.rotation_quaternion
 return bars,out

exec(compile(open(D+'/loc.py',encoding='utf-8-sig').read(),'loc.py','exec'))
labels+=["Trot","Accelerate","Decelerate","Turn left","Turn right","Sharp turn","Jump","Landing","Backwards","Alert idle","Drowsy idle","Fold to the left","Curled sleep","Stretch and rise","Cheek scratch","Slow chew","Drink and swallow","Yawn","Mane shake","Scent the breeze","Guarded stance","Left claw","Brace","Right recoil"]
from pathlib import Path
start=time.time()
test='test' in sys.argv
bank={}
actions={}
for index,(k,n,_) in enumerate(guide['clips']):
 if test and k not in ['walk','attack','idle']:continue
 t=guide['lens'][k]
 bars,out=calculate(k,n,t)
 print('solved',k,round(time.time()-start,2),flush=True)
 times=np.linspace(1,1+t*24,n+1)
 ac=write_action('%02d • %s'%(index+1,labels[index]),times,bars)
 if k in attackMarkers:
  for label,tm in zip(['Anticipation','Load','Release','Contact','Follow through','Recover','Return'],attackMarkers[k]):
   mark=ac.pose_markers.new(label);mark.frame=1+round(tm*24)
 ac['MotionKey']=k;ac['Duration']=t
 ac.use_frame_range=True;ac.frame_start=1;ac.frame_end=1+round(t*24)
 actions[k]=ac
 np.save(D+'/pose_'+k+'.npy',out)
 bank[k]=dict(label=labels[index],length=t,samples=n)
 if not test:np.save(D+'/bars_'+k+'.npy',bars)
for o in channels:o.matrix_basis=M.Identity(4)
rig.animation_data_create()
rig.animation_data.action=actions['walk'];rig.animation_data.action_slot=actions['walk'].slots[0]
rig['Preview']='Select the Rigify armature, then choose an action in the Action Editor. SOL channels provide the skin corrections.'
rig['Mesh']='Original Sun Lion  •  14,943 triangles'
rig['Bind']='53 joints / Rigify cat controls'
sc.frame_start=1;sc.frame_end=192
sc.frame_set(1)
b.context.view_layer.objects.active=rig
rig.select_set(True)
sc.render.fps=24
for a in b.context.screen.areas:
 if a.type=='VIEW_3D':
  s=a.spaces.active
  s.overlay.show_overlays=False
  s.region_3d.view_distance=14.6
  s.region_3d.view_location=(0,-.4,4.53)
  s.region_3d.view_rotation=V((-15,9,-3.55)).to_track_quat('-Z','Y')
if not test:
 json.dump(bank,open(D+'/bank.json','w'))
file=D+'/SunLion_Motion.blend' if test else D+'/anatomy.blend'
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=file,compress=True)
print('done',time.time()-start,flush=True)
