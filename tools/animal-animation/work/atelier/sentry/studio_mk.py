"""Build the editable creature study. Use Blender 5.2 in background mode.
blender -b -t 4 --factory-startup -P work/atlas/blend.py -- rhino giraffe
There is no executable text or dependency inside the resulting .blend.
"""
import bpy as b, json, math, numpy as np, sys, time
from pathlib import Path
from mathutils import Matrix as M, Vector as V
from math import pi, radians
BASE=Path('work/atelier').resolve()
ASSETS=Path('../new-chat-4/integration/assets/stations').resolve()
DEST=Path('outputs/Atelier').resolve()
# All quaternions wxyz, all joints ordered the same as P.
def mul(q,p):
 w,x,y,z=np.moveaxis(q,-1,0)
 a,i,j,k=np.moveaxis(p,-1,0)
 return np.stack((w*a-x*i-y*j-z*k,w*i+x*a+y*k-z*j,w*j-x*k+y*a+z*i,w*k+x*j-y*i+z*a),-1)
def rotate(q,p):
 v=q[...,1:];return p+2*np.cross(v,np.cross(v,p)+q[...,0:1]*p)
def local_pose(arr,where,par,bind,ib):
 # Bake local FK under each anatomical parent. An IK goal is keyed twice,
 # once through the actual limb, once independently through the root.
 a=arr[:,where,:].astype('d')
 parent=arr[:,par,:].astype('d')
 parent[:,0,:]=[0,0,0,1,0,0,0]
 q=parent[:,:,3:]*np.array([1,-1,-1,-1])
 offset=rotate(ib,rotate(q,a[:,:,:3]-parent[:,:,:3])-bind)
 rot=mul(mul(ib,mul(q,a[:,:,3:])),ib*np.array([1,-1,-1,-1]))
 valid=np.linalg.norm(rot,axis=-1,keepdims=True)
 assert np.min(valid)>.99 and np.max(valid)<1.01
 rot/=valid
 sign=np.sum(rot[1:]*rot[:-1],axis=2)
 rot[1:]*=np.cumprod(np.where(sign<0,-1.,1.),axis=0)[...,None]
 return np.ascontiguousarray(np.concatenate((offset,rot),axis=2).transpose((1,2,0)),dtype='f')
def action(rig,tag,key,label,duration,tensor,bones,markers):
 ac=b.data.actions.new(tag+'   |   '+label)
 ac['MotionKey']=key;ac['Duration']=float(duration);ac.use_fake_user=True
 slot=ac.slots.new(id_type='OBJECT',name=rig.name)
 bag=ac.layers.new('Performance').strips.new(type='KEYFRAME').channelbag(slot,ensure=True)
 n=tensor.shape[-1]
 times=np.linspace(1,1+24*duration,n,dtype='f')
 xy=np.empty((n,2),dtype='f');xy[:,0]=times
 linear=np.ones(n,dtype='i')
 for bone,samples in zip(bones,tensor):
  paths=bone.path_from_id('location'),bone.path_from_id('rotation_quaternion')
  static=np.ptp(samples,axis=1)<1.2e-6
  for j,row in enumerate(samples):
   c=bag.fcurves.new(paths[j>=3], index=(j if j<3 else j-3),group_name=bone.name)
   k=c.keyframe_points
   if static[j]:
    k.add(2)
    k.foreach_set('co',(1,row[0],times[-1],row[-1]))
    k.foreach_set('interpolation',linear[:2])
   else:
    xy[:,1]=row
    k.add(n);k.foreach_set('co',xy.ravel());k.foreach_set('interpolation',linear)
   c.update()
 ac.use_frame_range=True;ac.frame_start=1;ac.frame_end=1+round(24*duration)
 if markers:
  if isinstance(markers,(float,int)):markers={'Contact':markers}
  if isinstance(markers,list):
   tags=['Anticipation','Load','Release','Contact','Follow through','Recover','Return'] if len(markers)==7 else ['Beat %d'%(i+1) for i in range(len(markers))]
   markers=dict(zip(tags,markers))
  for name,tm in markers.items():
   if isinstance(tm,(float,int)):
    ac.pose_markers.new(str(name)).frame=1+round(24*tm)
    if name.lower() in ('hit','contact'):ac['Contact']=float(tm)
 return ac
