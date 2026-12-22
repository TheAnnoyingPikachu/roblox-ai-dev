import bpy as b,os,sys,math,json,numpy as np
from mathutils import Matrix as M,Vector as V,Quaternion as Q
from math import radians as rad,cos,sin,pi
D=os.path.abspath("work/elephant")
b.ops.wm.open_mainfile(filepath=D+'/anatomy.blend',use_scripts=False)
sc=b.context.scene
rig=next(o for o in sc.objects if o.name.startswith('02 '))
sk=next(o for o in sc.objects if o.name.startswith('03 '))
mesh=next(o for o in sc.objects if o.name.startswith("Elephant") and o.type=="MESH")
guide=json.load(open(D+'/guide.json'))
P={n:V((-x,z,y)) for n,x,y,z in guide['bind']}
names=list(P)
def paint():
 while len(mesh.vertex_groups):mesh.vertex_groups.remove(mesh.vertex_groups[0])
 w=np.load(D+'/weights.npy')
 for i,name in enumerate(names):
  vg=mesh.vertex_groups.new(name="SOL-"+name)
  for v in np.where(w[:,i]>.00001)[0]:vg.add([int(v)],float(w[v,i]),'REPLACE')
paint()


for side,(pts,faces) in json.load(open(D+'/lids.json')).items():
 me=b.data.meshes.new('Eyelid '+side)
 me.from_pydata(pts,[],[r[:3] for r in faces]);me.update()
 me.materials.append(mesh.data.materials[0])
 uv=me.uv_layers.new(name='UVMap')
 for poly,row in zip(me.polygons,faces):
  col=(.95849609375,.40380859375) if row[3] else (.34716796875,.98974609375)
  for ii in poly.loop_indices:uv.data[ii].uv=col
 obj=b.data.objects.new('Blink • '+side,me);sc.collection.objects.link(obj)
 obj.vertex_groups.new(name='SOL-Brow'+side).add(list(range(len(pts))),1.0,'REPLACE')
 mod=obj.modifiers.new('Lid hinge','ARMATURE');mod.object=sk

rig.name="02 • Elephant  |  Rigify controls"
b.context.view_layer.objects.active=rig
b.ops.object.mode_set(mode='EDIT')
eb=rig.data.edit_bones
control=rig.data.collections.new("Elephant • Performance")
helpers=rig.data.collections.new("Elephant • Adjustments")
def add(n,p,par,col):
 o=eb.new(n);o.head=p;o.tail=p+V((0,.43,0));o.parent=eb[par];o.use_deform=False
 for c in list(o.collections):c.unassign(o)
 col.assign(o)
 return o
master='Elephant.Controls'
add(master,V((0,-4.4,13.2)),'root',control)
settings={}
def option(label,note,lo=-1,hi=1,default=0.):
 settings[label]=(note,lo,hi,default)
option("Spine reach","Shorten or lengthen the rib-to-pelvis span.")
option("Back arch","Flex the lumbar curve and lift the ribs.")
option("Chest swell","Independent rib expansion for a held breath.")
option("Snarl","Lift the muzzle, tension the cheeks and draw the ears back.",0)
option("Open jaw","Rotate only the lower jaw, preserving the muzzle.",0)
option("Blink","Close fitted lids over the eyes.",0)
option("Temple flex","Flex the temples and brow.")
option("Ear sweep","Fan the ears and roll their tips.")
option("Tail sway","Arc the tail from its root with increasing travel.")
for side in 'LR':
 option("Scapula "+side,"Slide the blade independently over the ribcage.")
 option("Hip "+side,"Shift the rear hip to carry weight.")
 for kind in ('Front','Rear'): option(kind+" roll "+side,"Adjust foot pitch, wrist follow and toe roll.")
driven={}
def drive(n,field,axis,expr,props):
 if n not in driven:
  old=eb['SOL-'+n];h=add('ADJ-'+n,P[n],old.parent.name,helpers)
  old.parent=h;driven[n]=[]
 driven[n].append((field,axis,expr,props))
def mv(n,idx,expr,*keys):drive(n,'location',idx,expr,keys)
def rot(n,idx,expr,*keys):drive(n,'rotation_euler',idx,expr,keys)
mv('Lumbar',1,'0.13*a','Spine reach')
mv('Lumbar',2,'0.16*a','Back arch')
rot('Lumbar',0,'0.14*a','Back arch')
for k in ['Thorax','chest','BladeL','BladeR','RibL','RibR','spine']:
 mv(k,1,'-0.14*a','Spine reach')
 mv(k,2,'0.12*a+0.055*b','Back arch','Chest swell')
