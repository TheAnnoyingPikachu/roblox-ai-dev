from pathlib import Path
import numpy as np,json,bpy as b,sys,hashlib
from mathutils import Vector
D=Path("work/atelier").resolve();Q=D/"earth";k="rhino_earth";sys.path.insert(0,str(D))
import studio
studio.BASE=Q/'intermediate';studio.DEST=Q/'generated'
studio.build(k)
studio.verify(k,dense=True)
s=b.context.scene
mesh=next(o for o in s.objects if o.name.endswith('Original mesh') and o.type=='MESH')
rig=next(o for o in s.objects if o.name.startswith("02 ") and o.type=='ARMATURE')
m=mesh.data
v=np.empty(len(m.vertices)*3,'f');m.vertices.foreach_get('co',v);v=v.reshape((-1,3))
tri=np.asarray([list(p.vertices) for p in m.loop_triangles]);loops=np.asarray([list(p.loops) for p in m.loop_triangles])
uv=m.uv_layers.active;uvs=np.empty(len(uv.data)*2,'f');uv.data.foreach_get('uv',uvs);corners=uvs.reshape((-1,2))[loops]
img=next(i for i in b.data.images if i.name.endswith("Original albedo"))
src=studio.ASSETS/'creature_rhino_earth_forge.fbx'
with np.load(D/'bridge/cache/rhino_earth.npz') as a:
 assert a['digest'].item()==hashlib.sha256(src.read_bytes()).hexdigest()
 print('IDENTITY',len(v),len(tri),abs(a['x']-v).max(),np.array_equal(tri,a['a']),abs(corners-a['uv']).max(),flush=True)
 assert np.array_equal(v,a['x']) and np.array_equal(tri,a['a']) and np.array_equal(corners,a['uv'])
 assert img.packed_file.data==src.with_suffix('.png').read_bytes()
orig=np.load(D/k/'orig.npz')
rig['Preservation']='All original vertices, triangle indices, UVs and packed albedo match the Earth Rhino source.'
rig['Rigging']='Individual leg solvers, joint support, a horn locked to the skull, weighted ear shells and a separate lower jaw.'
rig['Review']='Earth Rhino | 50 revised actions. Markers preserved. No signature effect applied.'
s.name='Earth Rhino  |  Original surface'
for area in b.context.screen.areas:
 if area.type=='VIEW_3D':
  r=area.spaces.active.region_3d;r.view_rotation=Vector((-14,15,-4.4)).to_track_quat('-Z','Y')
  r.view_location=(0,0,4.8);r.view_distance=23.4
if 'Blink' in rig:
 lids=[]
 for o in s.objects:
  if not o.name.startswith('Eyelids.') or o.type!='MESH':continue
  md=o.data
  pts=[np.array([p.co[:] for p in shape.data]) for shape in md.shape_keys.key_blocks]
  indices=[];uv=[]
  for t in md.loop_triangles:
   indices.append(t.vertices[:]);uv.append([md.uv_layers.active.data[l].uv[:] for l in t.loops])
  lids.append(dict(points=np.stack(pts).round(7).tolist(),a=indices,uv=uv))
 (Q/'lids.json').write_text(json.dumps(lids))
 print('EYELIDS',len(lids))
a=next(ac for ac in b.data.actions if ac.get("MotionKey")=="idle")
studio.attach(rig,a);s.frame_start=1;s.frame_end=round(a.frame_end);s.frame_set(1)
b.context.preferences.filepaths.save_version=0
b.ops.wm.save_as_mainfile(filepath=str(Path('outputs/Earth_Rhino_Rigify.blend').resolve()),compress=True)
print('EARTH_FINAL',flush=True)
v=np.empty(len(m.vertices)*3,'f')
results={}
for ac in list(b.data.actions):
 if 'MotionKey' not in ac:continue
 label=ac['MotionKey'];studio.attach(rig,ac)
 # Test original quarter frames and times when a clip ends between display frames.
 steps=round(24*ac['Duration'])*4
 low=10.;when=0
 for i in range(1,steps,2):
  t=1+ac['Duration']*24*i/steps
  s.frame_set(int(t),subframe=t-int(t))
  geo=mesh.evaluated_get(b.context.evaluated_depsgraph_get())
  geo.data.vertices.foreach_get('co',v)
  z=float(v[2::3].min())
  if z<low:low=z;when=t
 results[label]=[round(low,7),round(when,3)]
print('MINIMUM',sorted(results.items(),key=lambda x:x[1][0])[:8],flush=True)
(Q/'extra_frames.json').write_text(json.dumps(results,indent=2))

