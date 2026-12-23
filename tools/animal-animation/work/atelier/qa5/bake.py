from pathlib import Path
import sys,numpy as np,json,bpy as bpy
D=Path("work/atelier").resolve()
sys.path.insert(0,str(D))
import studio
Q=D/'qa5';studio.BASE=Q
source=Path('outputs/Atelier').resolve()
studio.DEST=Path('outputs/Stage5').resolve()
for k in sys.argv[sys.argv.index('--')+1:]:
 d=Q/k
 out=studio.DEST/(k+'.blend')
 if "rebuild" in sys.argv or (d/'changed_motion.json').is_file():
  studio.build(k)
 else:
  bpy.ops.wm.open_mainfile(filepath=str(source/(k+'.blend')),use_scripts=False)
  sc=bpy.context.scene
  rig=next(o for o in sc.objects if o.name.startswith('02 ') and o.type=='ARMATURE')
  mesh=next(o for o in sc.objects if o.name.endswith('Original mesh') and o.type=='MESH')
  g=json.load(open(d/'rig.json'))
  with np.load(d/'poses.npz') as p:
   studio.dress(mesh,rig,list(g['P']),p['weights'])
  rig['QA stage']='Step 5 | leg weights and motion review'
  bpy.context.preferences.filepaths.save_version=0
  bpy.ops.wm.save_as_mainfile(filepath=str(out),compress=True)
 studio.verify(k,dense=True)
 print('CHECKED',k,flush=True)
