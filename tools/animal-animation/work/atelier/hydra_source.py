import bpy as b,numpy as np,os,json,sys
from pathlib import Path
D=Path("work/atelier")
A=Path("../new-chat-4/integration/assets/stations").resolve()
for path in sorted(A.glob('boss_hydra_forge.fbx')):
 k='hydra'
 d=D/k;d.mkdir(exist_ok=True)
 if (d/'orig.npz').exists():continue
 b.ops.wm.read_factory_settings(use_empty=True)
 b.ops.import_scene.fbx(filepath=str(path),use_anim=False,use_image_search=False)
 arm=next(o for o in b.context.scene.objects if o.type=="ARMATURE")
 ms=[o for o in b.context.scene.objects if o.type=="MESH"]
 mesh=max(ms,key=lambda x:len(x.data.vertices))
 x=np.array([v.co[:] for v in mesh.data.vertices])
 a=np.array([p.vertices[:] for p in mesh.data.loop_triangles])
 n=[g.name for g in mesh.vertex_groups];w=np.zeros((len(x),len(n)))
 for v in mesh.data.vertices:
  for g in v.groups:w[v.index,g.group]=g.weight
 P={t.name:t.head_local[:] for t in arm.data.bones};par={t.name:t.parent.name if t.parent else None for t in arm.data.bones}
 json.dump(P,open(d/'orig.json','w'));json.dump(par,open(d/'par.json','w'))
 np.savez(d/'orig.npz',x=x,a=a,w=w,n=n)
 print(k,len(ms),len(x),len(a),np.round(x.min(axis=0),2),np.round(x.max(axis=0),2),n,flush=True)
