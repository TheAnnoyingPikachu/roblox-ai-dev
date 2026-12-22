import bpy as b,os,sys,math,json,numpy as np
from mathutils import Matrix as M,Vector as V,Quaternion as Q
from math import radians as rad,cos,sin,pi
D=os.path.abspath("work/tempest")
b.ops.wm.open_mainfile(filepath=D+'/anatomy.blend',use_scripts=False)
sc=b.context.scene
rig=next(o for o in sc.objects if o.name.startswith('02 '))
sk=next(o for o in sc.objects if o.name.startswith('03 '))
mesh=next(o for o in sc.objects if o.name.startswith("Hurricane Cheetah") and o.type=="MESH")
guide=json.load(open(D+'/guide.json'))
P={n:V((-x,z,y)) for n,x,y,z in guide['bind']}
names=list(P)
def paint():
 while len(mesh.vertex_groups):mesh.vertex_groups.remove(mesh.vertex_groups[0])
 w=np.load(D+'/skin_lid.npy')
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
  col=(.35302734375,.76220703125) if row[3] else (.14306640625,.35302734375)
  for ii in poly.loop_indices:uv.data[ii].uv=col
 obj=b.data.objects.new('Blink • '+side,me);sc.collection.objects.link(obj)
 obj.vertex_groups.new(name='SOL-Brow'+side).add(list(range(len(pts))),1.0,'REPLACE')
 mod=obj.modifiers.new('Lid hinge','ARMATURE');mod.object=sk

rig.name="02 • Hurricane Cheetah  |  Rigify controls"
b.context.view_layer.objects.active=rig
b.ops.object.mode_set(mode='EDIT')
eb=rig.data.edit_bones
control=rig.data.collections.new("Cheetah • Performance")
helpers=rig.data.collections.new("Cheetah • Adjustments")
def add(n,p,par,col):
 o=eb.new(n);o.head=p;o.tail=p+V((0,.43,0));o.parent=eb[par];o.use_deform=False
 for c in list(o.collections):c.unassign(o)
 col.assign(o)
 return o
master='Cheetah.Controls'
add(master,V((0,-5.7,9.35)),'root',control)
settings={}
def option(label,note,lo=-1,hi=1,default=0.):
 settings[label]=(note,lo,hi,default)
option("Spine reach","Shorten or lengthen the rib-to-pelvis span.")
option("Back arch","Flex the lumbar curve and lift the ribs.")
option("Chest swell","Independent rib expansion for a held breath.")
option("Snarl","Lift the muzzle, tension the cheeks and draw the ears back.",0)
option("Open jaw","Rotate only the lower jaw, preserving the muzzle.",0)
option("Blink","Close fitted lids over the eyes.",0)
option("Mane fan","Separate the two ruffs around the crest.")
option("Ear sweep","Prick or flatten the ears.")
option("Tail sway","Arc the tail from its root with increasing travel.")
for side in 'LR':
 option("Scapula "+side,"Slide the blade independently over the ribcage.")
 option("Hip "+side,"Shift the rear hip to carry weight.")
 for kind in ('Front','Rear'): option(kind+" roll "+side,"Adjust paw pitch, bracelet follow and toe roll.")
driven={}
def drive(n,field,axis,expr,props):
 if n not in driven:
  old=eb['SOL-'+n];h=add('ADJ-'+n,P[n],old.parent.name,helpers)
  old.parent=h;driven[n]=[]
 driven[n].append((field,axis,expr,props))
def mv(n,idx,expr,*keys):drive(n,'location',idx,expr,keys)
def rot(n,idx,expr,*keys):drive(n,'rotation_euler',idx,expr,keys)
mv('Lumbar',1,'0.13*a','Spine reach')
mv('Lumbar',2,'0.27*a','Back arch')
rot('Lumbar',0,'0.14*a','Back arch')
for k in ['Thorax','chest','BladeL','BladeR','RibL','RibR','spine']:
 mv(k,1,'-0.14*a','Spine reach')
 mv(k,2,'0.12*a+0.055*b','Back arch','Chest swell')
for k in ['neck1','Atlas','head','Muzzle','Jaw','EarL','EarR','BrowL','BrowR','Crest','Bib','RuffL','RuffR']:
 mv(k,1,'-0.16*a','Spine reach')
