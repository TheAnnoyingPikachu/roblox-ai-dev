import bpy as b, os,sys,math,json,numpy as np,time
from mathutils import Vector as V, Matrix as M, Quaternion as Q, Euler as E
from math import pi,sin,cos,radians as R
D=os.path.abspath('work/tempest')
b.ops.wm.open_mainfile(filepath=D+'/Tempest_Fit.blend',use_scripts=False)
sc=b.context.scene
rig=next(o for o in sc.objects if o.name.startswith("02 •"))
mesh=next(o for o in sc.objects if o.type=='MESH' and o.name.startswith('Hurricane Cheetah'))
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
 ac=b.data.actions.new('HC  |  '+key);ac.use_fake_user=True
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
 o=pb[n];c=o.constraints.new('LIMIT_ROTATION');c.name='Cheetah • Joint limits';c.owner_space='LOCAL';c.use_transform_limit=True
 for xyz,bounds in zip("xyz",limits):
  lo,hi=(-bounds,bounds) if isinstance(bounds,int) else bounds
  setattr(c,'use_limit_'+xyz,True)
  setattr(c,'min_'+xyz,rad(lo));setattr(c,'max_'+xyz,rad(hi))
for n,q in {'hips':(30,30,35),'chest':(35,28,36),'neck':(47,44,56),'head':(55,52,72),'jaw_master':((-24,38),17,18),'tail_master.001':(64,54,74)}.items():limit(n,q)
for side in 'LR':
 for n,q in {'shoulder':(38,28,51),'upper_arm_fk':(88,45,72),'thigh_fk':(94,45,58),'forearm_fk':(129,14,15),'shin_fk':(133,15,14),'ear':(48,52,62),'foot_ik':(68,48,65),'hand_ik':(79,50,73),'hand_fk':(83,21,26),'foot_fk':(90,23,28),'r_toe':(55,15,18),'f_toe':(56,16,19)}.items():limit(n+'.'+side,q)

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
for leg,(pad,band,jewel) in wt.parts.items():
 ii=wt.cl==pad
 pads[leg]=(wt.v[ii]-np.array(P['foot_'+leg]),W[ii,idx['Toe_'+leg],None])
def paws(body,ang,g):
 for leg in pads:
  front=leg[0]=='f';side=1 if leg[1]=='l' else -1
  arm,lower,hinge,paw,toe,cuff=[k+leg for k in ['leg_','lower_',('Wrist_' if front else 'Hock_'),'foot_','Toe_','Cuff_']]
  A,B,H,F=[P[k] for k in (arm,lower,hinge,paw)]
  a=A+body['chest' if front else 'body']-P['chest' if front else 'body']+V((g(leg+'L'),-g(leg+'F'),g(leg+'U')))
  f=F+V((g(leg+'l'),-g(leg+'f'),0))
  rise=g(leg+'u')
  q=rot(-g(leg+'r'),0,g(leg+'y'))
  tq=q@rot(max(-5,min(5,g(leg+'r')*.16)))
  vv,tt=pads[leg]; offset=P[toe]-F
  zz=vv@np.array(q.to_matrix()[2])+(tt[:,0]*((vv-np.array(offset))@np.array((tq.to_matrix()-q.to_matrix())[2])))
  f.z=max(0,rise)-float(zz.min())
  upper,fore,hand=(A-B).length,(B-H).length,(H-F).length
  line=f-a
  L=min(fore+hand-.009,(B-F).length+(.04 if front else .22)*soft((line.length-2.72)/.73))
  # Fold the hock as the thigh rises. Moving the shin back gives it room above the band.
  bend=soft((2.60-line.length)/1.13)
  if not front:
   L-=(.235 if side==-1 else .155)*bend
   L=max(L,1.36)
  else:
   # Allow elbow flexion without forcing a razor crease into the forearm.
   L-=.020*bend
  reserve=1.93 if front else 1.89
  if line.length<reserve:
   relax=(reserve-line.length)*soft((reserve-line.length)/.37)
   a-=line.normalized()*relax*.54
  line=f-a
  over=line.length-(upper+L-.048)
  a+=line.normalized()*.5*(over+math.sqrt(over*over+.005))
  line=f-a; axis=(F-A).normalized()
  pole0=((B-A)-axis*(B-A).dot(axis)).normalized()
  pole0=pole0.lerp(V((.14*side,1 if front else -1,0)),.46)
  pole0.x+=side*.30*soft((2.34-line.length)/1.5)
  pole=(F-A).rotation_difference(line)@pole0
  knee=triangle(a,f,upper,L,pole)
  ankle=triangle(knee,f,fore,hand,(F-B).rotation_difference(f-knee)@(H-B))
  body[arm]=a;body[lower]=knee;body[hinge]=ankle
  for node,ref,actual in ((arm,B-A,knee-a),(lower,H-B,ankle-knee),(hinge,F-H,f-ankle)):
   ang[node]=ref.rotation_difference(actual)
  body[paw]=f;body[toe]=f+q@offset;ang[paw]=q;ang[toe]=tq
  socket=V((0,.025,.175))
  turn=bounded_turn(q,q.slerp(ang[hinge],.15),6.0)
  body[cuff]=f+q@socket-turn@socket;ang[cuff]=turn