def shape(name,kind):
 points=[];edges=[]
 if kind=='sole':
  pts=[(-.64,-.14,0),(-.49,-.75,0),(.49,-.75,0),(.64,-.14,0),(.64,.81,0),(.32,1.22,0),(0,1.47,0),(-.32,1.22,0),(-.64,.81,0)]
  points.extend(pts);edges.extend([(i,(i+1)%len(pts)) for i in range(len(pts))])
  points.extend([(-.64,.66,0),(.64,.66,0)]);edges.append((len(pts),len(pts)+1))
 else:
  for j in range(3 if kind=='orb' else 1):
   start=len(points)
   for i in range(32):
    t=2*pi*i/32;v=[math.cos(t),math.sin(t),0.]
    points.append(v[j:]+v[:j]);edges.append((start+i,start+(i+1)%32))
 data=b.data.meshes.new(name);data.from_pydata(points,edges,[])
 o=b.data.objects.new(name,data)
 return o
def limit(o,xyz):
 c=o.constraints.new('LIMIT_ROTATION')
 c.name='Anatomical range';c.owner_space='LOCAL';c.use_transform_limit=True
 for i,l in zip('xyz',xyz):
  lo,hi=l if isinstance(l,tuple) else (-l,l)
  setattr(c,'use_limit_'+i,True)
  setattr(c,'min_'+i,radians(lo));setattr(c,'max_'+i,radians(hi))
def prop(o,n,low,high,desc,default=0.):
 o[n]=float(default)
 o.id_properties_ui(n).update(min=float(low),max=float(high),soft_min=float(low),soft_max=float(high),default=float(default),description=desc)
def driver(rig,fc,owner,propname,expr='v'):
 d=fc.driver;d.type='SCRIPTED'
 v=d.variables.new();v.name='v';v.type='SINGLE_PROP'
 t=v.targets[0];t.id=rig;t.data_path=owner.path_from_id()+'["'+propname+'"]'
 d.expression=expr
