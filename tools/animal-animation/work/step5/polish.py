import bpy as b,os,sys,math,json,numpy as np
from mathutils import Matrix as M,Vector as V,Quaternion as Q
from math import radians as rad,cos,sin,pi
D=os.path.abspath("work/step5")
b.ops.wm.open_mainfile(filepath=D+'/anatomy.blend',use_scripts=False)
sc=b.context.scene
rig=next(o for o in sc.objects if o.name.startswith('02 '))
sk=next(o for o in sc.objects if o.name.startswith('03 '))
mesh=next(o for o in sc.objects if o.name.startswith("Sun Lion") and o.type=="MESH")
guide=json.load(open(D+'/guide.json'))
P={n:V((-x,z,y)) for n,x,y,z in guide['bind']}
rig.name="02 • Sun Lion  |  Rigify controls"
b.context.view_layer.objects.active=rig
b.ops.object.mode_set(mode='EDIT')
eb=rig.data.edit_bones
control=rig.data.collections.new("Lion • Performance")
helpers=rig.data.collections.new("Lion • Adjustments")
def add(n,p,par,col):
 o=eb.new(n);o.head=p;o.tail=p+V((0,.43,0));o.parent=eb[par];o.use_deform=False
 for c in list(o.collections):c.unassign(o)
 col.assign(o)
 return o
master='Lion.Controls'
add(master,V((0,-5.7,10.7)),'root',control)
settings={}
def option(label,note,lo=-1,hi=1,default=0.):
 settings[label]=(note,lo,hi,default)
option("Spine reach","Shorten or lengthen the rib-to-pelvis span.")
option("Back arch","Flex the lumbar curve and lift the ribs.")
option("Chest swell","Independent rib expansion for a held breath.")
option("Snarl","Lift the muzzle, angle the brows and draw the ears back.",0)
option("Open jaw","Rotate only the lower jaw, preserving the muzzle.",0)
option("Brow raise","Lift or lower the brow tufts.")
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
 mv('Brow'+side,2,'0.097*a-0.045*b','Brow raise','Snarl')
 rot('Brow'+side,1,str(.22*x)+'*a','Snarl')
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
def limit(n,limits):
 if n not in pb:raise ValueError(n)
 o=pb[n];c=o.constraints.new('LIMIT_ROTATION');c.name='Lion • Joint limits';c.owner_space='LOCAL';c.use_transform_limit=True
 for xyz,bounds in zip("xyz",limits):
  lo,hi=(-bounds,bounds) if isinstance(bounds,int) else bounds
  setattr(c,'use_limit_'+xyz,True)
  setattr(c,'min_'+xyz,rad(lo));setattr(c,'max_'+xyz,rad(hi))
for n,q in {'hips':(30,30,35),'chest':(35,28,36),'neck':(47,44,56),'head':(55,52,72),'jaw_master':((-24,38),17,18),'tail_master.001':(64,54,74)}.items():limit(n,q)
for side in 'LR':
 for n,q in {'shoulder':(38,28,51),'upper_arm_fk':(88,45,72),'thigh_fk':(94,45,58),'forearm_fk':(129,14,15),'shin_fk':(133,15,14),'ear':(48,52,62),'foot_ik':(68,48,65),'hand_ik':(79,50,73),'hand_fk':(83,21,26),'foot_fk':(90,23,28),'r_toe':(55,15,18),'f_toe':(56,16,19)}.items():limit(n+'.'+side,q)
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
 correction('Hind fold • '+side.upper(),'leg_b'+side,'foot_b'+side,'min(1,max(0,(3.25-dist)/1.33))',lambda p:V((s*.085,0,.032))*bell(p.x,s*1.48,.69)*bell(p.y,.2,1.36)*bell(p.z,2.67,.62))
 correction('Shoulder volume • '+side.upper(),'leg_f'+side,'foot_f'+side,'min(1,max(0,(3.33-dist)/1.5))',lambda p:V((s*.1,.017,.027))*bell(p.x,s*1.24,.84)*bell(p.y,-4.94,1.26)*bell(p.z,3.84,1.43))
