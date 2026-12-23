"""Render three views in one exposure. No concept particles are saved to the action files."""
from pathlib import Path
from mathutils import Matrix,Vector
import bpy as b,numpy as np,math,json,sys,traceback
D=Path('work/atelier').resolve();out=D/'qa5'/'alts'/'stills';out.mkdir(parents=True,exist_ok=True)
archives={'lion_sun':'SunLion_Step5','cheetah_hurricane':'Hurricane_Cheetah_StormEye','jackal':'Jackal','elephant':'Elephant_Refined'}
sys.path.insert(0,str(D/'qa5'))
import jewelry
def shoot(tag):
 k=tag[:-1]
 f=Path('outputs',archives[k]+'.blend') if k in archives else Path('outputs','Atelier',k+'.blend')
 b.ops.wm.open_mainfile(filepath=str(f.resolve()),use_scripts=False)
 sc=b.context.scene
 actions={a['MotionKey']:a for a in b.data.actions if 'MotionKey' in a}
 rig=next(o for o in sc.objects if o.name.startswith('02 ') and o.type=='ARMATURE')
 mesh=max((o for o in sc.objects if o.type=='MESH' and o.modifiers and any(mod.type=='ARMATURE' for mod in o.modifiers)),key=lambda o:len(o.data.vertices))
 objs=[o for o in sc.objects if o.type=='MESH' and not o.hide_render and any(m.type=='ARMATURE' for m in o.modifiers)]
 if mesh not in objs:objs.append(mesh)
 for ob in sc.objects:
  if ob.type!='ARMATURE':ob.hide_render=True
 parts=jewelry.make(k,tag[-1],rig)
 W,H=720,620
 sc.render.engine='BLENDER_WORKBENCH'
 sc.render.resolution_x=W*3;sc.render.resolution_y=H;sc.render.resolution_percentage=42
 sc.render.film_transparent=False;sc.world=b.data.worlds.new('Background');sc.world.color=(.05,.07,.10);sc.display.shading.background_type='WORLD'
 sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGBA';sc.render.image_settings.quality=93
 sc.view_settings.view_transform='Standard';sc.view_settings.exposure=.12
 ss=sc.display.shading;ss.light='STUDIO';ss.studio_light='paint.sl';ss.color_type='TEXTURE'
 ss.show_specular_highlight=False;ss.show_shadows=False;ss.show_cavity=False
 sc.display.render_aa='16'
 cam=b.data.objects.new('Proof camera',b.data.cameras.new('Proof camera'))
 sc.collection.objects.link(cam);sc.camera=cam;cam.location=(W*1.5,H*.5,5500)
 cam.data.type='ORTHO';cam.data.ortho_scale=W*3;cam.data.clip_start=.1;cam.data.clip_end=14000
 def at(ac,t):
  rig.animation_data.action=ac;rig.animation_data.action_slot=ac.slots[0]
  duration=ac.get('Duration',(ac.frame_end-1)/24)
  ix=1+round(t*duration*24);sc.frame_set(ix)
  return ix
 def gait_take(which):
  ac=actions[which]
  feet=[p for p in rig.pose.bones if p.name.startswith('SOL-foot_')]
  if not feet:return .27
  best=-1e6;frac=.31
  for t in np.arange(.08,.99,.07):
   at(ac,t)
   pts=np.array([p.matrix.translation[:] for p in feet])
   x=pts[:,1]+pts[:,0]*.34
   score=np.diff(np.sort(x)).min()*1.65+np.ptp(x)*.42+np.ptp(pts[:,2])*.48
   if score>best:best=score;frac=t
  return frac
 family=k.split('_')[0]
 walk={'meerkat':'Sprint','giraffe':'Trot','elephant':'walk','tortoise':'walk','flamingo':'Run'}.get(family,'Sprint')
 if walk not in actions:walk='walk'
 action={'lion_shadow':'flare','rhino_earth':'sunfall','elephant_dino':'flare','cheetah_hurricane':'flare','elephant_war':'flare','flamingo_phoenix':'sunfall','lion_moon':'sunfall','jackal_zeus':'flare','meerkat_blackhole':'sunfall','tortoise_island':'sunfall','hydra':'sunfall','jackal_odin':'flare','rhino_crystal':'sunfall','flamingo_peacock':'flare','giraffe_diamond':'flare','giraffe_acacia':'sunfall','elephant':'flare'}.get(k,'pounce')
 if action not in actions:action='attack'
 combat=actions[action]
 moment={'flare':34/84,'pounce':19/48,'sunfall':82/144,'attack':.35}[action]
 habit='Habit' if 'Habit' in actions else 'idle'
 front=38 if family not in ('hydra','flamingo','elephant','rhino','tortoise') else {'hydra':10,'flamingo':48,'elephant':39,'rhino':46,'tortoise':47}[family]
 samples=[(habit,.32,front,8 if family not in ('tortoise','rhino') else 14),(walk,gait_take(walk),29 if k=='hydra' else 73,5),(action,moment,(-63 if k=='giraffe' else -45 if family!='hydra' else -22),9)]
 if family=='meerkat' or k=='flamingo':
  with np.load(D/k/'poses.npz') as take:
   q=take[action][:,:,:3]
   idx=list(json.loads((D/k/'rig.json').read_text())['P']).index
   if family=='meerkat':
    axes=[idx(n) for n in ('WristL','WristR','ForearmR','ForearmL','head','body','foot_bl','foot_br') if n in json.loads((D/k/'rig.json').read_text())['P']]
    reach=np.linalg.norm((q-q[0])[:,axes,:],axis=-1)
    score=reach.max(axis=1)*.6+reach.mean(axis=1)*.4
    samples[2]=(action,np.argmax(score)/(len(q)-1),-62,9)
    samples[1]=(walk,gait_take(walk),61,5)
    if k=='meerkat_star':samples[0]=(habit,.57,57,9)
   else:
    sep=q[:,idx('foot_bl')]-q[:,idx('foot_br')]
    r=max((abs(s[0]*math.cos(math.radians(a))+s[1]*math.sin(math.radians(a)))+.36*abs(s[2]),t,a) for t,s in enumerate(sep) for a in [-56,55,-32,32])
    samples[2]=(action,r[1]/(len(q)-1),r[2],9)
 info=[]
 for j,(label,u,angle,el) in enumerate(samples):
  ac=actions[label];frame=at(ac,u)
  a=math.radians(angle);e=math.radians(el)
  direction=Vector((-math.sin(a)*math.cos(e),math.cos(a)*math.cos(e),-math.sin(e)))
  R=direction.to_track_quat('-Z','Y').to_matrix().transposed()
  dg=b.context.evaluated_depsgraph_get()
  geo=b.data.meshes.new_from_object(mesh.evaluated_get(dg))
  xyz=np.empty(len(geo.vertices)*3,'f');geo.vertices.foreach_get('co',xyz)
  xyz=xyz.reshape((-1,3))@np.array(R).T
  for part,m in parts():
   pp=np.asarray([v.co[:] for v in part.vertices])@np.array(R@m.to_3x3()).T+np.array(R@m.translation)
   xyz=np.vstack([xyz,pp])
  lo=xyz.min(0);hi=xyz.max(0);span=hi-lo;center=(hi+lo)*.5
  scale=min(W*.81/span[0],H*.80/span[1])*(.76 if k=='lion_sun' else 1.)
  matrix=Matrix.Translation((W*(.5+j),H*.5,0))@Matrix.Scale(scale,4)@Matrix.Translation(Vector(-center))@R.to_4x4()
  for ob in objs:
   obj=b.data.objects.new('Proof',geo if ob==mesh else b.data.meshes.new_from_object(ob.evaluated_get(dg)))
   sc.collection.objects.link(obj);obj.matrix_world=matrix@ob.matrix_world
  for part,m in parts():
   obj=b.data.objects.new('Adornment',part);sc.collection.objects.link(obj);obj.matrix_world=matrix@m
  piv={}
  for n in ['head','lhead','rhead','Jaw','neck1','spine','Crest','body','chest','tail','tail4','tail7','trunk4','foot_fl','foot_fr','foot_bl','foot_br','leg_fl','leg_fr']:
   o=rig.pose.bones.get('SOL-'+n)
   if o:
    v=matrix@rig.matrix_world@o.matrix.translation
    piv[n]=[round(v.x-W*j,1),round(H-v.y,1)]
  piv['ground']=[360,round(H*.5+span[1]*scale*.5,1)]
  info.append(dict(key=label,name=ac.name.split('|')[-1].strip(),frame=frame,p=piv))
 sc.render.filepath=str(out/("thumb"+tag+'.png'))
 b.ops.render.render(write_still=True)
 print("STILL",k,len(actions),len(objs),flush=True)
 (out/("thumb"+tag+'.json')).write_text(json.dumps(info,default=float,separators=(',',':')))
for k in sys.argv[sys.argv.index('--')+1:]:
 try:shoot(k)
 except Exception:
  traceback.print_exc();print("FAILED",k,flush=True)