rot('Jaw',0,'0.34*a+0.083*b','Open jaw','Snarl')
mv('Muzzle',2,'0.093*a','Snarl')
rot('Crest',0,'-0.14*a','Mane fan')
mv('Crest',2,'0.11*a','Mane fan')
for i,n in enumerate(['tail','tail2','tail3','tail4']):
 mv(n,0,str(.047*i*i)+'*a','Tail sway')
 rot(n,2,str(-.05*i)+'*a','Tail sway')
for side,x in [('L',1),('R',-1)]:
 mv('Rib'+side,0,str(x*.115)+'*a','Chest swell')
 rot('Ear'+side,2,str(x*.44)+'*a+'+str(x*.19)+'*b','Ear sweep','Snarl')
 rot('Ear'+side,0,'0.23*a','Ear sweep')
 for axis,amount in enumerate((-.1805445,-.2395908,-.285)):mv('Brow'+side,axis,str(amount)+'*a','Blink')
 mv('Ruff'+side,0,str(x*.13)+'*a','Mane fan')
 rot('Ruff'+side,2,str(x*.093)+'*a','Mane fan')
 mv('Scapula'+side,1,'0.23*a','Scapula '+side)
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
 correction('Hind fold • '+side.upper(),'leg_b'+side,'foot_b'+side,'min(1,max(0,(2.76-dist)/1.33))',lambda p:V((s*.085,0,.032))*bell(p.x,s*1.28,.83)*bell(p.y,-.12 if s==1 else .59,1.34)*bell(p.z,2.67,.62))
 correction('Shoulder volume • '+side.upper(),'leg_f'+side,'foot_f'+side,'min(1,max(0,(2.81-dist)/1.5))',lambda p:V((s*.1,.017,.027))*bell(p.x,1.39 if s==1 else -1.73,.84)*bell(p.y,-4.41,1.26)*bell(p.z,3.41,1.21))
for o in rig.data.collections_all:
 if o.name in ('Face (Secondary)','Spine (Tweak)','Tail (Tweaks)','Paws (Tweak)') or '(Tweak)' in o.name:o.is_visible=False
sc.frame_set(1)
b.context.view_layer.update()
print('ADJUSTMENTS',len(driven),len(settings),'shape keys',len(mesh.data.shape_keys.key_blocks))
print('DRIVERS_OK',all(d.driver.is_valid for d in rig.animation_data.drivers if 'ADJ-' in d.data_path))

notes=b.data.texts.new('START HERE • Hurricane Cheetah')
notes.write("""HURRICANE CHEETAH     /     ANIMATION STUDY
The original geometry and colour map are packed in this file.
01   Fitted feline metarig
02   Rigify control armature. Select the rig for animation.
03   53-joint skeleton, driven by the Rigify rig. Unhide to inspect the hierarchy.

Open the Action Editor on armature 02 and choose a numbered HC action.
Use the action range. Walk repeats on frames 1 to 96. Playback is 24 fps.
Power action markers are visual timings in the existing combat sequence.
Jump ends at the apex and Landing begins there. Turn clips rotate about the body.

POSE CONTROLS
Enable overlays to see the controls. The Cheetah.Controls bone above the mane
has 17 properties under Bone Properties > Custom Properties. Zero is neutral.
Use upper_arm_parent.L and .R and thigh_parent.L and .R for the IK_FK slider.
0 is IK and 1 is FK. Match the appropriate limb before switching a keyed pose.
hand_ik and foot_ik move individual paws. Use the heel, toe, shoulder,
hips, torso, neck, jaw_master and tail controls on Rigify.
The SOL channels carry local pose corrections. The ADJ layer carries manual
overrides. The four volume shape keys are driven by shoulder and hip flexion.
The Studio preview uses the baked bone data. Blender-specific shape keys stay here.

WORKFLOW
Preserve the source. Fit the skeleton to the individual species. Test the controls
and the weights. Author motion, daily behaviours and attacks. Test blending and
paw contact in the preview. Approve the variant treatment before replacement.
""")
sc.frame_set(1)
rig['Inspection']='Enable overlays for Rigify. Select Cheetah.Controls in Pose Mode to edit expression, spine, ears, ruffs, shoulders, hips, paw roll and tail in Bone Properties.'
b.context.view_layer.objects.active=rig
rig.data.bones.active=rig.data.bones['Cheetah.Controls']
for f in ['move.py','life.py','fight.py','anim.py','guide.json','weights.py','legfix_optional.json','lids.json','lids.py']:
 text=b.data.texts.new("Source • "+f);text.write(open(D+'/'+f,encoding='utf-8-sig').read())
