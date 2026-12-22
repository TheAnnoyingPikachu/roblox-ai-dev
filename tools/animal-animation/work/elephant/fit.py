import bpy as b, os, sys, math, struct, json, numpy as np
from mathutils import Vector as V, Matrix as M, Quaternion as Q, Euler as E
from math import pi,sin,cos,radians as R
D=os.path.abspath('work/elephant')
A=os.path.abspath('../../assets/stations')
b.ops.wm.read_factory_settings(use_empty=True)
b.ops.import_scene.fbx(filepath=A+'/creature_elephant_forge.fbx',use_anim=False, use_image_search=False)
mesh=next(o for o in b.context.scene.objects if o.type=='MESH')
arm=next(o for o in b.context.scene.objects if o.type=='ARMATURE')

sc=b.context.scene
sc.name='Elephant  |  Rigify'
sc.render.fps=24
sc.sync_mode='FRAME_DROP'
guide=json.load(open(D+'/guide.json'))
def xyz(a):return V((-a[0],a[2],a[1]))
names=[a[0] for a in guide['bind']]
P={n:xyz(v) for n,*v in guide['bind']}
idx={n:i for i,n in enumerate(names)}
for i in b.data.images:
 if 'Image_0' in i.name:
  i.filepath=A+'/creature_elephant_forge.png'
  i.reload()
  if not i.packed_file:i.pack()
  i.name="Elephant • Original albedo"
for mat in mesh.data.materials:
 for nd in mat.node_tree.nodes:
  if nd.type=='TEX_IMAGE':mat.node_tree.nodes.active=nd
def paint():
 while len(mesh.vertex_groups):mesh.vertex_groups.remove(mesh.vertex_groups[0])
 if not os.path.exists(D+'/weights.npy'):return
 w=np.load(D+'/weights.npy')
 for i,name in enumerate(names):
  vg=mesh.vertex_groups.new(name="SOL-"+name)
  for v in np.where(w[:,i]>.00001)[0]:vg.add([int(v)],float(w[v,i]),'REPLACE')
paint()
bind={n: M.Translation(p) for n,p in P.items()}
b.ops.preferences.addon_enable(module="rigify")
b.ops.object.select_all(action="DESELECT")
b.ops.object.armature_wolf_metarig_add()
meta=b.context.object

meta.name='01 • Elephant fit  |  ELEPHANT'
b.ops.object.mode_set(mode='EDIT')
eb=meta.data.edit_bones
def fit(p,name):
 x,y,z=p
 if y<-.488 and z>.6:
  return P['head']+V((x*12,(y+.489)*8.1,(z-.8796)*12))
 if z<.155:
  if y<0:return V((.041+x*19.4,-1.26+(y+.2462)*13,.625+(z-.0411)*10))
  return V((.041+x*18.9,5.5+(y-.414)*13,.625+(z-.0411)*10))
 return V((.041+x*14,float(np.interp(y,[-.489,-.362,-.316,-.098,.12,.24,.4085,1.104],[-4.812,-2.39,-1.25,1.3,3.3,4.85,6.687,9.38])),z*9.2))
coords={i.name:(fit(i.head,i.name),fit(i.tail,i.name)) for i in eb}
for sign,label in ((1,'.L'),(-1,'.R')):
 d='l' if sign==1 else 'r'
 F=P['foot_f'+d];B=P['foot_b'+d]
 front=[P["leg_f"+d],P["lower_f"+d],P["Wrist_f"+d],F,F+V((0,-1.08,-.40))]
 back=[P["leg_b"+d],P["lower_b"+d],P["Hock_b"+d],B,B+V((0,-1.08,-.40))]
 for line,parts in ((front,('front_thigh','front_shin','front_foot','front_toe')),(back,('thigh','shin','foot','toe'))):
  for j,name in enumerate(parts):coords[name+label]=(line[j],line[j+1])
 coords['shoulder'+label]=(V((.041+sign*1.19,-.81,7.62)),front[0])
chain=[P['tail'],P['tail2'],P['tail3'],P['tail4'],V((.041,9.46,2.24))]
for i,k in enumerate(['spine.003','spine.002','spine.001','spine']):coords[k]=(chain[i],chain[i+1])
backbone=[P['tail'],P['Lumbar'],P['spine'],P['Thorax'],P['chest'],P['neck1'],P['Atlas'],P['head'],V((.041,-6.25,8.25))]
for i in range(8):coords['spine.%03d'%(i+4)]=(backbone[i],backbone[i+1])
for i in eb:
 h,t=coords[i.name]
 if i.use_connect:h=i.parent.tail.copy()
 i.head=h;i.tail=t
