"""Render three views in one exposure. No concept particles are saved to the action files."""
from pathlib import Path
from mathutils import Matrix,Vector
import bpy as b,numpy as np,math,json,sys,traceback
D=Path('work/atelier').resolve();out=D/'qa5'/'alts'/'motion';out.mkdir(parents=True,exist_ok=True)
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
 sc.render.resolution_x=W*3;sc.render.resolution_y=H;sc.render.resolution_percentage=100
 sc.render.film_transparent=True
 sc.render.image_settings.file_format='WEBP';sc.render.image_settings.color_mode='RGBA';sc.render.image_settings.quality=85
 sc.view_settings.view_transform='Standard';sc.view_settings.exposure=.12
 ss=sc.display.shading;ss.light='STUDIO';ss.studio_light='paint.sl';ss.color_type='TEXTURE'
 ss.show_specular_highlight=False;ss.show_shadows=False;ss.show_cavity=False
 sc.display.render_aa='8'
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
 label,_,angle,el=samples[2]
 ac=actions[label]
 dur=float(ac.get('Duration',(ac.frame_end-1)/24))
 N=24 if dur<2.5 else 42 if dur<4 else 48
 columns=6;rows=N//columns
 sc.render.resolution_x=360*columns;sc.render.resolution_y=310*rows
 cam.data.ortho_scale=max(W*columns,H*rows)
 cam.location=(W*columns*.5,H*rows*.5,5500)
 info=[];views=[];bounds=[]
 a=math.radians(angle);e=math.radians(el)
 direction=Vector((-math.sin(a)*math.cos(e),math.cos(a)*math.cos(e),-math.sin(e)))
 R=direction.to_track_quat('-Z','Y').to_matrix().transposed()
 for j in range(N):
  frame=at(ac,j/N)
  dg=b.context.evaluated_depsgraph_get()
  M=[]
  for ob in objs:
   geo=b.data.meshes.new_from_object(ob.evaluated_get(dg))
   xyz=np.empty(len(geo.vertices)*3,'f');geo.vertices.foreach_get('co',xyz)
   xyz=xyz.reshape((-1,3))@np.array(R@ob.matrix_world.to_3x3()).T+np.array(R@ob.matrix_world.translation)
   if len(xyz):bounds.extend((xyz.min(0),xyz.max(0)))
   M.append((geo,ob.matrix_world.copy()))
  for part,m in parts():
   M.append((part,m));pp=np.asarray([v.co[:] for v in part.vertices])@np.array(R@m.to_3x3()).T+np.array(R@m.translation)
   bounds.extend((pp.min(0),pp.max(0)))
  B={}
  for n in ['head','lhead','rhead','Jaw','Crest','spine','body','chest','tail','tail4','tail7','trunk4','foot_fl','foot_fr','foot_bl','foot_br','leg_fl','leg_fr']:
   o=rig.pose.bones.get('SOL-'+n)
   if o:B[n]=rig.matrix_world@o.matrix.translation
  views.append((frame,M,B))
 bounds=np.array(bounds)
 lo=bounds.min(0);hi=bounds.max(0);span=hi-lo;center=(hi+lo)*.5
 scale=min(W*.835/span[0],H*.83/span[1])
 for j,(frame,M,B) in enumerate(views):
  x0=W*(j%columns);y0=H*(rows-1-j//columns)
  matrix=Matrix.Translation((W*.5,H*.5,0))@Matrix.Scale(scale,4)@Matrix.Translation(Vector(-center))@R.to_4x4()
  for geo,obmat in M:
   obj=b.data.objects.new('Flipbook',geo)
   sc.collection.objects.link(obj);obj.matrix_world=Matrix.Translation((x0,y0,0))@matrix@obmat
  piv={}
  for n,z in B.items():
   v=matrix@z;piv[n]=[round(v.x,1),round(H-v.y,1)]
  piv['ground']=[360,round(H*.5+span[1]*scale*.5,1)]
  info.append(dict(frame=frame,p=piv))
 info=dict(duration=dur,frames=info,key=label)
 sc.render.filepath=str(out/(tag+'.webp'))
 b.ops.render.render(write_still=True)
 print("STILL",k,len(actions),len(objs),flush=True)
 (out/(tag+'.json')).write_text(json.dumps(info,default=float,separators=(',',':')))
for k in sys.argv[sys.argv.index('--')+1:]:
 try:shoot(k)
 except Exception:
  traceback.print_exc();print("FAILED",k,flush=True)
