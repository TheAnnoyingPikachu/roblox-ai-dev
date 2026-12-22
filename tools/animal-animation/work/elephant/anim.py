import bpy as b, os,sys,math,json,numpy as np,time
from mathutils import Vector as V, Matrix as M, Quaternion as Q, Euler as E
from math import pi,sin,cos,radians as R
D=os.path.abspath('work/elephant')
b.ops.wm.open_mainfile(filepath=D+'/Elephant_Fit.blend',use_scripts=False)
sc=b.context.scene
rig=next(o for o in sc.objects if o.name.startswith("02 •"))
mesh=next(o for o in sc.objects if o.type=='MESH' and o.name.startswith('Elephant'))
guide=json.load(open(D+'/guide.json'))
def xyz(a):return V((-a[0],a[2],a[1]))
names=[a[0] for a in guide['bind']]
P={n:xyz(v) for n,*v in guide['bind']}
idx={n:i for i,n in enumerate(names)}
pb=rig.pose.bones
ctrl=['torso','chest','hips','neck','head','jaw_master','spine_master.003']
for n in ('foot_ik','front_foot_ik','shoulder','ear'):ctrl.extend([n+'.L',n+'.R'])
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
 ac=b.data.actions.new('EL  |  '+key);ac.use_fake_user=True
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

from math import radians as rad
def limit(n,limits):
 if n not in pb:raise ValueError(n)
 o=pb[n];c=o.constraints.new('LIMIT_ROTATION');c.name='Elephant • Joint limits';c.owner_space='LOCAL';c.use_transform_limit=True
 for xyz,bounds in zip("xyz",limits):
  lo,hi=(-bounds,bounds) if isinstance(bounds,int) else bounds
  setattr(c,'use_limit_'+xyz,True)
  setattr(c,'min_'+xyz,rad(lo));setattr(c,'max_'+xyz,rad(hi))
for n,q in {'hips':(30,30,35),'chest':(35,28,36),'neck':(47,44,56),'head':(55,52,72),'jaw_master':((-24,38),17,18),'spine_master.003':(64,54,74)}.items():limit(n,q)
for side in 'LR':
 for n,q in {'shoulder':(38,28,51),'front_thigh_fk':(88,45,72),'thigh_fk':(94,45,58),'front_shin_fk':(129,14,15),'shin_fk':(133,15,14),'ear':(48,52,62),'foot_ik':(68,48,65),'front_foot_ik':(79,50,73),'front_foot_fk':(83,21,26),'foot_fk':(90,23,28),'toe':(55,15,18),'front_toe':(56,16,19)}.items():limit(n+'.'+side,q)

for i in range(1,10):limit('Curl.%02d'%i,(44,34,43))
def paint():
 while len(mesh.vertex_groups):mesh.vertex_groups.remove(mesh.vertex_groups[0])
 w=np.load(D+'/weights.npy')
 for i,name in enumerate(names):
  vg=mesh.vertex_groups.new(name="SOL-"+name)
  for v in np.where(w[:,i]>.00001)[0]:vg.add([int(v)],float(w[v,i]),'REPLACE')
paint()

# Final three-link solve. Work in body coordinates before the turn trajectory is applied.
def triangle(a,c,upper,lower,pole):
 line=c-a;d=max(.00001,line.length);e=line/d
 x=(upper*upper-lower*lower+d*d)/(2*d)
 y=math.sqrt(max(0.,upper*upper-x*x))
 pole=pole-e*pole.dot(e)
 return a+e*x+pole.normalized()*y
def bounded_turn(base,target,degrees):
 a=base.rotation_difference(target).angle
 if a>pi:a=2*pi-a
 return base.slerp(target,min(1,R(degrees)/max(a,1.e-6)))

sys.path.insert(0,D)
import weights as wt
W=np.load(D+'/weights.npy')
pads={}
for leg,ii in wt.pads.items():
 pads[leg]=(wt.v[ii]-np.array(P['foot_'+leg]),W[ii,idx['Toe_'+leg],None])
