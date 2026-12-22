import bpy as b,os,numpy as np,json,sys
from mathutils import Vector as V,Quaternion as Q
D=os.path.abspath('work/tempest')
b.ops.wm.open_mainfile(filepath=D+'/Tempest_Motion.blend' if 'test' in sys.argv else os.path.abspath('outputs/Hurricane_Cheetah_StormEye.blend'),use_scripts=False)
rig=next(o for o in b.context.scene.objects if o.name.startswith("02 "))
nextRig=next(o for o in b.context.scene.objects if o.name.startswith('03 '))
mesh=next(o for o in b.context.scene.objects if o.type=='MESH' and o.name.startswith('Hurricane Cheetah'))
guide=json.load(open(D+'/guide.json'))
def xyz(a):return V((-a[0],a[2],a[1]))
P={n:xyz(v) for n,*v in guide['bind']}
names=list(P)
print("actions",len(b.data.actions),len(rig.pose.bones),len(mesh.data.vertices),[i.name for i in b.data.images if i.packed_file])
sc=b.context.scene
assert len(nextRig.pose.bones)==53
print('game bones',len(nextRig.pose.bones), 'roots',len([o for o in nextRig.pose.bones if not o.parent]))
tested=0
for ac in b.data.actions:
 if not ac.get('MotionKey'):continue
 k=ac['MotionKey'];rig.animation_data.action=ac;rig.animation_data.action_slot=ac.slots[0]
 raw=np.load(D+'/pose_'+k+'.npy')
 err=0;rot=0;floor=20;maxZ=-20;loc=''
 for i in range(len(raw)):
  tested+=1
  t=1+ac['Duration']*24*i/(len(raw)-1)
  sc.frame_set(int(t),subframe=t-int(t))
  for n,r in zip(names,raw[i]):
   m=nextRig.pose.bones['SOL-'+n].matrix
   dv=(m.translation-P[n]-xyz(r[:3])).length
   if dv>err:err=dv;loc=n+' '+str(i)
   q=Q(xyz(r[3:]));e=abs(q.dot((m.to_quaternion() @ nextRig.pose.bones['SOL-'+n].bone.matrix_local.to_quaternion().inverted())));rot=max(rot,1-e)
  obj=mesh.evaluated_get(b.context.evaluated_depsgraph_get())
  p=np.empty(len(mesh.data.vertices)*3,dtype='f')
  obj.data.vertices.foreach_get('co',p)
  if p[2::3].min()<floor:
   who=int(p[2::3].argmin());worst=(i,tuple(round(x,2) for x in mesh.data.vertices[who].co))
  floor=min(floor,p[2::3].min());maxZ=max(maxZ,p[2::3].max())
 if floor<-.01:
  print(k,[(mesh.vertex_groups[g.group].name,round(g.weight,2)) for g in mesh.data.vertices[who].groups],worst)
 if floor<-.01 or err>.001 or rot>.0001:print('%s error %.5f %s q %.5f ground %.3f top %.3f'%(k,err,loc,rot,floor,maxZ))




print("Checked samples:",tested,flush=True)
