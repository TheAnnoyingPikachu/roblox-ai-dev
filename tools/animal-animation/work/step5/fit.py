import bpy as b, os, sys, math, struct, json, numpy as np
from mathutils import Vector as V, Matrix as M, Quaternion as Q, Euler as E
from math import pi,sin,cos,radians as R
D=os.path.abspath('work/sol')
A=os.path.abspath('../../assets/stations')
b.ops.wm.read_factory_settings(use_empty=True)
b.ops.import_scene.fbx(filepath=A+'/creature_lion_sun_forge.fbx',use_anim=False, use_image_search=False)
mesh=next(o for o in b.context.scene.objects if o.type=='MESH')
arm=next(o for o in b.context.scene.objects if o.type=='ARMATURE')

sc=b.context.scene
sc.name='Sun Lion  |  Rigify'
sc.render.fps=24
sc.sync_mode='FRAME_DROP'
guide=json.load(open(D+'/guide.json'))
def xyz(a):return V((-a[0],a[2],a[1]))
names=[a[0] for a in guide['bind']]
P={n:xyz(v) for n,*v in guide['bind']}
idx={n:i for i,n in enumerate(names)}
for i in b.data.images:
 if 'Image_0' in i.name:
  i.filepath=A+'/creature_lion_sun_forge.png'
  i.reload()
  if not i.packed_file:i.pack()
  i.name="Sun Lion • Original albedo"
for mat in mesh.data.materials:
 for nd in mat.node_tree.nodes:
  if nd.type=='TEX_IMAGE':mat.node_tree.nodes.active=nd
# Match the studio skinned corners back onto the welded FBX through bind space.
raw=np.fromfile(D+'/skin53.raw',dtype=[('pos','<f4',(3,)),('w','u1',(4,2))])
xyzs=raw['pos'].copy()
xyzs=xyzs[:,[0,2,1]]*[-.01,.01,.01]+np.array([0,0,4.830428])
from mathutils.kdtree import KDTree
kd=KDTree(len(raw))
for i,pt in enumerate(xyzs):kd.insert(pt,i)
kd.balance()
while mesh.vertex_groups:mesh.vertex_groups.remove(mesh.vertex_groups[0])
vg={n:mesh.vertex_groups.new(name="SOL-"+n) for n in names}
maxdist=0
for v in mesh.data.vertices:
 co,i,d=kd.find(v.co)
 maxdist=max(maxdist,d)
 weights=raw['w'][i];tot=weights[:,1].sum()
 data={names[n-1]:float(w/tot) for n,w in weights if w}
 for n,w in data.items():
  if w>1.e-7:vg[n].add([v.index],float(w/sum(data.values())),'REPLACE')
assert maxdist<.008,maxdist
print("matched",len(mesh.data.vertices),"vertices with max error",maxdist)
bind={n: M.Translation(p) for n,p in P.items()}
b.ops.preferences.addon_enable(module="rigify")
b.ops.object.select_all(action="DESELECT")
b.ops.object.armature_cat_metarig_add()
meta=b.context.object

meta.name='01 • Lion fit  |  CAT'
b.ops.object.mode_set(mode='EDIT')
eb=meta.data.edit_bones
def fit(p,name):
 x,y,z=p
 # The feline template runs nose-first down -Y. Fit the skull separately.
 if name.startswith("tail"):
  key=[.1499,.246,.3513,.4543,.5531]
  tail=[P["tail"],P["tail2"],P["tail3"],P["tail4"],V((0,7.61,5.86))]
  return min(zip(key,tail),key=lambda k:abs(k[0]-y))[1].copy()
 if y < -.185 and z>.16:
  return V((x*22.6,-6.5991+(y+.186)*15.1,5.6994+(z-.2445)*22.1))
 if z<.1 and y<0:
  return V((x*39.3,-5.635+(y+.1261)*33,.512+(z-.0108)*22.8))
 if z<.12 and y>0:
  return V((x*55.7,.567+(y-.153)*29,.512+(z-.0167)*21.3))
 return V((x*(35 if y<0 else 48),float(np.interp(y,[-.186,-.1571,-.0513,.018,.0769,.1499],[-6.599,-5.917,-3.7,-1.74,-.35,1.747])),z*19.6))
coords={i.name:(fit(i.head,i.name),fit(i.tail,i.name)) for i in eb}
for sign,label in ((1,'.L'),(-1,'.R')):
 d='l' if sign==1 else 'r'
 F=P['foot_f'+d];B=P['foot_b'+d]
 front=[P["leg_f"+d],V((sign*1.21,-5.04,2.37)),V((sign*1.23,-5.46,1.03)),F,F+V((0,-.64,-.488))]
 back=[P["leg_b"+d],V((sign*1.49,.105,2.72)),V((sign*1.59,1.17,1.56)),B,B+V((0,-.64,-.488))]
 for line,parts in ((front,('upper_arm','forearm','hand','f_toe')),(back,('thigh','shin','foot','r_toe'))):
  for j,name in enumerate(parts):coords[name+label]=(line[j],line[j+1])
 coords['shoulder'+label]=(V((sign*.39,-4.22,5.28)),front[0])
coords['spine']=(P['tail'],coords['spine'][1])
coords['spine.003']=(coords['spine.002'][1],P['neck1'])
coords['spine.004']=(P['neck1'],P['neck1'].lerp(P['head'],.54))
coords['spine.005']=(coords['spine.004'][1],P['head'])
coords['spine.006']=(P['head'],V((0,-7.63,6.79)))
for i in eb:
 h,t=coords[i.name]
 if i.use_connect:h=i.parent.tail.copy()
 i.head=h;i.tail=t
