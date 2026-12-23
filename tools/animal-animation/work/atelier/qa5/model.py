from pathlib import Path
import bpy as b,math,sys,json,numpy as np
from mathutils import Matrix,Vector
D=Path("work/atelier").resolve();Q=D/"qa5";sys.path.insert(0,str(D))
import studio
k="rhino_earth"
b.ops.wm.open_mainfile(filepath=str(Path('outputs/Atelier/rhino_earth.blend').resolve()),use_scripts=False)
sc=b.context.scene
rig=next(o for o in sc.objects if o.name.startswith('02 ') and o.type=='ARMATURE')
meshes=[o for o in sc.objects if o.type=='MESH' and any(m.type=='ARMATURE' for m in o.modifiers)]
body=max(meshes,key=lambda o:len(o.data.vertices))
for o in meshes:
 if o!=body:b.data.objects.remove(o,do_unlink=True)
data=np.load(Q/'basalt.npz')
g=json.load(open(D/k/'rig.json'))
mesh=b.data.meshes.new("Earth Rhino | sculpt")
mesh.from_pydata(data['x'].tolist(),[],data['a'].tolist());mesh.update()
assert not mesh.validate()
mat=b.data.materials.new("Sandstone | gold | lichen");mat.use_nodes=True
node=mat.node_tree.nodes.new('ShaderNodeVertexColor');node.layer_name='Mineral'
principled=mat.node_tree.nodes.get('Principled BSDF');principled.inputs['Roughness'].default_value=.79
mat.node_tree.links.new(node.outputs['Color'],principled.inputs['Base Color']);mesh.materials.append(mat)
color=mesh.color_attributes.new('Mineral','BYTE_COLOR','CORNER')
rgba=np.column_stack((data['c']/255,np.ones(len(data['a'])))).astype('f')
color.data.foreach_set('color_srgb',np.repeat(rgba,3,axis=0).flatten())
mesh.color_attributes.active_color=color
attr=mesh.attributes.new("Region","INT","FACE");attr.data.foreach_set('value',data['parts'].astype('i'))
old=body.data;body.data=mesh;body.name="Earth Rhino | carved stone";body['Palette']='Mineral';body['Region names']=' | '.join(data['component'].tolist());body['Provenance']='Independently constructed anatomy using the original Forge silhouette and current rig as guides'
studio.dress(body,rig,list(g['P']),data['w'])
if 'Blink' in rig:
 body.shape_key_add(name='Attentive',from_mix=False)
 eyes=body.shape_key_add(name='Resting',from_mix=False)
 part=data['component'].tolist().index('Iris')
 indices=np.unique(data['a'][data['parts']==part])
 v=data['x'][indices].copy()
 for ii,pt in zip(indices,v):
  s=1 if pt[0]>0 else -1
  pt[2]=5.32+(pt[1]+6.82)*.32
  pt[0]-=s*.43;pt[1]+=.23
  eyes.data[int(ii)].co[:]=pt
 drive=eyes.driver_add('value').driver
 variable=drive.variables.new();variable.name='v';variable.type='SINGLE_PROP'
 variable.targets[0].id=rig;variable.targets[0].data_path='["Blink"]'
 drive.expression='min(1,max(0,v))'
 print('Resting eye control',len(indices))
if old.users==0:b.data.meshes.remove(old)
act={a['MotionKey']:a for a in b.data.actions if 'MotionKey' in a}
def pose(label,t):
 a=act[label];rig.animation_data.action=a;rig.animation_data.action_slot=a.slots[0]
 sc.frame_start=1;sc.frame_end=round(g['clips'][label][1]*24)+1
 sc.frame_set(1+round(t*(sc.frame_end-1)))
pose("walk",.13)
sc.name="Earth Rhino | Studio review 01"
for area in b.context.screen.areas:
 if area.type=='VIEW_3D':
  s=area.spaces.active;s.shading.color_type='VERTEX';s.shading.show_cavity=True;s.shading.cavity_type='WORLD'
  s.shading.curvature_ridge_factor=.5;s.shading.cavity_ridge_factor=.43;s.shading.cavity_valley_factor=.54
  s.region_3d.view_distance=23;s.region_3d.view_location=(0,0,4.61);s.region_3d.view_rotation=Vector((-14,13,-3.8)).to_track_quat('-Z','Y')
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(Path('outputs/Earth_Rhino.blend').resolve()),compress=True)
print('CREATED',len(act),len(mesh.vertices),len(mesh.polygons))
b.ops.wm.open_mainfile(filepath=str(Path('outputs/Earth_Rhino.blend').resolve()),use_scripts=False)
sc=b.context.scene;rig=next(o for o in sc.objects if o.name.startswith('02 ') and o.type=='ARMATURE');body=b.data.objects["Earth Rhino | carved stone"]
act={a['MotionKey']:a for a in b.data.actions if 'MotionKey' in a}
assert len(act)==50 and len(body.data.polygons)==len(data['a'])
for ob in sc.objects:
 if ob.type!='ARMATURE':ob.hide_render=True
