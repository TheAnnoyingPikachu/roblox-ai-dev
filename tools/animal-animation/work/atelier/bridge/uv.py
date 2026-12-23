"""Blender read-only extraction. Keep source charts per face corner, including split seams."""
from pathlib import Path
import sys, bpy, numpy as np, hashlib
here=Path(__file__).resolve().parent
args=sys.argv[sys.argv.index('--')+1:]
source=Path(args[0])
cache=here/'cache'
cache.mkdir(exist_ok=True)
for k in args[1:]:
    asset=source/('boss_hydra_forge.fbx' if k=='hydra' else 'creature_'+k+'_forge.fbx')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=str(asset),use_anim=False,use_image_search=False)
    mesh=max((o.data for o in bpy.context.scene.objects if o.type=='MESH'),key=lambda m:len(m.vertices))
    tris=mesh.loop_triangles
    xyz=np.array([v.co[:] for v in mesh.vertices])
    tri=np.array([p.vertices[:] for p in tris])
    uvsrc=mesh.uv_layers.active
    corner=np.empty(len(uvsrc.data)*2,'f')
    uvsrc.data.foreach_get('uv',corner)
    corner=corner.reshape(-1,2)[np.array([p.loops[:] for p in tris])]
    assert corner.shape==(len(tri),3,2) and np.isfinite(corner).all()
    with np.load(here.parent/k/'orig.npz') as src:
        assert np.array_equal(tri,src['a']) and np.allclose(xyz,src['x'],atol=.000001,rtol=0),k
    np.savez(cache/(k+'.npz'),x=xyz,a=tri,uv=corner,digest=hashlib.sha256(asset.read_bytes()).hexdigest())
    print('Corner UVs',k,len(tri),flush=True)