b.ops.object.mode_set(mode='OBJECT')
b.ops.pose.rigify_generate()
rig=b.context.object
rig.name="02 • Elephant  |  RIGIFY 1.2"
mesh.name='Elephant  |  Original geometry'
arm.name="Source  |  28 bone reference"
mesh.parent=None
mesh.matrix_world=M.Identity(4)
arm.hide_set(True);arm.hide_render=True
meta.hide_set(True);meta.hide_render=True
rig.show_in_front=True
for modifier in mesh.modifiers:
 if modifier.type=='ARMATURE':modifier.object=rig
for side in ('.L','.R'):
 for n in ('front_thigh_parent','thigh_parent'):
  ctrl=rig.pose.bones[n+side]
  ctrl['IK_Stretch']=0.0
  ctrl['IK_FK']=0.0
# Keep a small deformation layer independently keyed beneath the working controls.
parent={'root':'root','body':'hips','spine':'torso','chest':'chest','neck1':'neck','head':'head',
 'tail':'ORG-spine.003','tail2':'ORG-spine.002','tail3':'ORG-spine.001','tail4':'ORG-spine','Jaw':'jaw_master','Muzzle':'head','Crest':'head','Bib':'neck'}
for side in 'LR':
 for n,c in [('Brow','head'),('Ear','ear.'+side),('Ruff','head'),('Blade','shoulder.'+side),('Rib','chest')]:
  parent[n+side]=c
 for k in "fb":
  d=k+side.lower()
  for n,c in zip(('leg_','lower_','foot_','Cuff_'),('ORG-front_thigh','ORG-front_shin','front_foot_ik','front_foot_ik') if k=='f' else ('ORG-thigh','ORG-shin','foot_ik','foot_ik')):
   parent[n+d]=c+'.'+side
parent.update(Lumbar='hips',Thorax='chest',Atlas='neck')
for side in 'LR':
 parent['Scapula'+side]='shoulder.'+side
 parent['Wrist_f'+side.lower()]='ORG-front_foot.'+side
 parent['Hock_b'+side.lower()]='ORG-foot.'+side
 parent['Toe_f'+side.lower()]='ORG-front_toe.'+side
 parent['Toe_b'+side.lower()]='ORG-toe.'+side
chain=["trunk1","TrunkA","trunk2","TrunkB","trunk3","TrunkC","trunk4","TrunkD","TrunkTip"]
for side in 'LR':
 parent['ear_'+side.lower()]='ear.'+side
 parent['Tusk'+side]='head'
for i,n in enumerate(chain):parent[n]='Curl.'+str(i+1).zfill(2)
assert len(parent)==66
endpoints={'body':'Lumbar','Lumbar':'spine','spine':'Thorax','Thorax':'chest','chest':'neck1','neck1':'Atlas','Atlas':'head','head':'Muzzle','tail':'tail2','tail2':'tail3','tail3':'tail4'}
for side in 'LR':
 endpoints['Scapula'+side]='leg_f'+side.lower()
 for end,hinge in [('f','Wrist_'),('b','Hock_')]:
  k=end+side.lower()
  endpoints['leg_'+k]='lower_'+k
  endpoints['lower_'+k]=hinge+k
  endpoints[hinge+k]='foot_'+k
  endpoints['foot_'+k]='Toe_'+k
for n,q in zip(chain,chain[1:]):endpoints[n]=q
for s in 'LR':endpoints['ear_'+s.lower()]='Ear'+s
def bone_end(n):
 if n=='TrunkTip':return V((.041,-5.47,2.54))
 if n.startswith("Tusk"):return P[n]+V((.64 if n.endswith('L') else -.64,-3.44,-1.67))

 if n in endpoints:return P[endpoints[n]]
 if n=='tail4':return V((.041,9.46,2.24))
 if n=='root':return P[n]+V((0,0,1.4))
 if n=='Jaw':return P[n]+V((0,-.93,-.27))
 if n.startswith('Toe'):return P[n]+V((0,-.37,-.21))
 if n.startswith('Cuff'):return P[n]+V((0,.14,.65))
 if n.startswith('Ear'):return P[n]+V((2.64 if n.endswith('L') else -2.64,.12,-1.27))
 return P[n]+V((0,-.32,0))