def armature(sc,title,species,P,parents,span):
 # A motion layer carries the baked channels. Beneath it are neutral,
 # reusable offset controls. FK leg chains have no coincident solver links.
 names=list(P)
 def group(n):
  if n.startswith(('Ear','ear','Jaw','Brow','Eye','Muzzle','Tusk','Horn','head','trunk','Trunk','Face')):return 'Face'
  if n.startswith(('tail','Tail','Crest','wing','Wing','Fan','Ruff','Feather','Shell')):return 'Secondary'
  if n.startswith(('leg_','KneePad_','Carpal_','lower_','Wrist_','Hock_','foot_','Toe_','Cuff_','Forearm','Wrist','Palm','Tips','Elbow','Sleeve','Carpus','Blade_','Scapula','Hip_')):return 'FK'
  return 'Core'
 chains={}
 ends={}
 for d in ('fl','fr','bl','br'):
  line=['leg_'+d,'lower_'+d,('Wrist_' if d[0]=='f' else 'Hock_')+d,'foot_'+d,'Toe_'+d]
  if d[0]=='f':
   code=d[1].upper()
   line=['leg_'+d,'Forearm'+code,'Wrist'+code,'Palm'+code,'Tips'+code]
  if not all(k in P for k in line[:4]):continue
  chains[d]=line
  for n,m in zip(line,line[1:]):
   if m in P:ends[n]=m
 for m,p in parents.items():
  if p and m.startswith(('spine','chest','neck','head','tail2','tail3','tail4','Trunk','trunk','Thorax','Lumbar','Atlas')):
   ends.setdefault(p,m)
 def end(n):
  if n in ends and (P[n]-P[ends[n]]).length>span*.0005:return P[ends[n]]
  sign=1 if n.endswith('L') or n.endswith('l') else -1
  a=V((0,-.047,0))
  if n=='root':a=V((0,.102,0))
  if n.startswith(('Ear','leg_f','Wing')):a=V((.05*sign,0,.024))
  if n=='Jaw':a=V((0,-.071,0))
  if n.startswith(('tail','Tail')):a=V((0,.037,-.018))
  return P[n]+a*span
 direct={n for line in chains.values() for n in line[:3]}
 data=b.data.armatures.new(title+' motion')
 rig=b.data.objects.new('02  |  '+title+'  |  Controls',data);sc.collection.objects.link(rig)
 rig.show_in_front=True;data.display_type='STICK';data.show_names=False
 b.ops.object.select_all(action='DESELECT')
 b.context.view_layer.objects.active=rig;rig.select_set(True)
 b.ops.object.mode_set(mode='EDIT')
 eb=data.edit_bones
 cols={n:data.collections.new(k+'  '+n) for k,n in zip('123456',('Core','IK','FK','Face','Secondary','Motion'))}
 def add(n,h,t,collection,deform=False):
  v=eb.new(n);v.head=h;v.tail=t;v.use_deform=deform;v.inherit_scale='NONE';v.use_connect=False
  for c in list(v.collections):c.unassign(v)
  cols[collection].assign(v)
  palette={'Core':'THEME09','IK':'THEME03','FK':'THEME04','Face':'THEME08','Secondary':'THEME02','Motion':'THEME13'}
  v.color.palette=palette[collection]
  return v
 def sol(n):return 'SOL-'+n
 def main(n):return sol(n) if n in direct else 'KEY-'+n
 for n in names:
  add(sol(n),P[n],end(n),group(n),True)
  if n not in direct:
   add(main(n),P[n],end(n),'Motion')
   eb[sol(n)].parent=eb[main(n)]
 for n,p in parents.items():
  if p:eb[main(n)].parent=eb[sol(p)]
 for d,line in chains.items():
  foot=line[3]
  y=add('GOAL-'+d,P[foot],end(foot),'Motion');y.parent=eb[sol('root')]
  c=add('IK-'+d,P[foot],end(foot),'IK');c.parent=y
 # Generate a native, fully editable Rigify control stack from the fitted
 # animal-specific articulation diagram. No humanoid scaling or retargeting.
 parent_map={o.name:o.parent.name if o.parent else 'root' for o in eb}
 layers={o.name:next(cn for cn,c in cols.items() if c in list(o.collections)) for o in eb}
 b.ops.object.mode_set(mode='OBJECT')
 meta=rig; meta.name='01B  |  '+title+'  |  Fitted metarig'
 meta.data.name=title+' anatomy'
 for o in meta.pose.bones:
  o.rigify_type='basic.super_copy'
  pa=o.rigify_parameters
  pa.make_control=True;pa.make_deform=False;pa.make_widget=False
 meta.data.rigify_rig_basename='Jungle '+title
 for i,c in enumerate(cols.values(),1):c.rigify_ui_row=i
 b.ops.pose.rigify_generate()
 rig=b.context.object
 assert rig!=meta and rig.type=='ARMATURE'
 rig.name='02  |  '+title+'  |  RIGIFY'
 rig.show_in_front=True
 data=rig.data
 data.display_type='STICK'
 meta.hide_render=True;meta.hide_set(True)
 b.ops.object.mode_set(mode='EDIT')
 eb=data.edit_bones
 grouping={n:data.collections[c.name] for n,c in cols.items()}
 for o in eb:o.use_deform=False
 for n,ancestor in parent_map.items():
  o=eb[n];o.use_connect=False;o.parent=eb[ancestor]
  o.use_deform=n.startswith('SOL-');o.inherit_scale='NONE'
  for c in list(o.collections):c.unassign(o)
  grouping[layers[n]].assign(o)
  o.color.palette={'Core':'THEME09','FK':'THEME03','IK':'THEME04','Face':'THEME08','Secondary':'THEME02','Motion':'THEME13'}[layers[n]]
 b.ops.object.mode_set(mode='OBJECT')
 grouping['Motion'].is_visible=False
 rig['Metarig']=meta.name
 pb=rig.pose.bones
 sole=shape('Guide | Foot','sole')
 orb=shape('Guide | Orb','orb')
 disc=shape('Guide | Control','ring')
 def widget(o,obj,radius):
  o.custom_shape=obj;o.use_custom_shape_bone_size=False;o.custom_shape_scale_xyz=(radius,)*3
 for n in names:
  o=pb[sol(n)]
  o.lock_scale=(True,True,True)
  if n in direct:continue
  if n.startswith(('KneePad','Carpal','Occiput','Withers','Lumbar','Deltoid','Flank')):widget(o,disc,span*.019)
  o.rotation_mode='XYZ'
  if n=='root':widget(o,disc,span*.28)
  elif n=='head':limit(o,(43,41,62));widget(o,orb,span*.066)
  elif n=='Jaw':limit(o,((-33,12),7,9));widget(o,orb,span*.023)
  elif n.startswith(('Ear','ear')):limit(o,(52,47,65))
  elif n.startswith(('foot_','Toe_')):limit(o,(78,31,42))
  elif n.startswith(('tail','trunk','Trunk')):limit(o,(55,35,55))
  elif n in ('chest','body','spine'):limit(o,(33,28,40));widget(o,orb,span*.062)
  elif n.startswith(('neck','Atlas')):limit(o,(55,36,52))
  elif n.startswith(('Blade','Hip')):limit(o,(45,34,56))
  else:limit(o,(70,60,80))
 for d,line in chains.items():
  goal=pb['IK-'+d]
  goal.rotation_mode='XYZ';goal.lock_scale=(True,True,True)
  widget(goal,sole,max(.027*span,min(.085*span, (end(line[3])-P[line[3]]).length*1.25)))
  limit(goal,(78,31,50))
  prop(goal,'IK',0,1,'Zero follows keyed FK. One pins this foot to its animated goal.')
  prop(goal,'Toe roll',-35,35,'Additional toe roll in degrees.')
  if line[4] in P:
   toe=pb[sol(line[4])]
   driver(rig,toe.driver_add('rotation_euler',0),goal,'Toe roll','0.01745329252*v')
  for n,bounds in zip(line,((106,72,73),(148,42,51),(104,45,58))):
   o=pb[sol(n)]
   o.ik_stretch=0
   for axis,lim in zip('xyz',bounds):
    setattr(o,'use_ik_limit_'+axis,True)
    setattr(o,'ik_min_'+axis,-radians(lim));setattr(o,'ik_max_'+axis,radians(lim))
  c=pb[sol(line[2])].constraints.new('IK')
  c.name=('Wrist pin  |  ' if d.startswith('f') else 'Foot pin  |  ')+d;c.target=rig;c.subtarget=goal.name;c.use_stretch=False;c.chain_count=3;c.use_tail=True;c.iterations=140
  c.influence=0.;driver(rig,c.driver_add('influence'),goal,'IK')
  c=pb[main(line[3])].constraints.new('COPY_ROTATION')
  c.name='Foot orientation';c.target=rig;c.subtarget=goal.name;c.owner_space='WORLD';c.target_space='WORLD'
  c.influence=0.;driver(rig,c.driver_add('influence'),goal,'IK')
 face=pb[sol('head')]
 prop(face,'Open jaw',0,1,'Lower the jaw without moving the upper muzzle.')
 if 'Jaw' in P:driver(rig,pb[sol('Jaw')].driver_add('rotation_euler',0),face,'Open jaw','-.42*v')
 for side,sign in [('L',1),('R',-1)]:
  if 'Ear'+side in P:
   prop(face,'Ear '+side,-1,1,'Additional ear sweep, independent of the keyed motion.')
   driver(rig,pb[sol('Ear'+side)].driver_add('rotation_euler',2),face,'Ear '+side,str(.5*sign)+'*v')
 torso=pb[sol('chest')]
 prop(torso,'Breath',-1,1,'Change the width of the ribcage.')
 prop(torso,'Spine reach',-1,1,'Compress or extend the chest along the spine.')
 for side,sign in [('L',1),('R',-1)]:
  if 'Rib'+side in P:
   driver(rig,pb[sol('Rib'+side)].driver_add('location',0),torso,'Breath',str(-sign*.009*span)+'*v')
 if 'spine' in P:
  driver(rig,pb[sol('spine')].driver_add('location',1),torso,'Spine reach',str(.022*span)+'*v')
 data.bones.active=data.bones[sol('root')]
 lookup={n:i for i,n in enumerate(names)}
 source=names+[line[3] for line in chains.values()]
 parent=[parents.get(n) for n in names]+['root']*len(chains)
 assert source[0]=='root' and parent[0] is None
 channels=[pb[main(n)] for n in names]+[pb['GOAL-'+d] for d in chains]
 for o in channels:o.rotation_mode='QUATERNION'
 where=[lookup[n] for n in source]
 par=[lookup[p] if p else 0 for p in parent]
 bind=np.array([P[n]-P[p] if p else P[n] for n,p in zip(source,parent)])
 ib=np.array([o.bone.matrix_local.to_quaternion().inverted()[:] for o in channels])
 return rig,channels,(where,par,bind,ib),list(chains)