for k in ['neck1','Atlas','head','Muzzle','Jaw','EarL','EarR','BrowL','BrowR','Crest','Bib','RuffL','RuffR','ear_l','ear_r','TuskL','TuskR','trunk1','TrunkA','trunk2','TrunkB','trunk3','TrunkC','trunk4','TrunkD','TrunkTip']:
 mv(k,1,'-0.16*a','Spine reach')
rot('Jaw',0,'0.24*a+0.055*b','Open jaw','Snarl')
mv('Muzzle',2,'0.048*a','Snarl')
rot('Crest',0,'-0.14*a','Temple flex')
mv('Crest',2,'0.11*a','Temple flex')
for i,n in enumerate(['tail','tail2','tail3','tail4']):
 mv(n,0,str(.047*i*i)+'*a','Tail sway')
 rot(n,2,str(-.05*i)+'*a','Tail sway')
for side,x in [('L',1),('R',-1)]:
 mv('Rib'+side,0,str(x*.115)+'*a','Chest swell')
 rot('ear_'+side.lower(),2,str(x*.29)+'*a','Ear sweep')
 rot('Ear'+side,2,str(x*.44)+'*a+'+str(x*.19)+'*b','Ear sweep','Snarl')
 rot('Ear'+side,0,'0.23*a','Ear sweep')
 for axis,amount in enumerate((x*.3124,-.308,-.141)):mv('Brow'+side,axis,str(amount)+'*(a**0.45)','Blink')
 mv('Ruff'+side,0,str(x*.13)+'*a','Temple flex')
 rot('Ruff'+side,2,str(x*.093)+'*a','Temple flex')
 mv('Scapula'+side,1,'0.15*a','Scapula '+side)
 rot('Scapula'+side,0,'-0.17*a','Scapula '+side)
 mv('leg_f'+side.lower(),1,'0.16*a','Scapula '+side)
 mv('leg_b'+side.lower(),2,'0.134*a','Hip '+side)
 rot('leg_b'+side.lower(),1,str(x*.093)+'*a','Hip '+side)
 for e,name in [('f','Front'),('b','Rear')]:
  k=e+side.lower();mode=name+' roll '+side
  for prefix,factor in [('foot_',.26),('Toe_',.36),('Cuff_',.22)]:
   rot(prefix+k,0,str(factor)+'*a',mode)
  mv('Toe_'+k,2,'-0.092*a',mode)
b.ops.object.mode_set(mode="OBJECT")
helpers.is_visible=False
pb=rig.pose.bones
masterBone=pb[master]
masterBone.lock_location=(True,True,True);masterBone.lock_rotation=(True,True,True);masterBone.lock_scale=(True,True,True)
masterBone.custom_shape=pb['torso'].custom_shape
masterBone.custom_shape_scale_xyz=(1.6,1.6,1.6)
masterBone.bone.color.palette='THEME09'
for name,(note,lo,hi,val) in settings.items():
 masterBone[name]=val
 masterBone.id_properties_ui(name).update(min=float(lo),max=float(hi),soft_min=float(lo),soft_max=float(hi),description=note,default=val)
def prop_driver(fc,expr,keys):
 d=fc.driver;d.type='SCRIPTED'
 for key,var in zip(keys,"abcdef"):
  v=d.variables.new();v.name=var;v.type='SINGLE_PROP'
  t=v.targets[0];t.id=rig;t.data_path=masterBone.path_from_id()+'["'+key+'"]'
 d.expression=expr
for n,fields in driven.items():
 p=pb['ADJ-'+n];p.rotation_mode='XYZ'
 for field,i,expr,keys in fields:prop_driver(p.driver_add(field,i),expr,keys)
# Volume correctives driven by measured local joint separation, also valid when posing by hand.
basis=mesh.shape_key_add(name="Basis • Original mesh")
def correction(title,boneA,boneB,expr,delta):
 k=mesh.shape_key_add(name=title,from_mix=False)
 for i,v in enumerate(mesh.data.vertices):
  k.data[i].co=v.co+delta(v.co)
 d=k.driver_add("value").driver;d.type="SCRIPTED";v=d.variables.new();v.type='LOC_DIFF';v.name='dist'
 for t,n in zip(v.targets,[boneA,boneB]):
  t.id=rig;t.bone_target='SOL-'+n;t.transform_space='WORLD_SPACE'
 d.expression=expr