for o in rig.data.collections_all:
 if o.name in ('Face (Secondary)','Spine (Tweak)','Tail (Tweaks)','Paws (Tweak)') or '(Tweak)' in o.name:o.is_visible=False
sc.frame_set(1)
b.context.view_layer.update()
print('ADJUSTMENTS',len(driven),len(settings),'shape keys',len(mesh.data.shape_keys.key_blocks))
print('DRIVERS_OK',all(d.driver.is_valid for d in rig.animation_data.drivers if 'ADJ-' in d.data_path))
notes=b.data.texts.new('START HERE • Sun Lion')
notes.write("""SUN LION     /     ANIMATION STUDY
The original geometry and colour map are packed in this file.
01   Fitted feline metarig
02   Rigify control armature. Select the rig for animation.
03   53-joint skeleton, driven by the Rigify rig. Unhide to inspect the hierarchy.

Open the Action Editor on armature 02 and choose a numbered SOL action.
Use the action range. Walk repeats on frames 1 to 192. Playback is 24 fps.
Power action markers are visual timings in the existing combat sequence.
Jump ends at the apex and Landing begins there. Turn clips rotate about the body.

POSE CONTROLS
Enable overlays to see the controls. The Lion.Controls bone above the mane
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
rig['Inspection']='Enable overlays for Rigify. Select Lion.Controls in Pose Mode to edit expression, spine, ears, ruffs, shoulders, hips, paw roll and tail in Bone Properties.'
b.context.view_layer.objects.active=rig
rig.data.bones.active=rig.data.bones['Lion.Controls']
b.context.preferences.filepaths.save_version=0
import json
def equip_solar():
 spec=json.load(open(D+'/crown.json'))
 coll=b.data.collections.new('04 • Solar Crown  |  Toggle visibility')
 sc.collection.children.link(coll)
 mats=[]
 for i,h in enumerate(spec['palette']):
  c=tuple((int(h[j:j+2],16)/255.)**2.2 for j in (0,2,4))+(1.,)
  m=b.data.materials.new('Solar Crown • %02d'%(i+1));m.diffuse_color=c
  m.use_nodes=True
  nt=m.node_tree;bs=nt.nodes.get("Principled BSDF")
  bs.inputs['Base Color'].default_value=c
  bs.inputs['Metallic'].default_value=.46 if i<4 else .12
  bs.inputs['Roughness'].default_value=.25
  bs.inputs['Emission Color'].default_value=c
  bs.inputs['Emission Strength'].default_value=2.5 if i>=8 else .91
  mats.append(m)
 for tag,part in zip(['Corona • 7 garnets','Dawn • brow light','Embers • mane sparks'],spec['groups']):
  objmesh=b.data.meshes.new(tag)
  verts=[(-x,z,y) for x,y,z in part['v']]
  objmesh.from_pydata(verts,[],[tuple(int(i)-1 for i in t[:3]) for t in part['f']])
  for m in mats:objmesh.materials.append(m)
  for p,t in zip(objmesh.polygons,part['f']):p.material_index=t[3]-1
  objmesh.update()
  obj=b.data.objects.new(tag,objmesh)
  coll.objects.link(obj)
  obj.vertex_groups.new(name='SOL-'+part['bone']).add(list(range(len(verts))),1,'REPLACE')
  mod=obj.modifiers.new('Solar Crown • follows '+part['bone'],'ARMATURE');mod.object=rig
equip_solar()

for k,n,_ in json.load(open(D+"/guide.json"))["clips"]:
 for act in b.data.actions:
  if act.get("MotionKey")==k:act["Samples"]=n
notes.write("""\nSTEP 5    /    SOLAR CROWN\nCollection 04 switches the gold arc, the brow diamond and the three sparks together.\nFor each new bake run Step 5 • Leg audit.py in the Text Editor. Inspect the Results text.\nKeep wrists and cuffs on the paw socket. Mirror the entire strike after support is set.\nCheck hind hocks, pads, mane, sun emblem and floor across every low pose.\n""")
b.data.texts.new("Step 5 • Leg audit.py").write(open(D+"/audit.py",encoding="utf-8-sig").read())
sc.frame_set(1)
b.ops.wm.save_as_mainfile(filepath=os.path.abspath("outputs/SunLion_Step5.blend"),compress=True)