for area in b.context.screen.areas:
 if area.type=='VIEW_3D':
  view=area.spaces.active;view.overlay.show_overlays=False
  view.shading.show_cavity=False
  view.region_3d.view_distance=18.9
  view.region_3d.view_location=(0,-.25,4.78)
  view.region_3d.view_rotation=V((13,10,-3.35)).to_track_quat('-Z','Y')
notes.write("""\nThe neutral stance and standing returns have level paw pairs. The rest mesh
keeps its original asymmetrical bind. The eyelids use the two Brow channels.
The sources in the Text Editor document key poses. Actions are baked and
editable without running any script. Scripts are not standalone installers.
01  Watchful idle     02  Walk     04  Sprint     07  Lie down     09  Wake
13  Groom     16  Stalk and burst     17  Right claw     48  Left claw
19  Twister Tail     20  Eye of the Storm     21  Landfall
""")

# The head, crest and chest drive a floating rotor. No controls in the gameplay rig.
data=json.load(open(D+'/storm.json'))
effects=b.data.collections.new("04 • Storm Eye | toggle visibility");sc.collection.children.link(effects)
def accent_empty(name,parent=None):
 o=b.data.objects.new(name,None);effects.objects.link(o);o.empty_display_size=.1;o.parent=parent;return o
def linked(o,prop,i,formula):
 dr=o.driver_add(prop,i).driver;dr.type='SCRIPTED';dr.expression=formula
 for prefix,part in [('h','head'),('m','Crest'),('b','chest')]:
  for dim,axis in enumerate('xyz'):
   key=prefix+axis
   if key not in formula:continue
   v=dr.variables.new();v.name=key;v.type='TRANSFORMS'
   a=v.targets[0];a.id=rig;a.bone_target='SOL-'+part;a.transform_type='LOC_'+axis.upper();a.transform_space='WORLD_SPACE'
 return dr
pivot=accent_empty("Storm • stabilised carrier")
linked(pivot,'location',0,'.60*mx+.24*hx+.16*bx-.033')
linked(pivot,'location',1,'.60*my+.24*hy+.16*by+1.06+.77*min(1,max(0,(5.33-.60*mz-.24*hz-.16*bz)*.4))')
linked(pivot,'location',2,'max(4.8,.60*mz+.24*hz+.16*bz+.83+.097*sin(frame*.05667)+.05*sin(frame*.0971))')
v=linked(pivot,'rotation_euler',2,'atan2(hx-bx,by-hy)+.34-.4014257')
linked(pivot,'rotation_euler',0,'-.349066-.0384*sin(frame*.045)')
wheel=accent_empty('Storm • rotor',pivot)
linked(wheel,'rotation_euler',1,'-.00975*frame+.048*sin(.04417*frame)')
orbit=accent_empty('Storm • dew orbit',pivot)
linked(orbit,'rotation_euler',1,'.0525*frame')
mats=[]
for j,code in enumerate(data['palette']):
 col=tuple((int(code[i:i+2],16)/255.)**2.2 for i in (0,2,4))+(1.,)
 ma=b.data.materials.new("Storm • "+code);ma.diffuse_color=col;ma.use_nodes=True
 shader=ma.node_tree.nodes.get('Principled BSDF');shader.inputs['Base Color'].default_value=col
 shader.inputs['Metallic'].default_value=.7 if j<8 else .12;shader.inputs['Roughness'].default_value=.37
 if j>=8 or j==7:
  shader.inputs['Emission Color'].default_value=col;shader.inputs['Emission Strength'].default_value=1.65 if j>=8 else .45
 mats.append(ma)
for g in data['groups']:
 me=b.data.meshes.new('Storm • '+g['name'])
 me.from_pydata([(-x,z,y) for x,y,z in g['v']],[],[[i-1,j-1,k-1] for i,j,k,_ in g['f']]);me.update()
 for ma in mats:me.materials.append(ma)
 for f,row in zip(me.polygons,g['f']):f.material_index=row[3]-1
 ob=b.data.objects.new(me.name,me);effects.objects.link(ob);ob.parent=wheel
 if g['name']=='Dew':ob.parent=orbit;ob.location=V((-3.84,-.13,0))

notes.write("Toggle 04 in the Outliner to hide the Storm Eye. The Studio preview adds the two wind trails.\n")
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=os.path.abspath("outputs/Hurricane_Cheetah_StormEye.blend"),compress=True)