def bell(x,c,w):return max(0.,1.-abs(x-c)/w)**2
for side,s in [('l',1),('r',-1)]:
 correction('Hind fold • '+side.upper(),'leg_b'+side,'foot_b'+side,'min(1,max(0,(5.4-dist)/2.75))',lambda p:V((s*.114,0,.04))*bell(p.x,.041+s*2,1.45)*bell(p.y,5.24,1.5)*bell(p.z,5.2,1.57))
 correction('Shoulder volume • '+side.upper(),'leg_f'+side,'foot_f'+side,'min(1,max(0,(5.4-dist)/2.75))',lambda p:V((s*.105,.03,.023))*bell(p.x,.041+s*2.05,1.45)*bell(p.y,-1.06,1.5)*bell(p.z,5.52,1.57))
for o in rig.data.collections_all:
 if o.name in ('Face (Secondary)','Spine (Tweak)','Tail (Tweaks)','Paws (Tweak)') or '(Tweak)' in o.name:o.is_visible=False
sc.frame_set(1)
b.context.view_layer.update()
print('ADJUSTMENTS',len(driven),len(settings),'shape keys',len(mesh.data.shape_keys.key_blocks))
print('DRIVERS_OK',all(d.driver.is_valid for d in rig.animation_data.drivers if 'ADJ-' in d.data_path))

notes=b.data.texts.new('START HERE • Elephant')
notes.write("""ELEPHANT     /     ANIMATION STUDY
The original mesh and original colour map are packed in this file.
01   Fitted elephant metarig
02   Rigify control armature. Select the rig for animation.
03   66-joint skeleton, driven by the Rigify rig. Unhide to inspect the hierarchy.

Open the Action Editor on armature 02 and choose a numbered EL action.
Use the action range. Walk repeats on frames 1 to 96. Playback is 24 fps.
Power action markers are visual timings in the existing combat sequence.
Jump and Landing are paired halves of a step over a low obstacle. Turn clips rotate about the body.

POSE CONTROLS
Enable overlays to see the controls. The Elephant.Controls bone above the ears
has 17 properties under Bone Properties > Custom Properties. Zero is neutral.
Use front_thigh_parent.L and .R and thigh_parent.L and .R for the IK_FK slider.
0 is IK and 1 is FK. Match the appropriate limb before switching a keyed pose.
front_foot_ik and foot_ik move individual feet. Use the heel, toe, shoulder,
hips, torso, neck, jaw_master and tail controls on Rigify. Curl.01 through
Curl.09 bend the trunk from the root to the tip.
The SOL channels carry local pose corrections. The ADJ layer carries manual
overrides. The four volume shape keys are driven by shoulder and hip flexion.
The Studio preview uses the baked bone data. Blender-specific shape keys stay here.

WORKFLOW
Preserve the source. Fit the skeleton to the individual species. Test the controls
and the weights. Author motion, daily behaviours and attacks. Test blending and
foot contact in the preview. Approve the variant treatment before replacement.
""")
sc.frame_set(1)
rig['Inspection']='Enable overlays for Rigify. Select Elephant.Controls in Pose Mode to edit expression, spine, ears, temples, shoulders, hips, foot roll and tail in Bone Properties.'
b.context.view_layer.objects.active=rig
rig.data.bones.active=rig.data.bones['Elephant.Controls']
for f in ['move.py','life.py','fight.py','anim.py','guide.json','weights.py','lids.json','polish.json']:
 if not os.path.exists(D+"/"+f):continue
 text=b.data.texts.new("Source • "+f);text.write(open(D+'/'+f,encoding='utf-8-sig').read())
for area in b.context.screen.areas:
 if area.type=='VIEW_3D':
  view=area.spaces.active;view.overlay.show_overlays=False
  view.shading.show_cavity=False
  view.region_3d.view_distance=25.6
  view.region_3d.view_location=(0,0,5.8)
  view.region_3d.view_rotation=V((14,13,-3.55)).to_track_quat('-Z','Y')
notes.write("""\nThe neutral stance and standing returns have level foot pairs. The rest mesh
retains the original silhouette with four individually weighted ankles. The eyelids use the two Brow channels.
The sources in the Text Editor document key poses. Actions are baked and
editable without running any script. Scripts are not standalone installers.
01  Quiet sway     02  Walk     04  Charge     07  Lie down     09  Wake
13  Mud splash     16  Dust bath     17  Right swing     48  Left swing
19  Tusk Sweep     20  Titan Orb     21  Fault Line
""")
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=os.path.abspath("outputs/Elephant.blend"),compress=True)