b.ops.object.mode_set(mode='OBJECT')
b.ops.pose.rigify_generate()
rig=b.context.object
rig.name="02 • Sun Lion  |  RIGIFY 1.2"
mesh.name='Sun Lion  |  Original geometry'
arm.name="Source  |  22 bone reference"
mesh.parent=None
mesh.matrix_world=M.Identity(4)
arm.hide_set(True);arm.hide_render=True
meta.hide_set(True);meta.hide_render=True
rig.show_in_front=True
for modifier in mesh.modifiers:
 if modifier.type=='ARMATURE':modifier.object=rig
for side in ('.L','.R'):
 for n in ('upper_arm_parent','thigh_parent'):
  ctrl=rig.pose.bones[n+side]
  ctrl['IK_Stretch']=0.0
  ctrl['IK_FK']=0.0
# Keep a small deformation layer independently keyed beneath the working controls.
parent={'root':'root','body':'hips','spine':'torso','chest':'chest','neck1':'neck','head':'head',
 'tail':'ORG-tail.001','tail2':'ORG-tail.002','tail3':'ORG-tail.003','tail4':'ORG-tail.004','Jaw':'jaw_master','Muzzle':'head','Crest':'head','Bib':'neck'}
for side in 'LR':
 for n,c in [('Brow','head'),('Ear','ear.'+side),('Ruff','head'),('Blade','shoulder.'+side),('Rib','chest')]:
  parent[n+side]=c
 for k in "fb":
  d=k+side.lower()
  for n,c in zip(('leg_','lower_','foot_','Cuff_'),('ORG-upper_arm','ORG-forearm','hand_ik','hand_ik') if k=='f' else ('ORG-thigh','ORG-shin','foot_ik','foot_ik')):
   parent[n+d]=c+'.'+side
parent.update(Lumbar='hips',Thorax='chest',Atlas='neck')
for side in 'LR':
 parent['Scapula'+side]='shoulder.'+side
 parent['Wrist_f'+side.lower()]='ORG-hand.'+side
 parent['Hock_b'+side.lower()]='ORG-foot.'+side
 parent['Toe_f'+side.lower()]='ORG-f_toe.'+side
 parent['Toe_b'+side.lower()]='ORG-r_toe.'+side
assert len(parent)==53
endpoints={'body':'Lumbar','Lumbar':'spine','spine':'Thorax','Thorax':'chest','chest':'neck1','neck1':'Atlas','Atlas':'head','head':'Muzzle','tail':'tail2','tail2':'tail3','tail3':'tail4'}
for side in 'LR':
 endpoints['Scapula'+side]='leg_f'+side.lower()
 for end,hinge in [('f','Wrist_'),('b','Hock_')]:
  k=end+side.lower()
  endpoints['leg_'+k]='lower_'+k
  endpoints['lower_'+k]=hinge+k
  endpoints[hinge+k]='foot_'+k
  endpoints['foot_'+k]='Toe_'+k
def bone_end(n):
 if n in endpoints:return P[endpoints[n]]
 if n=='tail4':return V((0,7.59,5.21))
 if n=='root':return P[n]+V((0,0,1.4))
 if n=='Jaw':return P[n]+V((0,-.93,-.27))
 if n.startswith('Toe'):return P[n]+V((0,-.37,-.21))
 if n.startswith('Cuff'):return P[n]+V((0,.14,.65))
 if n.startswith('Ear'):return P[n]+V((.32 if n.endswith('L') else -.32,0,.42))
 return P[n]+V((0,-.32,0))
b.ops.object.mode_set(mode="EDIT")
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
skeleton=b.data.objects.new("03 • Lion anatomy  |  53 joints",b.data.armatures.new("Sun Lion • Deformation"))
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
skeleton['How to inspect']='Unhide this armature and enable overlays to inspect the 53-joint lion. Pose the Rigify controls on 02.'
skeleton.select_set(False);skeleton.hide_set(True);rig.select_set(True);b.context.view_layer.objects.active=rig
b.context.view_layer.update()
for n in ['hips','torso','chest','neck','head','foot_ik.L','hand_ik.L','ORG-f_toe.L','ORG-r_toe.L','ORG-upper_arm.L','ORG-thigh.L']:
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
   s.shading.show_cavity=True
   s.shading.cavity_type='SCREEN'
   s.shading.curvature_ridge_factor=1.15
   s.shading.curvature_valley_factor=1.25
   s.shading.show_specular_highlight=False
   s.shading.background_type='VIEWPORT'
   s.shading.background_color=(.042,.057,.08)
   r=s.region_3d
   r.view_perspective='ORTHO'
   r.view_distance=16
   r.view_location=(0,-.55,4.68)
   r.view_rotation=V((-14,12,-4)).to_track_quat('-Z','Y')
b.ops.object.select_all(action='DESELECT')
b.context.view_layer.objects.active=mesh
for m in mesh.data.materials:
 if m and m.node_tree:
  for nd in m.node_tree.nodes:
   if nd.type=='TEX_IMAGE':
    if not nd.image or not nd.image.has_data: nd.image=b.data.images.load(A+'/creature_lion_sun_forge.png',check_existing=True)
    m.node_tree.nodes.active=nd
viewport()
b.ops.wm.save_as_mainfile(filepath=D+'/SunLion_Fit.blend',compress=True)