def paws(body,ang,g,settling):
 for leg in pads:
  front=leg[0]=='f';side=1 if leg[1]=='l' else -1
  arm,lower,hinge,paw,toe,cuff=[k+leg for k in ['leg_','lower_',('Wrist_' if front else 'Hock_'),'foot_','Toe_','Cuff_']]
  A,B,H,F=[P[k] for k in (arm,lower,hinge,paw)]
  a=A+body['chest' if front else 'body']-P['chest' if front else 'body']+V((g(leg+'L'),-g(leg+'F'),g(leg+'U')))
  f=F+V((g(leg+'l'),-g(leg+'f'),0))
  f.y+=(-0.31 if front else 0.23)*settling
  rise=g(leg+'u')
  q=rot(-g(leg+'r'),0,g(leg+'y'))
  tq=q@rot(max(-4,min(4,g(leg+'r')*.16)))
  vv,tt=pads[leg]; offset=P[toe]-F
  zz=vv@np.array(q.to_matrix()[2])+(tt[:,0]*((vv-np.array(offset))@np.array((tq.to_matrix()-q.to_matrix())[2])))
  f.z=max(0,rise)-float(zz.min())
  upper,fore,hand=(A-B).length,(B-H).length,(H-F).length
  line=f-a
  L=min(fore+hand-.015,max(line.length-upper+.025,(B-F).length+(.06 if front else .25)*soft((line.length-5.45)/.42)))
  L+=((3.12 if front else 2.93)-L)*settling
  over=line.length-(upper+L-.019)
  a+=line.normalized()*.5*(over+math.sqrt(over*over+.0015))
  line=f-a; axis=(F-A).normalized()
  pole0=((B-A)-axis*(B-A).dot(axis)).normalized()
  pole0=pole0.lerp(V((.065*side,1 if front else -1,0)),.46)
  pole0.x+=side*.14*soft((5.34-line.length)/2.74)
  pole=(F-A).rotation_difference(line)@pole0
  knee=triangle(a,f,upper,L,pole)
  ankle=triangle(knee,f,fore,hand,(F-B).rotation_difference(f-knee)@(H-B))
  body[arm]=a;body[lower]=knee;body[hinge]=ankle
  for node,ref,actual in ((arm,B-A,knee-a),(lower,H-B,ankle-knee),(hinge,F-H,f-ankle)):
   ang[node]=ref.rotation_difference(actual)
  body[paw]=f;body[toe]=f+q@offset;ang[paw]=q;ang[toe]=tq
  socket=V((0,.025,.175))
  turn=q
  body[cuff]=f+q@socket-turn@socket;ang[cuff]=turn

# Continuous centreline of the prehensile trunk. Local angles are relative to down.
TR=["trunk1","TrunkA","trunk2","TrunkB","trunk3","TrunkC","trunk4","TrunkD","TrunkTip"]
rim=V((.041,-5.43,2.548))
tlinks=[P[n] for n in TR]+[rim]
DTR=[j-i for i,j in zip(tlinks,tlinks[1:])]
LEN=[d.length for d in DTR]
ANGLE=[math.atan2(d.y,-d.z) for d in DTR]
intake={'Drink':[(1.74,2.91),(5.24,6.34)],'Sip':[(1.31,2.18)],'Eat':[(1.61,3.36),(3.81,4.43)],'Habit':[(1.52,2.38),(4.39,5.21)],'Groom':[(1.47,2.57)]}
pour={'Drink':[(3.84,4.41),(7.42,8.28)],'Sip':[(3.21,4.05)],'Eat':[(5.73,6.69)]}
def targetAngles(angles,y,z):
 # Damped two-axis Jacobian updates spread the adjustment over the entire curve.
 a=angles[:]
 for it in range(12):
  dy=[l*cos(r) for l,r in zip(LEN,a)]
  dz=[l*sin(r) for l,r in zip(LEN,a)]
  yerr=y-sum(dz);zerr=z+sum(dy)
  if abs(yerr)+abs(zerr)<.0002:break
  yy=.012+sum(d*d for d in dy);zz=.012+sum(d*d for d in dz);yz=sum(q*r for q,r in zip(dy,dz));det=yy*zz-yz*yz
  u=(zz*yerr-yz*zerr)/det;v=(yy*zerr-yz*yerr)/det
  for i in range(9):a[i]+=max(-.18,min(.18,u*dy[i]+v*dz[i]))
 return a