def geometry(k,title,sc):
 path=ASSETS/('boss_hydra_forge.fbx' if k=='hydra' else 'creature_'+k+'_forge.fbx')
 b.ops.import_scene.fbx(filepath=str(path),use_anim=False,use_image_search=False)
 allmesh=[o for o in sc.objects if o.type=='MESH']
 assert len(allmesh)==1,(k,len(allmesh))
 mesh=allmesh[0]
 old=next(o for o in sc.objects if o.type=='ARMATURE')
 old.name='01  |  '+title+'  |  Original bind'
 mesh.parent=None;mesh.matrix_world=M.Identity(4)
 mesh.name=title+'  |  Original mesh'
 old.hide_set(True);old.hide_render=True
 albedo=b.data.images.load(str(path.with_suffix('.png')),check_existing=True)
 if not albedo.has_data:albedo.reload()
 assert albedo.has_data
 if not albedo.packed_file:albedo.pack()
 albedo.name=title+'  |  Original albedo'
 if len(mesh.data.materials)==0:
  mat=b.data.materials.new(title+'  |  Skin');mat.use_nodes=True;mesh.data.materials.append(mat)
 for mat in mesh.data.materials:
  if not mat:continue
  if mat.node_tree is None:mat.use_nodes=True
  tree=mat.node_tree;nodes=tree.nodes
  tex=next((n for n in nodes if n.type=='TEX_IMAGE'),None) or nodes.new('ShaderNodeTexImage')
  tex.image=albedo;nodes.active=tex
  pbs=next((n for n in nodes if n.type=='BSDF_PRINCIPLED'),None)
  if pbs:
   tree.links.new(tex.outputs['Color'],pbs.inputs['Base Color'])
   pbs.inputs['Roughness'].default_value=.8
 return mesh
