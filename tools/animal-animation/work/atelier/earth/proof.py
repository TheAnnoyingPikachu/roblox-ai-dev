"""Read-only Blender action review. Run from workspace root in Blender 5.2."""
import bpy as b
import numpy as np
import math, sys, json
from pathlib import Path
from mathutils import Matrix as M, Vector as V

out=Path(__file__).resolve().parent
W,H=320,207
def samples(k):
    def all_actions():
        table=json.load(open(out/'final'/k/'rig.json'))['clips']
        return [(a,t,sg) for a in table for t,sg in [(.34,66),(.74,-69)]]
    return {
        'all':all_actions(),
        'move':[
           ('Lie',.35,77),('Lie',.85,-54),('Sleep',.73,106),('Wake',.25,-66),
           ('LieCurl',.72,74),('Rise',.34,-75),('Groom',.37,-63),('Groom',.63,63),
           ('pounce',16,-62),('pounce',20,75),('flare',35,-46),('sunfall',83,72),
           ('walk',38,73),('Run',12,95),('Drink',.52,70),('die',.92,72)],
        'details':[
           ('Claw',11,70),('attack',11,-50),('Knockout',.84,72),('Heavy',16,107),
           ('Lie',111,102),('Lie',112,-91),('Wake',18,73),('Rise',66,72),
           ('Habit',.61,-49),('Chew',.39,58),('Sprint',.22,-73),('win',.65,-28)]}
def pos(mesh):
    p=np.empty(len(mesh.vertices)*3,'f')
    mesh.vertices.foreach_get('co',p)
    return p.reshape((-1,3))

def shoot(k):
    f=Path('outputs/Earth_Rhino_Rigify.blend').resolve()
    b.ops.wm.open_mainfile(filepath=str(f),use_scripts=False)
    sc=b.context.scene
    acts={a['MotionKey']:a for a in b.data.actions if 'MotionKey' in a}
    rig=next(o for o in sc.objects if o.type=='ARMATURE' and o.name.startswith('02 '))
    objs=[o for o in sc.objects if o.type=='MESH' and not o.hide_render and any(m.type=='ARMATURE' and m.object==rig for m in o.modifiers)]
    main=max(objs,key=lambda o:len(o.data.vertices))
    bind=pos(main.data)
    depth=np.ptp(bind[:,1])
    horn=np.where(bind[:,1]<bind[:,1].min()+.019*depth)[0]
    stomach=np.where((abs(bind[:,0])<.05*depth)&(abs(bind[:,1]-.10*depth)<.06*depth))[0]
    nose=np.where(bind[:,1]<bind[:,1].min()+.15*depth)[0]
    head=rig.pose.bones['SOL-head']
    inverse=head.bone.matrix_local.inverted()
    for ob in sc.objects:
        if ob.type!='ARMATURE':ob.hide_render=True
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
    report={'name':k,'source':str(f),'mtime':f.stat().st_mtime,'actions':len(acts),'tip_vertices':len(horn),'renders':{}}
    for section,specs in samples(k).items():
        W,H=(158,109) if section=="all" else (320,207)
        if 'ONLY' in sys.argv and section!=sys.argv[-1]:continue
        Nx=10 if section=="all" else 4
        Ny=len(specs)//Nx
        sc.render.resolution_x=W*Nx
        sc.render.resolution_y=H*Ny
        cam.location=(W*Nx*.5,H*Ny*.5,5500)
        cam.data.ortho_scale=max(W*Nx,H*Ny)
        rows=[]
        copies=[]
        for j,(name,t,angle) in enumerate(specs):
            ac=acts[name]
            rig.animation_data.action=ac
            rig.animation_data.action_slot=ac.slots[0]
            frame=int(min(ac.frame_end,t if type(t)==int else 1+round(t*ac['Duration']*24)))
            sc.frame_set(frame)
            a,e=map(math.radians,(angle,0 if section=='side' else 6))
            ray=V((-math.sin(a)*math.cos(e),math.cos(a)*math.cos(e),-math.sin(e)))
            R=ray.to_track_quat('-Z','Y').to_matrix().transposed()
            dg=b.context.evaluated_depsgraph_get()
            meshes={ob:b.data.meshes.new_from_object(ob.evaluated_get(dg)) for ob in objs}
            p=pos(meshes[main])
            assert p.shape==bind.shape and np.isfinite(p).all()
            trans=np.array(head.matrix@inverse)
            rigid=bind[horn]@trans[:3,:3].T+trans[:3,3]
            dev=float(np.linalg.norm(p[horn]-rigid,axis=1).max())
            rows.append({'clip':name,'frame':frame,'angle':angle,'floor_min':round(float(p[:,2].min()),5),
                         'belly':round(float(p[stomach,2].min()),4),'nose':round(float(p[nose,2].min()),4),
                         'horn_tip_deviation':round(dev,7),'length':round(float(depth),3)})
            xyz=p@np.array(R).T
            lo,hi=xyz.min(0),xyz.max(0)
            span=hi-lo
            scale=min((W-24)/span[0],(H-29)/span[1])
            x=W*(j%Nx)
            y=H*(Ny-1-j//Nx)
            matrix=M.Translation((x+W*.5,y+H*.5+10,0))@M.Scale(scale,4)@M.Translation(V(-(lo+hi)*.5))@R.to_4x4()
            for ob,geo in meshes.items():
                co=b.data.objects.new('QA',geo)
                sc.collection.objects.link(co)
                co.matrix_world=matrix@ob.matrix_world
                copies.append(co)
            text=b.data.curves.new('Take',type='FONT')
            text.align_x='CENTER'
            text.size=9 if section=='all' else 13
            text.body=f'{name}   /   {frame}    {"L" if angle>0 else "R"}'
            label=b.data.objects.new('Label',text)
            label.location=(x+.5*W,y+4,200)
            sc.collection.objects.link(label)
            copies.append(label)
        report['renders'][section]=rows
        sc.render.filepath=str(out/f'{k}_{section}.png')
        b.ops.render.render(write_still=True)
        print(k,section,'worst tip',max(row['horn_tip_deviation'] for row in rows),'floor',min(row['floor_min'] for row in rows),flush=True)
        for obj in copies:obj.hide_render=True
    suffix='_'+sys.argv[-1] if 'ONLY' in sys.argv else ''
    (out/f'{k}{suffix}.json').write_text(json.dumps(report,indent=2))

for key in sys.argv[sys.argv.index('--')+1:]:
    if key=='ONLY':break
    shoot(key)