def trunkpose(key,t,g,body,ang):
 q=ang['head'];head=body['head']
 anchor=head+q@(P[TR[0]]-P['head'])
 baseYaw=g('look')+g('turn')
 normal=g('neck')+g('nod')
 dip=max([beat(t,a-.72,a,b,b+.64) for a,b in intake.get(key,[])]+[0.])
 drink=max([beat(t,a-.70,a,b,b+.76) for a,b in pour.get(key,[])]+[0.])
 lower=soft((6.35-anchor.z)/2.45)
 a=[]
 for i,r in enumerate(ANGLE):
  u=i/8
  lag=.124*u
  lift=g('trunk',lag)
  k=normal*(1-.6*u)-lift*(.18+1.04*soft(u*1.6)) + g('curlT',lag)*soft((u-.32)/.68)
  a.append(r+R(k))
 if lower:
  grounded=[-.45,-.67,-.90,-1.10,-1.33,-1.47,-1.51,-1.29,-.61]
  a=[x+lower*(.86 if i<3 else 1)*(r-x) for i,(x,r) in enumerate(zip(a,grounded))]
 yaw=[R(baseYaw+g('sway',.11*i/8)*(.05+.95*soft((i-2)/5))) for i in range(9)]
 if dip>0:
  rel=-7.84-anchor.y
  level=.51 if key in ('Drink','Sip') else .235
  pick=targetAngles([-.36,-.63,-.86,-.84,-.53,-.12,.18,.40,.58],rel,level-anchor.z)
  for i in range(9):
   a[i]+=(pick[i]-a[i])*dip
   yaw[i]*=1.-.9*dip
 if drink>0:
  mouth=head+q@(V((.041,-5.61,5.78))-P['head'])
  c=targetAngles([-.78,-.6,-.14,.42,1.16,1.91,2.58,3.11,3.34],mouth.y-anchor.y,mouth.z-anchor.z)
  for i in range(9):
   a[i]+=(c[i]-a[i])*drink
   yaw[i]+=(R(baseYaw)-yaw[i])*drink
 # Lift the far end for the toss. Keep the base in the gap between the tusks.
 toss={'Habit':[(3.33,.92,.86),(6.39,1.12,1.15)],'Groom':[(3.68,1.1,.86),(5.05,.82,1.06)],'flare':[(34/24,.81,1.01)],'magic':[(.92,.63,.73)]}
 swing={'attack':[(.42,.412,.53)],'Claw':[(.42,.411,.56)]}
 for group,curve in [(toss,[-.56,-.92,-1.38,-1.81,-2.07,-2.31,-2.56,-2.76,-2.96]),(swing,[-.53,-.73,-.93,-1.23,-1.37,-1.47,-1.60,-1.81,-1.95])]:
  if key in group:
   for i in range(9):
    peak=max(beat(t,a-b,a-.005,a+.026,a+c) for a,b,c in group[key])
    a[i]+=peak*(curve[i]-a[i])
    if group is toss:yaw[i]+=peak*(R(baseYaw+g('sway',i*.009)*(.025+soft((i-3)/5))*.91)-yaw[i])
    else:yaw[i]+=peak*(R(baseYaw+g('sway',i*.009)*(.02+soft((i-2)/5))*.85)-yaw[i])
 # Bend the entire shaft gently away from the ground. Use the height Jacobian of each ring.
 clearance=[.99,.93,.86,.79,.74,.715,.703,.63,.34]
 if dip>.01:
  for j in range(5,9):clearance[j]-=dip*[.13,.145,.143,.135][j-5]
 for passno in range(6):
  dz=[];z=anchor.z;d2=.016;active=False
  for i in range(9):
   z-=LEN[i]*cos(a[i])
   delta=clearance[i]-z
   grad=LEN[i]*sin(a[i])
   dz.append(grad);d2+=grad*grad
   if delta<-.047:continue
   corr=.5*(delta+math.sqrt(delta*delta+.0025))
   active=True
   for j in range(i+1):a[j]+=dz[j]*corr/d2
   z+=corr
  if not active:break
 p=anchor
 for i,n in enumerate(TR):
  q0=rot(0,0,math.degrees(yaw[i]))@rot(math.degrees(a[i]-ANGLE[i]))
  body[n]=p;ang[n]=q0;p=p+q0@DTR[i]