def loops(mesh,k):
 old=mesh.data
 with np.load(BASE/k/'skin.npz') as src:
  x,a,u=src['x'],src['a'],src['uv']
 mod=b.data.meshes.new('Meerkat  |  Separate arms and chest')
 mod.from_pydata(x.tolist(),[],a.tolist())
 for mat in old.materials:mod.materials.append(mat)
 mod.update()
 dest=mod.uv_layers.new(name=old.uv_layers.active.name)
 dest.data.foreach_set('uv',np.ascontiguousarray(u,dtype='f').ravel())
 mesh.data=mod
 mesh['Original points']=7573
 mesh['Seam points']=96
 mesh['Inner wall triangles']=960
def dress(mesh,rig,names,w):
 assert w.shape==(len(mesh.data.vertices),len(names)),(w.shape,len(mesh.data.vertices),len(names))
 if np.max(w)>1.01:w=w/255.
 assert np.max(abs(w.sum(1)-1))<.0001
 mesh.vertex_groups.clear()
 for i,n in enumerate(names):
  vg=mesh.vertex_groups.new(name='SOL-'+n)
  rigid=np.where(w[:,i]>.999999)[0]
  if len(rigid):vg.add(rigid.tolist(),1.,'REPLACE')
  for v in np.where((w[:,i]>.000001)&(w[:,i]<=.999999))[0]:vg.add([int(v)],float(w[v,i]),'REPLACE')
 mod=next((m for m in mesh.modifiers if m.type=='ARMATURE'),None) or mesh.modifiers.new('Anatomy','ARMATURE')
 mod.object=rig;mod.use_deform_preserve_volume=False
