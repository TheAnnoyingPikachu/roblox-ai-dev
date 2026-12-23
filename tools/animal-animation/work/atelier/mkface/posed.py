import bpy as b
from pathlib import Path
from mathutils import Vector as V,Matrix as M
import numpy as np,math,sys,json
p=Path(__file__).resolve().parent
b.ops.wm.open_mainfile(filepath=str(Path('outputs/Atelier/meerkat.blend').resolve()),use_scripts=False)
sc=b.context.scene
mesh=max([o for o in sc.objects if o.type=='MESH' and 'Original mesh' in o.name],key=lambda o:len(o.data.vertices))
print('verts',len(mesh.data.vertices),mesh.matrix_world)
sc.render.engine='BLENDER_WORKBENCH'
sc.render.resolution_percentage=100
sc.render.film_transparent=False
sc.render.image_settings.file_format='PNG'
sc.render.image_settings.color_mode='RGB'
sc.view_settings.view_transform='Standard'
sc.view_settings.exposure=.1
ss=sc.display.shading
ss.light='STUDIO'
ss.studio_light='paint.sl'
ss.color_type='TEXTURE'
ss.show_specular_highlight=False
ss.show_shadows=False
ss.show_cavity=False
ss.background_type='WORLD'
if sc.world is None:sc.world=b.data.worlds.new('QA')
sc.world.color=(.03,.04,.07)
sc.display.render_aa='8'
for ob in sc.objects:ob.hide_render=True
cam=b.data.objects.new('camera',b.data.cameras.new('QA'))
sc.collection.objects.link(cam);sc.camera=cam;cam.data.type='ORTHO';cam.data.clip_start=.1;cam.data.clip_end=250
cam.location=(0,0,50);cam.data.ortho_scale=5.7;sc.render.resolution_x=1430;sc.render.resolution_y=440
for n,(az,el) in enumerate([(0,0),(45,0),(90,0)]):
 ob=b.data.objects.new('check',mesh.data.copy());sc.collection.objects.link(ob)
 v=np.load(p/'posing.npy')[n]
 for vert,x in zip(ob.data.vertices,v):
  vert.co=x
 ob.data.update()
 if n==0:
  for lid in list(sc.objects):
   if lid.name.startswith('Eyelids.') and lid.type=='MESH':
    q=lid.data
    surf=b.data.meshes.new('closed')
    surf.from_pydata([pt.co[:] for pt in q.shape_keys.key_blocks[-1].data],[],[tri.vertices[:] for tri in q.polygons])
    surf.materials.append(q.materials[0]);surf.uv_layers.new(name='albedo')
    for u,v in zip(surf.uv_layers[0].data,q.uv_layers[0].data):u.uv=v.uv
    item=b.data.objects.new('closed',surf);sc.collection.objects.link(item);item.parent=ob
 a,e=map(math.radians,(az,el))
 ray=V((-math.sin(a)*math.cos(e),math.cos(a)*math.cos(e),-math.sin(e)))
 R=ray.to_track_quat('-Z','Y').to_matrix().transposed().to_4x4()
 ob.matrix_world=M.Translation(V((1.9*(n-1),0.,0.)))@R@M.Translation(V((0,.80,-4.19)))
sc.render.filepath=str(p/'posed.png')
b.ops.render.render(write_still=True)