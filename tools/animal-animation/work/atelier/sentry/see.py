from pathlib import Path
import bpy as b, numpy as np, sys, math
from mathutils import Matrix as M, Vector as V
D=Path("work/atelier").resolve(); q=D/'sentry';sys.path.insert(0,str(D))
import studio
b.ops.wm.read_factory_settings(use_empty=True)
k='meerkat'
sc=b.context.scene
mesh=studio.geometry(k,'Meerkat',sc)
mesh.hide_render=True
def shoot():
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
    if sc.world is None:sc.world=b.data.worlds.new('QA world')
    sc.world.color=(.053,.064,.088)
    sc.display.render_aa='8'
    cam=b.data.objects.new('Proof camera',b.data.cameras.new('Proof camera'))
    sc.collection.objects.link(cam)
    sc.camera=cam
    cam.data.type='ORTHO'
    cam.data.clip_start=.1
    cam.data.clip_end=14000

    ss.show_cavity=True
    ss.cavity_type='WORLD'
    W,H=468,484
    sc.render.resolution_x=W*3
    sc.render.resolution_y=H*2
    cam.location=(1.5*W,H,4600)
    cam.data.ortho_scale=3*W
    for j,(angle,e) in enumerate([(0,0),(62,0),(115,0),(0,5),(60,-30),(80,45)]):
        az,el=map(math.radians,(angle,e))
        ray=V((-math.sin(az)*math.cos(el),math.cos(az)*math.cos(el),-math.sin(el)))
        rot=ray.to_track_quat('-Z','Y').to_matrix().transposed().to_4x4()
        x=W*(.5+j%3);y=H*(1.5-j//3)
        dist=(0,-.28,2.39) if j<3 else (.28,-1.01,2.52)
        ma=M.Translation((x,y,0))@M.Scale(94 if j<3 else 239,4)@rot@M.Translation(-V(dist))
        ob=b.data.objects.new("Source",mesh.data);sc.collection.objects.link(ob);ob.matrix_world=ma
    sc.render.filepath=str(q/'look.png')
    b.ops.render.render(write_still=True)
shoot()