b.ops.object.mode_set(mode="EDIT")
tcol=rig.data.collections.new("Elephant • Trunk FK")
for i,n in enumerate(chain):
 o=rig.data.edit_bones.new(parent[n])
 o.head=P[n];o.tail=bone_end(n)
 o.use_deform=False;o.parent=rig.data.edit_bones['head' if i==0 else parent[chain[i-1]]]
 o.inherit_scale='NONE';o.color.palette='THEME09'
 for c in list(o.collections):c.unassign(o)
 tcol.assign(o)
col=rig.data.collections.new("SOL • Game deformation")
for n,t in parent.items():
 o=rig.data.edit_bones.new('SOL-'+n)
 o.head=P[n];o.tail=bone_end(n);o.parent=rig.data.edit_bones[t]
 o.inherit_scale='NONE'
 o.use_deform=True
 for c in list(o.collections):c.unassign(o)
 col.assign(o)
b.ops.object.mode_set(mode='OBJECT')
col.is_visible=False
rig.data.display_type='STICK'
# A clean, anatomical skeleton with a single root. The full Rigify armature stays editable.
b.ops.object.select_all(action='DESELECT')
skeleton=b.data.objects.new("03 • Elephant anatomy  |  66 joints",b.data.armatures.new("Elephant • Deformation"))
sc.collection.objects.link(skeleton)
skeleton.show_in_front=True;skeleton.data.display_type='OCTAHEDRAL'
skeleton.select_set(True);b.context.view_layer.objects.active=skeleton
b.ops.object.mode_set(mode='EDIT')
bones=skeleton.data.edit_bones
for n in names:
 o=bones.new('SOL-'+n)
 o.head=P[n];o.tail=bone_end(n)
 o.use_deform=True
for n,p in guide['parents'].items():
 bones['SOL-'+n].parent=bones['SOL-'+p]
b.ops.object.mode_set(mode='OBJECT')
for n in names:
 o=skeleton.pose.bones['SOL-'+n]
 c=o.constraints.new('COPY_TRANSFORMS');c.name='Rigify • '+n
 c.target=rig;c.subtarget=o.name;c.owner_space='WORLD';c.target_space='WORLD'
for mod in mesh.modifiers:
 if mod.type=='ARMATURE':mod.object=skeleton
skeleton['How to inspect']='Unhide this armature and enable overlays to inspect the 66-joint elephant. Pose the Rigify controls on 02.'
skeleton.select_set(False);skeleton.hide_set(True);rig.select_set(True);b.context.view_layer.objects.active=rig
b.context.view_layer.update()
for n in ['hips','torso','chest','neck','head','foot_ik.L','front_foot_ik.L','ORG-front_toe.L','ORG-toe.L','ORG-front_thigh.L','ORG-thigh.L']:
 o=rig.pose.bones[n]
 print(n,list(round(x,3) for x in o.head),[round(x,3) for x in o.bone.matrix_local.to_quaternion()])
print("rig built",len(rig.pose.bones))
def viewport():
 for a in b.context.screen.areas:
  if a.type=='VIEW_3D':
   s=a.spaces.active
   s.overlay.show_overlays=False
   s.show_region_ui=False
   s.shading.type='SOLID'
   s.shading.light='STUDIO'
   s.shading.color_type='TEXTURE'
   s.shading.studio_light='paint.sl' if 'paint.sl' in b.context.preferences.studio_lights else s.shading.studio_light
   s.shading.show_cavity=False
   s.shading.cavity_type='SCREEN'
   s.shading.curvature_ridge_factor=1.15
   s.shading.curvature_valley_factor=1.25
   s.shading.show_specular_highlight=False
   s.shading.background_type='VIEWPORT'
   s.shading.background_color=(.042,.057,.08)
   r=s.region_3d
   r.view_perspective='ORTHO'
   r.view_distance=22.9
   r.view_location=(0,0,5.81)
   r.view_rotation=V((14,13,-3.5)).to_track_quat('-Z','Y')
b.ops.object.select_all(action='DESELECT')
b.context.view_layer.objects.active=mesh
for m in mesh.data.materials:
 if m and m.node_tree:
  for nd in m.node_tree.nodes:
   if nd.type=='TEX_IMAGE':
    if not nd.image or not nd.image.has_data: nd.image=b.data.images.load(A+'/creature_elephant_forge.png',check_existing=True)
    m.node_tree.nodes.active=nd
viewport()
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=D+'/Elephant_Fit.blend',compress=True)