import move,fight,life
takes=move.build()|life.build()|fight.build()
attackMarkers=guide['markers']
labels=["Quiet sway","Walk","Run","Charge","Turn","Stop","Lie down","Sleep","Wake","Rest","Drink","Eat","Mud splash","Stretch","Watch","Dust bath","Right swing","Tusk thrust","Tusk Sweep","Titan Orb","Fault Line","Trumpet","Light hit","Defeat","Victory","Knockout","Trot","Speed up","Slow down","Turn left","Turn right","Sharp turn","Step over","Step down","Back up","Alert","Drowsy","Fold left","Curl up","Rise","Trunk curl","Chew","Sip","Yawn","Ear fan","Sniff","Battle ready","Left swing","Brace","Heavy recoil"]
fast='preview' in sys.argv
loops={'idle','walk','Run','Sprint','Reverse','Trot','Sleep','SleepCurl'}
def calculate(key,n,duration):
 dur,tracks=takes[key];assert abs(dur-duration)<.0001
 bars=np.zeros((n+1,len(channels),7),dtype='f')
 out=np.zeros((n+1,len(names),6),dtype='f')
 for j in range(n+1):
  t=dur*j/n
  def g(k,lag=0):
   if k not in tracks:return 0.
   u=(t-lag)%dur if key in loops and lag else t-lag*min(1,soft(t/.28),soft((dur-t)/.32))
   value=move.at(tracks[k],u)
   if lag and key in ('Accel','Brake'):
    dest='Run' if key=='Accel' else 'Sprint'
    time,other=takes[dest]
    a=soft((t-dur+.16)/.16 if key=='Accel' else 1-t/.16)
    follow=move.at(other[k],((t-dur if key=='Accel' else t)-lag)%time) if k in other else 0
    value+=a*(follow-value)
   return value
  body=P.copy();ang={nn:Q() for nn in P}
  def at(n,p,q):body[n]=p;ang[n]=q
  def mount(n,parent,q=Q(),v=V((0,0,0))):
   at(n,body[parent]+ang[parent]@(P[n]-P[parent]+v),ang[parent]@q)
  h=V((g('hl'),-g('hf'),g('hu')))
  c=V((g('cl'),-g('cf'),g('cu')))
  settling=soft((-c.z-1.65)/1.04) if key in ('Lie','LieCurl','Wake','Rise','Sleep','SleepCurl') else 0
  c.z+=0.22*settling;h.z+=0.16*settling
  hip=rot(g('hipnod'),g('hiproll'),g('hipyaw'));ch=rot(g('chestnod'),g('chestroll'),g('chestyaw'))
  for node,u in [('body',0.),('Lumbar',.24),('spine',.5),('Thorax',.74),('chest',1.)]:
   at(node,P[node]+h.lerp(c,u)+V((0,0,4*u*(1-u)*g('arch'))),hip.slerp(ch,u)@rot((u-.5)*g('arch')*24))
  paws(body,ang,g,settling)
  breath=g('breath')
  for side,s in [('L',1),('R',-1)]:
   nn='leg_f'+side.lower()
   glide=body[nn]-P[nn]-c
   mount('Rib'+side,'Thorax',rot(0,s*breath*1.2),V((.13*s*breath,0,.07*breath)))
   at('Scapula'+side,P['Scapula'+side]+c+glide*.85,ch.slerp(ang[nn],.32))
   at('Blade'+side,P['Blade'+side]+c+glide*.59+V((0,0,.03*breath)),ch.slerp(ang[nn],.22))
  neck=g('neck');look=g('look');nod=g('nod')
  nq=rot(neck,0,look)
  base=P['neck1']+c+V((0,0,breath*.016))
  skull=base+nq@(P['head']-P['neck1'])+V((g('headL'),0,g('headU')))
  q=rot(0,0,look+g('turn'))@rot(neck+nod,g('tilt'),0)
  jawQ=rot(g('jaw')*.58)
  at('head',skull,q)
  at('neck1',base,ch.slerp(nq,.6))
  throat=base+nq@(P['Atlas']-P['neck1'])
  at('Atlas',throat.lerp(skull+q@(P['Atlas']-P['head']),.55)+V((0,-.075*g('swallow'),.05*g('swallow'))),nq.slerp(q,.42))
  mount('Muzzle','head',jawQ.inverted().slerp(Q(),.89))
  mount('Jaw','head',jawQ)
  blink=g('blink')
  if key=='idle':
   blink=max(blink,max(beat(t,a,a+.066,a+.12,a+.212) for a in (1.92,5.6)))
  if key in ('hit','RecoilR','Knockout','die'):
   blink=max(blink,beat(t,.025,.099,.177,.312),soft((t-1.1)/.6) if key in ('Knockout','die') else 0)
  for sgn,side in [(1,'L'),(-1,'R')]:
   mount('Brow'+side,'head',v=V((sgn*.3124,-.308,-.141))*max(0,min(1,blink))**.45)
   mount('Tusk'+side,'head')
   ear='ear_'+side.lower()
   fan=g('ears')+g('fan'+side)+g('ear'+side)
   delay=g('ears',.108)+g('fan'+side,.108)+g('ear'+side,.108)
   mount(ear,'head',rot(.056*fan,-sgn*.15*fan,-sgn*.71*fan))
   mount('Ear'+side,ear,rot(.12*delay,-sgn*.061*delay,-sgn*(.6*delay-.31*fan)))
   mount('Ruff'+side,'Atlas',rot(0,sgn*.41*breath))
  mount('Crest','head')
  mount('Bib','neck1',v=V((0,-.09*g('swallow'),.072*g('swallow'))))
  trunkpose(key,t,g,body,ang)
  last='body'
  tipLift=0
  tailFloor=12*soft((-h.z-1.75)/.9)
  for i,nn in enumerate(['tail','tail2','tail3','tail4']):
   lag=.061*i
   mount(nn,last)
   ang[nn]=hip.slerp(Q(),.74)@rot(g('lift',lag)+tailFloor+g('tip',lag)*i/3,g('tail',lag)*(.38+.61*i/3),-g('curl',lag)*i/3)
   last=nn
  if g('yaw'):
   pivot=V((0,2.1,0));qturn=rot(0,0,g('yaw'))
   for nn in names:at(nn,pivot+qturn@(body[nn]-pivot),qturn@ang[nn])
  if fast:
   for i,nn in enumerate(names):
    vec=body[nn]-P[nn];av=ang[nn].normalized().to_exponential_map()
    out[j,i]=[-vec.x,vec.z,vec.y,-av.x,av.z,av.y]
   continue

  def d(k):return body[k]-P[k]
  apply('torso',d('body')*.6+d('chest')*.4)
  apply('hips',q=ang['body'].slerp(Q(),.4))
  apply('chest',q=ang['chest'].slerp(Q(),.34))
  apply('neck',q=ang['neck1'].slerp(Q(),.46))
  apply('head',q=ang['head'].slerp(Q(),.2))
  apply('jaw_master',q=ang['head'].inverted()@ang['Jaw'])
  apply('spine_master.003',q=ang['tail'].slerp(Q(),.75))
  for side,sgn in [('L',1),('R',-1)]:
   apply('ear.'+side,q=ang['head'].inverted()@ang['ear_'+side.lower()])
   apply('shoulder.'+side,(d('Blade'+side)-d('chest'))*.45)
   for end,c in [('f','front_foot_ik'),('b','foot_ik')]:
    digit=end+side.lower();pad='foot_'+digit
    q=ang[pad]
    lever=pb[c+'.'+side].bone.head_local-P[pad]
    apply(c+'.'+side,d(pad)+(q@lever)-lever,q)
  b.context.view_layer.update()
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