def viewport(center,span):
 for area in b.context.screen.areas:
  if area.type!='VIEW_3D':continue
  s=area.spaces.active;s.overlay.show_overlays=False;s.show_region_ui=False
  ss=s.shading;ss.type='SOLID';ss.light='STUDIO';ss.color_type='TEXTURE'
  ss.studio_light='paint.sl';ss.show_cavity=False;ss.show_specular_highlight=False
  ss.background_type='VIEWPORT';ss.background_color=(.042,.065,.084)
  r=s.region_3d;r.view_perspective='ORTHO';r.view_distance=span*1.32
  r.view_location=V(center);r.view_rotation=V((14,13,-3.5)).to_track_quat('-Z','Y')
def test_input(d):
 P=json.load(open(d/'orig.json'));par=json.load(open(d/'par.json'))
 orig=np.load(d/'orig.npz')
 if 'root' not in P:
  src=d.parent/d.name.split('_')[0]
  P=json.load(open(src/'orig.json'));par=json.load(open(src/'par.json'))
  factor=np.ptp(orig['x'],axis=0).max()/np.ptp(np.load(src/'orig.npz')['x'],axis=0).max()
  P={n:list(np.array(v)*factor) for n,v in P.items()}
 for f in 'fb':
  for side in 'lr':
   code=f+side;foot='foot_'+code;lower='lower_'+code
   if foot not in P:continue
   h=('Wrist_' if f=='f' else 'Hock_')+code
   P[h]=list((np.array(P[lower])+np.array(P[foot]))/2);par[h]=lower;par[foot]=h
 names=list(P);w=np.zeros((len(orig['x']),len(P)))
 for i,n in enumerate(orig['n']):w[:,names.index(n)]=orig['w'][:,i]
 w/=w.sum(1)[:,None]
 pose=np.zeros((147,len(P),7));pose[:,:,:3]=np.array(list(P.values()));pose[:,:,3]=1
 rng=np.random.default_rng(51)
 pose[:,:,0:3]+=rng.normal(scale=.01,size=pose[:,:,0:3].shape)
 pose[:,:,4:]=rng.normal(scale=.03,size=pose[:,:,4:].shape)
 pose[:,:,3:]/=np.linalg.norm(pose[:,:,3:],axis=2,keepdims=True)
 count=50 if '--speed' in sys.argv else 2
 clips={('idle' if i==0 else str(i)):['Action '+str(i),6] for i in range(count)}
 return {'P':P,'parents':par,'clips':clips},{'weights':w,**{k:pose for k in clips}}
def attach(rig,ac):
 rig.animation_data.action=ac;rig.animation_data.action_slot=ac.slots[0]
def inspect(sc,rig,ac,a,names,n=3):
 attach(rig,ac)
 where=np.linspace(0,len(a)-1,n).round().astype(int)
 peak=0.
 for i in where:
  t=1+ac['Duration']*24*i/(len(a)-1)
  sc.frame_set(int(t),subframe=t-int(t))
  for name,p in zip(names,a[i]):
   pose=rig.pose.bones['SOL-'+name]
   x=pose.matrix.translation
   q=pose.matrix.to_quaternion() @ pose.bone.matrix_local.to_quaternion().inverted()
   e=max((x-V(p[:3])).length,1-abs(float(np.dot(q[:],p[3:]))))
   if e>peak:peak=e;which=name
 if peak>.0002:raise ValueError((ac.name,which,'pose mismatch',peak))
 return peak
