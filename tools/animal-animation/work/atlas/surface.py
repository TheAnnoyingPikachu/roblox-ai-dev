"""Pack the complete source geometry where an imported portrait has dropped faces."""
from pathlib import Path
import bpy, numpy as np, sys, struct
root=Path('work/atlas').resolve()
src=Path('../../assets/stations').resolve()
sys.path.insert(0,str(root))
import coat
for k in ['rhino','elephant_dino']:
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.fbx(filepath=str(src/('creature_'+k+'_forge.fbx')),use_anim=False,use_image_search=False)
 m=max((o.data for o in bpy.context.scene.objects if o.type=='MESH'),key=lambda m:len(m.vertices))
 v=coat.points(np.array([i.co[:] for i in m.vertices]))
 uv=m.uv_layers.active.data
 corners=np.array([(*uv[j].uv[:],m.loops[j].vertex_index) for tri in m.loop_triangles for j in tri.loops])
 corners[:,1]=1-corners[:,1]
 assert len(m.loop_triangles)<20000 and len(v)<60000
 unique,mapping=np.unique(corners,axis=0,return_inverse=True)
 records=np.zeros(len(unique),dtype=[('id','<u2'),('uv','<f4',2)])
 records['id']=unique[:,2]
 records['uv']=unique[:,:2]
 n=len(m.loop_triangles)
 assert len(unique)<65536
 buf=struct.pack('<III',len(v),len(records),n)+v.astype('<f4').tobytes()+records.tobytes()+mapping.astype('<u2').tobytes()
 (root/k/'surface.bin').write_bytes(buf)
 print(k,len(v),len(records),n,len(buf),flush=True)