from pathlib import Path
start=time.time()
test='test' in sys.argv
bank={}
actions={}
for index,(k,n,_) in enumerate(guide['clips']):
 if k not in takes:continue
 if test and k not in ['walk','attack','idle']:continue
 t=guide['lens'][k]
 bars,out=calculate(k,n,t)
 print('solved',k,round(time.time()-start,2),flush=True)
 if fast:
  np.save(D+'/pose_'+k+'.npy',out);continue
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
if fast:sys.exit(0)
for o in channels:o.matrix_basis=M.Identity(4)
rig.animation_data_create()
rig.animation_data.action=actions['idle'];rig.animation_data.action_slot=actions['idle'].slots[0]
rig['Preview']='Select the Rigify armature, then choose an action in the Action Editor. SOL channels provide the skin corrections.'
rig['Mesh']='Original Elephant  •  15,182 triangles'
rig['Bind']='66 joints / Rigify elephant controls'
sc.frame_start=1;sc.frame_end=round(takes['idle'][0]*24)+1
sc.frame_set(1)
b.context.view_layer.objects.active=rig
rig.select_set(True)
sc.render.fps=24
for a in b.context.screen.areas:
 if a.type=='VIEW_3D':
  s=a.spaces.active
  s.overlay.show_overlays=False
  s.region_3d.view_distance=24.8
  s.region_3d.view_location=(0,0,5.75)
  s.region_3d.view_rotation=V((14,13,-3.5)).to_track_quat('-Z','Y')
if not test:
 json.dump(bank,open(D+'/bank.json','w'))
file=D+'/Tempest_Motion.blend' if test else D+'/anatomy.blend'
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=file,compress=True)
print('done',time.time()-start,flush=True)