def build(k,test=False):
 start=time.time()
 d=BASE/k
 title=' '.join(reversed(k.replace('blackhole','black-hole').replace('gemshell','gem-shell').title().split('_')))
 if test:g,cache=test_input(d)
 else:
  g=json.load(open(d/'rig.json',encoding='utf-8-sig'))
  cache=np.load(d/'poses.npz')
 P={n:V(tuple(p)) for n,p in g['P'].items()};names=list(P)
 orig=np.load(d/'orig.npz');v=orig['x']
 center=(v.min(axis=0)+v.max(axis=0))*.5;span=float(np.ptp(v,axis=0).max())
 b.ops.wm.read_factory_settings(use_empty=True)
 b.ops.preferences.addon_enable(module='rigify')
 sc=b.context.scene;sc.name=title+'  |  Rigify'
 sc.render.fps=24;sc.sync_mode='FRAME_DROP'
 mesh=geometry(k,title,sc)
 loops(mesh,k)
 sc.render.fps=24;sc.render.fps_base=1.
 rig,channels,args,legs=armature(sc,title,k.split('_')[0],P,g['parents'],span)
 dress(mesh,rig,names,cache['weights'])
 rig['Joints']=len(names);rig['Clips']=len(g['clips'])
 rig['Guide']='Enable overlays, enter Pose Mode, and open the Action Editor. IK and expression controls are described in START HERE.'
 rig.animation_data_create()
 actions={};peak=0;counts=0;labels=[]
 for index,(key,info) in enumerate(g['clips'].items(),1):
  label,dur=info[:2];arr=cache[key]
  assert arr.shape[1:]==(len(P),7)
  assert np.isfinite(arr).all()
  tensor=local_pose(arr,*args)
  tag='%02d'%index
  ac=action(rig,tag,key,label,dur,tensor,channels,g.get('markers',{}).get(key))
  actions[key]=ac
  labels.append('%s   %-24s  %5.2f s'%(tag,label,dur))
  peak=max(peak,inspect(sc,rig,ac,arr,names))
  counts+=len(arr)
 blink_info=''
 if not test and k!='hydra' and any(('blink_'+n) in cache for n in actions):
  sys.dont_write_bytecode=True
  if str(BASE) not in sys.path:sys.path.insert(0,str(BASE))
  import lids
  blink_info=lids.attach(k,mesh,rig,P,cache,actions)
 idle=actions.get('idle',next(iter(actions.values())))
 attach(rig,idle)
 sc.frame_start=1;sc.frame_end=round(idle.frame_end);sc.frame_set(1)
 assert all(c.driver.is_valid for c in rig.animation_data.drivers)
 # Trial each foot control at a very small displacement and neutralize again.
 for d0 in legs:
  o=rig.pose.bones['IK-'+d0]
  foot=rig.pose.bones['SOL-foot_'+d0 if d0.startswith('b') else 'SOL-Palm'+d0[1].upper()]
  before=foot.matrix.translation.copy()
  o['IK']=1.;o.location.z=.0025*span
  rig.update_tag();b.context.view_layer.update()
  sc.frame_set(1)
  after=foot.matrix.translation.copy()
  assert (before-after).length>.00001, ('IK check', d0, before, after)
  o['IK']=0.;o.location.z=0.
 rig.update_tag();b.context.view_layer.update()
 peak=max(peak,inspect(sc,rig,idle,cache[idle['MotionKey']],names,1))
 viewport(center,span)
 notes=b.data.texts.new('START HERE   |   '+title)
 notes.write(f"""{title.upper()}     /     MOVEMENT STUDY
{len(names)} deform joints     /     {len(actions)} actions     /     24 fps

The original texture is packed. Armature 01 preserves the original reference.
Choose armature 02 in the Action Editor and use the numbered take's frame range.
Enable overlays and enter Pose Mode to edit the rig.

Armature 01B is the fitted Rigify metarig, kept hidden for reference.
Rig 02 contains authored animation and additional limb solvers. Do not
regenerate over it. Regenerate into a separate object when experimenting.

The gold core controls change the torso and spine. The head and chest have
extra sliders in Bone Properties > Custom Properties. Secondary controls
adjust the tail, ears and species details. Manual offsets start at zero.

The green FK chains carry the motion of each articulating leg. Select a blue
IK hand or foot in Pose Mode and raise its IK slider from zero to one to pin the foot
to its moving target. Rotate or move that target, or use Toe roll. Key the
slider to blend between IK and FK. Targets match the authored motion at rest.
Enable the Motion bone collection to inspect the underlying KEY and GOAL tracks.
Only the SOL bones have weights.
The front chains (fl/fr) run from scapula to elbow to wrist to palm.
The dark fingertips travel with the hand. The buried sleeve, elbow and
carpal bones share joint rotation to support the skin.
The inner arm wall and chest are separate at the original armpit crease.
The hand bone controls the whole palm. The original sealed muzzle is intact. The hierarchy includes animation helpers.

"""+blink_info+'\n'.join(labels))
 rig['Validation']='Three samples per action, worst joint error %.7g'%peak
 if not test:
  DEST.mkdir(parents=True,exist_ok=True)
  b.context.preferences.filepaths.save_version=0
  b.ops.wm.save_as_mainfile(filepath=str(DEST/(k+'.blend')),compress=True)
 print('BLEND_OK',k,'actions',len(actions),'samples',counts,'joints',len(names),'limbs',len(legs),'error',round(peak,7),'seconds',round(time.time()-start,2),flush=True)