sc.render.engine='BLENDER_WORKBENCH'
sc.render.film_transparent=False;sc.world=b.data.worlds.new("review");sc.world.color=(.047,.069,.088)
ss=sc.display.shading;ss.background_type="WORLD";ss.light='STUDIO';ss.studio_light='paint.sl';ss.color_type='VERTEX';ss.show_specular_highlight=False;ss.show_cavity=True;ss.cavity_type='WORLD';ss.cavity_ridge_factor=.49;ss.cavity_valley_factor=.51
sc.display.render_aa='16'
sc.render.image_settings.file_format='PNG';sc.view_settings.view_transform='Standard';sc.view_settings.exposure=.12
def strip(items,w,h,file,cols):
 cam=b.data.objects.new('Camera',b.data.cameras.new('Camera'));sc.collection.objects.link(cam);sc.camera=cam
 rows=len(items)//cols
 sc.render.resolution_x=w*cols;sc.render.resolution_y=h*rows;sc.render.resolution_percentage=100
 cam.location=(w*cols/2,h*rows/2,5500);cam.data.type='ORTHO';cam.data.ortho_scale=max(w*cols,h*rows);cam.data.clip_start=.1;cam.data.clip_end=15000
 added=[]
 for j,(label,t,angle,el) in enumerate(items):
  pose(label,t);a=math.radians(angle);e=math.radians(el)
  R=Vector((-math.sin(a)*math.cos(e),math.cos(a)*math.cos(e),-math.sin(e))).to_track_quat('-Z','Y').to_matrix().transposed()
  dg=b.context.evaluated_depsgraph_get();geo=b.data.meshes.new_from_object(body.evaluated_get(dg))
  v=np.empty(len(geo.vertices)*3,'f');geo.vertices.foreach_get('co',v);v=v.reshape((-1,3))@np.array(R).T
  hi=v.max(0);lo=v.min(0);delta=hi-lo;scale=min(w*.90/delta[0],h*.87/delta[1])
  m=Matrix.Translation((w*(.5+j%cols),h*(rows-.5-j//cols),0))@Matrix.Scale(scale,4)@Matrix.Translation(Vector(-(hi+lo)*.5))@R.to_4x4()
  obj=b.data.objects.new('Proof',geo);sc.collection.objects.link(obj);obj.matrix_world=m;added.append(obj)
 sc.render.filepath=str(file);b.ops.render.render(write_still=True)
 for ob in added:b.data.objects.remove(ob,do_unlink=True)
strip([('idle',0,41,14),('walk',.25,-75,6),('Sleep',.23,56,6),('sunfall',.57,-32,11)],570,370,Q/'mineral.png',2)
if 'full' in sys.argv:
 strip([('idle',.06,41,13),('walk',.25,-72,6),('Sleep',.23,56,6),('sunfall',.57,-36,11)],1240,790,Path("outputs/Earth_Rhino.png").resolve(),2)
 strip([(key,t,angle,6) for key in act for angle,t in [(48,.42),(-76,.65)]],155,112,Q/'all.png',10)

file=Path('outputs/Earth_Rhino.blend').resolve()
cache=np.load(D/k/'poses.npz')
result={}; v=np.empty(len(body.data.vertices)*3,'f')
for name,ac in act.items():
 rig.animation_data.action=ac;rig.animation_data.action_slot=ac.slots[0]
 n=len(cache[name]);z=1e4;worst=0
 for i in range(n):
  f=1+24*ac['Duration']*i/(n-1);sc.frame_set(int(f),subframe=f-int(f))
  ob=body.evaluated_get(b.context.evaluated_depsgraph_get())
  ob.data.vertices.foreach_get('co',v)
  assert np.all(np.isfinite(v))
  low=float(v[2::3].min())
  if low<z:z=low;worst=i+1
 result[name]=[n,z,worst]
print("VALIDATED",len(result),sum(s[0] for s in result.values()),min(s[1] for s in result.values()),[(k,s) for k,s in result.items() if s[1]<-.0001],flush=True)
(Q/'earth_report.json').write_text(json.dumps(result,indent=1))