import move,fight,life
takes=move.build()|life.build()|fight.build()
attackMarkers=guide['markers']
labels=["Watchful idle","Walk","Run","Sprint","Turn","Stop","Lie down","Sleep","Wake","Rest","Drink","Eat","Groom","Stretch","Watch","Stalk and burst","Right claw","Heavy","Twister Tail","Eye of the Storm","Landfall","Storm call","Light hit","Defeat","Victory","Knockout","Trot","Speed up","Slow down","Turn left","Turn right","Sharp turn","Jump","Land","Back up","Alert","Drowsy","Fold left","Curl up","Rise","Scratch","Chew","Sip","Yawn","Shake off","Sniff","Battle ready","Left claw","Brace","Heavy recoil"]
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
  if key in ('Knockout','die'):
   c.z+=(.14 if key=='Knockout' else .31)*soft((-c.z-.85)/.76)
  hip=rot(g('hipnod'),g('hiproll'),g('hipyaw'));ch=rot(g('chestnod'),g('chestroll'),g('chestyaw'))
  for node,u in [('body',0.),('Lumbar',.24),('spine',.5),('Thorax',.74),('chest',1.)]:
   at(node,P[node]+h.lerp(c,u)+V((0,0,4*u*(1-u)*g('arch'))),hip.slerp(ch,u)@rot((u-.5)*g('arch')*24))
  paws(body,ang,g)
  breath=g('breath')
  for side,s in [('L',1),('R',-1)]:
   nn='leg_f'+side.lower()
   glide=body[nn]-P[nn]-c
   mount('Rib'+side,'Thorax',rot(0,s*breath*1.2),V((.06*s*breath,0,.025*breath)))
   at('Scapula'+side,P['Scapula'+side]+c+glide*.85,ch.slerp(ang[nn],.32))
   at('Blade'+side,P['Blade'+side]+c+glide*.59+V((0,0,.03*breath)),ch.slerp(ang[nn],.22))
  neck=g('neck');look=g('look');nod=g('nod')
  nq=rot(neck,0,look)
  base=P['neck1']+c+V((0,0,breath*.016))
  skull=base+nq@(P['head']-P['neck1'])+V((g('headL'),0,g('headU')))
  q=rot(0,0,look+g('turn'))@rot(neck+nod,g('tilt'),0)
  # Cheek, eye plates and jaw articulate in the rotated local face plane.
  face=rot(0,0,-37); jawQ=face@rot(g('jaw')*.87)@face.inverted()
  if key in ('Drink','Sip','Eat'):
   taps={'Drink':[(1.81,2.72),(3.94,4.73)],'Sip':[(1.35,2.15)],'Eat':[(1.51,1.57),(3.57,3.63)]}[key]
   level=.5 if key=='Eat' else .36
   contact=max(beat(t,x-.46,x,y,y+.42) for x,y in taps)
   lip=skull+q@(P['Jaw']-P['head']+jawQ@(V((-1.379,-6.682,5.277))-P['Jaw']))
   skull.z+=(level+.009-lip.z)*contact
   skull.x+=(-.6-lip.x)*contact*.65
  at('head',skull,q)
  at('neck1',base,ch.slerp(nq,.6))
  throat=base+nq@(P['Atlas']-P['neck1'])
  at('Atlas',throat.lerp(skull+q@(P['Atlas']-P['head']),.55)+V((0,-.075*g('swallow'),.05*g('swallow'))),nq.slerp(q,.42))
  mount('Muzzle','head',jawQ.inverted().slerp(Q(),.89))
  mount('Jaw','head',jawQ)
  blink=g('blink')
  if key=='idle':
   blink=max(beat(t,a,a+.066,a+.12,a+.212) for a in (1.92,5.6))
  if key in ('hit','RecoilR','Knockout','die'):
   blink=max(blink,beat(t,.025,.099,.177,.312),soft((t-1.1)/.6) if key in ('Knockout','die') else 0)
  for sgn,side in [(1,'L'),(-1,'R')]:
   mount('Brow'+side,'head',v=V((-.1805445,-.2395908,-.285))*blink)
   ear=g('ears',.036)+g('ear'+side)
   mount('Ear'+side,'head',face@rot(ear,sgn*ear*.33,-sgn*ear*.22)@face.inverted())
  # Flowing mantle is anchored to the skull near the cheek, with delayed tips.
  for nn,sgn in [('Crest',0),('RuffL',1),('RuffR',-1)]:
   lag=.09+abs(sgn)*.046
   dq=rot((g('neck',lag)-neck)*.2+(g('chestnod',lag)-g('chestnod'))*.46,sgn*breath*1.05,(g('turn',lag)-g('turn'))*.44)
   mq=ch.slerp(q,.43)@dq
   pivot=V((-.54,-4.77,5.97))
   root=skull+q@(pivot-P['head'])
   at(nn,root+mq@(P[nn]-pivot),mq)
  bq=ch.slerp(nq,.32)
  at('Bib',P['Bib']+c+V((0,.17*soft(neck/45),.032*breath-.04*g('swallow'))),bq)
  last='body'
  tipLift=3.75*({'LieCurl':soft((t-2.08)/1.14),'Rise':1-soft((t-.26)/1.8),'SleepCurl':1}.get(key,0))
  for i,nn in enumerate(['tail','tail2','tail3','tail4']):
   lag=.061*i
   mount(nn,last)
   ang[nn]=hip.slerp(Q(),.48)@rot(g('lift',lag)+(g('tip',lag)+tipLift)*i/3,0,-g('tail',lag)-g('curl',lag)*i/3)
   last=nn
  if g('yaw'):
   pivot=V((0,-2.36,0));qturn=rot(0,0,g('yaw'))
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
rig['Mesh']='Original Hurricane Cheetah  •  15,725 triangles'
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
  s.region_3d.view_distance=15.5
  s.region_3d.view_location=(0,-.4,4.05)
  s.region_3d.view_rotation=V((15,9,-3.55)).to_track_quat('-Z','Y')
if not test:
 json.dump(bank,open(D+'/bank.json','w'))
file=D+'/Tempest_Motion.blend' if test else D+'/anatomy.blend'
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=file,compress=True)
print('done',time.time()-start,flush=True)