def verify(k,dense=False):
 """Reload the saved .blend in isolation. Never import a source model here."""
 start=time.time()
 d=BASE/k
 g=json.load(open(d/'rig.json',encoding='utf-8-sig'))
 cache=np.load(d/'poses.npz')
 names=list(g['P'])
 b.ops.wm.open_mainfile(filepath=str(DEST/(k+'.blend')),use_scripts=False)
 sc=b.context.scene
 rig=next(o for o in sc.objects if o.name.startswith('02 ') and o.type=='ARMATURE')
 mesh=next(o for o in sc.objects if o.name.endswith('Original mesh') and o.type=='MESH')
 assert rig['Joints']==len(names)
 assert sc.render.fps==24 and len([o for o in rig.data.bones if o.use_deform])==len(names)
 assert any(m.type=='ARMATURE' and m.object==rig for m in mesh.modifiers)
 assert mesh.matrix_world==M.Identity(4) and rig.matrix_world==M.Identity(4)
 assert any(i.packed_file and 'Original albedo' in i.name for i in b.data.images)
 assert all(c.driver.is_valid for c in rig.animation_data.drivers)
 assert all(round(o['IK'],5)==0 for o in rig.pose.bones if o.name.startswith('IK-'))
 book={a['MotionKey']:a for a in b.data.actions if a.get('MotionKey')}
 assert set(book)==set(g['clips'])
 assert all(a.use_fake_user and len(a.slots)==1 for a in book.values())
 expected=cache['weights'].astype('d')
 if expected.max()>1.01:expected/=255.
 weights=np.zeros_like(expected)
 lookup={group.index:names.index(group.name[4:]) for group in mesh.vertex_groups}
 for v in mesh.data.vertices:
  for group in v.groups:weights[v.index,lookup[group.group]]=group.weight
 we=float(abs(weights-expected).max())
 assert we<.00001 and abs(weights.sum(1)-1.).max()<.0001
 assert (weights>.000001).sum(1).max()<=4
 verts=np.empty(len(mesh.data.vertices)*3,dtype='f')
 peak=0.;floor=1.e4;worst='';frames=0;worst_joint=''
 bones=[rig.pose.bones['SOL-'+n] for n in names]
 inv=[o.bone.matrix_local.to_quaternion().inverted() for o in bones]
 for key,ac in book.items():
  dur=float(ac['Duration']);a=cache[key]
  assert abs(float(g['clips'][key][1])-dur)<.0001
  attach(rig,ac)
  sample=range(len(a)) if dense else [0,(len(a)-1)//2,len(a)-1]
  for i in sample:
   t=1+dur*24*i/(len(a)-1)
   sc.frame_set(int(t),subframe=t-int(t))
   frames+=1
   for bone,q0,ref in zip(bones,inv,a[i]):
    m=bone.matrix
    er=max((m.translation-V(ref[:3])).length, 1.-abs(float(np.dot((m.to_quaternion() @ q0)[:],ref[3:]))))
    if er>peak:peak=er;worst_joint=key+' '+bone.name+' f'+str(i)
   geo=mesh.evaluated_get(b.context.evaluated_depsgraph_get())
   geo.data.vertices.foreach_get('co',verts)
   assert np.isfinite(verts).all()
   low=float(verts[2::3].min())
   if low<floor:floor=low;worst=key+' f'+str(i)
 summary=dict(animal=k,actions=len(book),frames=frames,joints=len(names),ik=sum(o.name.startswith('IK-') for o in rig.pose.bones),vertices=len(mesh.data.vertices),max_pose_error=round(peak,7),pose=worst_joint,weight_error=round(we,8),min_z=round(floor,7),floor=worst,elapsed=round(time.time()-start,2))
 print('BLEND_QA',json.dumps(summary),flush=True)
 assert peak<.0002,(peak,worst_joint)
if __name__=='__main__':
 for k in sys.argv[sys.argv.index('--')+1:]:
  build(k)
  verify(k)
