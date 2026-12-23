"""Check fitted motion data before staging it. Usage: python work/atlas/check.py rhino ...
Lengths and distances in original Blender units. Frames numbered from 1.
'fold' flags compare real triangle orientation to its weighted rigid rotations.
This finds potential trouble spots, not proof of visible self-intersection.
"""
import os
for name in ('OPENBLAS_NUM_THREADS','OMP_NUM_THREADS','MKL_NUM_THREADS'):
 os.environ[name]='1'
import sys,time,json,argparse
from pathlib import Path
import numpy as np
sys.dont_write_bytecode=True
import gait
ROOT=Path(__file__).resolve().parent
NORM=lambda x:np.linalg.norm(x,axis=-1)
def deg(q,p):
 dot=np.abs(np.sum(q*p,axis=-1))
 return np.degrees(2*np.arccos(np.clip(dot,0.,1.)))
def matrix(q):
 w,x,y,z=np.moveaxis(q,-1,0)
 return np.stack((1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w),
             2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w),
             2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)),axis=-1).reshape(*q.shape[:-1],3,3)
def worst(score,names):
 t,b=np.unravel_index(np.argmax(score),score.shape)
 return [round(float(score[t,b]),8),names[b],int(t)+2]
def route(k,clips,arr,P,names,H):
 # Condition on contact timing from the score, never infer fixed feet
 # by looking for small displacement in the results being measured.
 speeds=gait.speeds(k)
 scores=gait.build(k,k.split('_')[0],[],dict(zip(names,P)))
 tests={}
 for key in list(speeds)+['Left','Right','Turn','Sharp']:
  if key not in arr:continue
  d=float(clips[key][1]);frames=arr[key];times=np.linspace(0,d,len(frames))
  for leg in gait.FEET:
   name='foot_'+leg
   if name not in names:continue
   j=names.index(name)
   xy=frames[:,j,:2].copy()
   if key in speeds:
    # The in-place animal looks towards -Y. Undo its treadmill motion.
    xy[:,1]-=times*speeds[key]*H
    N,M,_,_,beats=gait.specs(k)[key]
    phase=np.mod(np.round(times*24-beats[gait.FEET.index(leg)],7),N)
    planted=phase<=M+1.e-5
    pair=planted[:-1]&planted[1:]&(phase[1:]>phase[:-1])
   else:
    a,b=np.asarray(scores[key][1][leg+'U']).T
    planted=np.interp(times,a,b)<=1.e-8
    pair=planted[:-1]&planted[1:]
   if not pair.any():continue
   err=NORM(np.diff(xy,axis=0))*pair
   # Peak drift over each uninterrupted stance is stricter than
   # measuring the single worst consecutive-frame interval.
   ends=np.diff(np.r_[0,pair,0]).nonzero()[0].reshape(-1,2)
   drift,first,last=max((float(NORM(xy[a:b+1]-xy[a]).max()),int(a)+1,int(b)+1) for a,b in ends)
   tests[key,leg]=dict(intervals=int(pair.sum()),max_step=float(err.max()),drift=drift,
                        first=first,last=last,mask=planted)
 return tests,speeds
def morphology(names):
 limbs={}
 for leg in gait.FEET:
  if 'foot_'+leg not in names:continue
  group=['leg_'+leg,'lower_'+leg,('Wrist_' if leg[0]=='f' else 'Hock_')+leg,'foot_'+leg,'Toe_'+leg]
  limbs[leg]=[names.index(n) for n in group]
 return limbs
def skin(orig,P,W,limbs,tests,arr,transforms,frames,sample_step):
 # Linear blend of rigid matrices about the fitted bind pivots. This
 # representation evaluates all vertices as one block per pose batch.
 x=orig['x'];faces=orig['a'].astype(np.intp)
 vtx=np.empty((len(x),len(P),4),dtype='f')
 vtx[:,:,:3]=(x[:,None,:]-P[None,:,:])*W[:,:,None]
 vtx[:,:,3]=W
 vtx=vtx.reshape(len(x),-1)
 footprint={}
 # Sample the complete lowest rest ring of each leg at every frame.
 for leg,chain in limbs.items():
  mass=W[:,chain].sum(axis=1)
  sel=np.flatnonzero(mass>.64)
  if len(sel)==0:continue
  bottom=x[sel,2].min()
  ring=sel[x[sel,2]<bottom+P[chain[0],2]*.055]
  footprint[leg]=ring
 foot_accum={leg:[] for leg in footprint}
 labels=[]
 for key,R in transforms.items():
  poses=arr[key]
  floor_mtx=np.concatenate((R[:,:,2,:],poses[:,:,2:3]),axis=2).astype('f').reshape(len(poses),-1)
  for leg,indices in footprint.items():
   low=(floor_mtx@vtx[indices].T).min(axis=1)
   foot_accum[leg].append(low)
   if (key,leg) in tests:
    entry=tests[key,leg];fixed=entry.pop('mask')
    z=low[fixed]
    entry.update(low_z=float(z.min()),high_z=float(z.max()),median_z=float(np.median(z)))
  labels.extend((key,i+1) for i in range(len(poses)))
 floor={}
 for leg,values in foot_accum.items():
  z=np.concatenate(values)
  j=int(z.argmin())
  floor[leg]=dict(low_z=float(z[j]),clip=labels[j][0],frame=labels[j][1],vertices=len(footprint[leg]))
 # Surface orientation audit. Evaluate non-rigid faces only. Omit
 # zero-area triangles and rigid single-bone islands, which cannot fold.
 x1=x[faces[:,1]]-x[faces[:,0]];x2=x[faces[:,2]]-x[faces[:,0]]
 raw=np.cross(x1,x2);size=NORM(raw)*.5
 wf=W[faces].mean(axis=1)
 group=np.zeros((len(faces),len(limbs)+1))
 parts=['other']+list(limbs)
 for idx,chain in enumerate(limbs.values(),1):group[:,idx]=wf[:,chain].sum(axis=1)
 group[:,0]=np.maximum(0,1-group.sum(axis=1))
 section=group.argmax(axis=1)
 total=np.bincount(section,weights=size,minlength=len(parts))
 valid=(size>max(size.max()*1.e-9,1.e-12))&(wf.max(axis=1)<.9999999)
 tri=np.flatnonzero(valid)
 selected=[];rotations=[];positions=[]
 for key,R in transforms.items():
  T=len(R);picks=np.unique(np.r_[np.arange(0,T,sample_step),frames[key],T-1])
  selected.extend((key,int(j)+1) for j in picks)
  rotations.append(R[picks]);positions.append(arr[key][picks,:,:3])
 rows=np.concatenate(rotations).astype('f')
 pos=np.concatenate(positions).astype('f')
 if not len(tri):return floor,dict(samples=len(selected),areas={})
 v,idx=np.unique(faces[tri],return_inverse=True);idx=idx.reshape(-1,3)
 weights=wf[tri].astype('f')
 unit=raw[tri]/(2*size[tri,None])
 area=size[tri];zone=section[tri]
 key_peak={};amount=np.zeros(len(tri),dtype=np.int32)
 skin_v=vtx[v]
 extrema=np.ones(len(tri));at=np.zeros(len(tri),int)
 areas={}
 # A face with a negative dot relative to its own transported normal
 # may have folded. Track bind area, not stretched area or face counts.
 # Near-zero projected normals are ambiguous and omitted.
 for start in range(0,len(rows),24):
  rr=rows[start:start+24];xyz=pos[start:start+24]
  motion=np.concatenate((rr,xyz[:,:,:,None]),axis=3).transpose(0,2,1,3).reshape(len(rr)*3,-1)
  vv=(motion@skin_v.T).reshape(len(rr),3,len(v))
  e1=vv[:,:,idx[:,1]]-vv[:,:,idx[:,0]]
  e2=vv[:,:,idx[:,2]]-vv[:,:,idx[:,0]]
  n=np.cross(e1,e2,axisa=1,axisb=1,axisc=1)
  rm=rr.transpose(0,2,3,1).reshape(len(rr)*9,-1)
  moved=(rm@weights.T).reshape(len(rr),3,3,len(tri))
  ref=np.einsum('bnmf,fm->bnf',moved,unit.astype('f'))
  dot=np.einsum('bnf,bnf->bf',n,ref)
  bad=dot<(-1.e-6*area)
  amount+=bad.sum(axis=0).astype(np.int32)
  change=dot/(area*2)
  loc=change.argmin(axis=0);worst=change[loc,np.arange(len(tri))]
  at[worst<extrema]=loc[worst<extrema]+start
  extrema=np.minimum(extrema,worst)
  if not bad.any():continue
  for s,category in enumerate(parts):
   mask=zone==s
   if not mask.any() or total[s]<1e-12:continue
   percentage=(bad[:,mask]@area[mask])*(100/total[s])
   for j in np.flatnonzero(percentage):
    label=selected[start+j]
    rate=float(percentage[j])
    if rate>key_peak.get((category,label[0]),(0.,))[0]:key_peak[category,label[0]]=rate,label[1]
   j=int(np.argmax(percentage))
   rate=float(percentage[j])
   if rate<=areas.get(category,{}).get('percent',0):continue
   ids=np.flatnonzero(mask&bad[j])
   clip,frame=selected[start+j]
   worst_ids=ids[np.argsort(-area[ids])[:5]]
   areas[category]=dict(percent=rate,clip=clip,frame=frame,faces=int(len(ids)),
      examples=[dict(face=int(tri[f]),verts=faces[tri[f]].tolist(),percent=float(100*area[f]/total[s])) for f in worst_ids])
 global hits
 hits=dict(ids=tri[amount>0],times=at[amount>0],minimum=extrema[amount>0],zone=zone[amount>0])
 peaks=sorted([(rate,z,clip,frame) for (z,clip),(rate,frame) in key_peak.items() if z!='other'],reverse=True)
 return floor,dict(samples=len(selected),frame_stride=sample_step,areas=areas,
    worst_limb_clips=peaks[:10],unique_faces=int((amount>0).sum()),degenerate_at_bind=int((size<1.e-12).sum()))

def check(k,g,cache,orig,stride=10):
 start=time.perf_counter();P=np.array(list(g['P'].values()),float)
 names=list(g['P']);clips=g['clips'];limbs=morphology(names)
 H=(P[names.index('leg_bl'),2]+P[names.index('leg_br'),2])*.5
 W=cache['weights'].astype(float)
 assert np.all(np.isfinite(W)) and W.shape==(len(orig['x']),len(names)),k
 assert limbs and H>0
 arr={};transforms={};angles=[];motion=[];pops={};errors=[];picks={};qerr=0.
 pairs=[(u,v) for group in limbs.values() for u,v in zip(group,group[1:])]
 i,j=np.array(pairs).T
 axis=P[j]-P[i]
 lengths=NORM(axis)
 ids=[names[t] for t in j]
 sample_count=0
 for key in clips:
  frames=np.array(cache[key],dtype=float)
  assert frames.shape[1:]==(len(P),7) and np.isfinite(frames).all() and len(frames)>1,(k,key)
  sample_count+=len(frames)
  pos=frames[:,:,:3];q=frames[:,:,3:]
  norm=NORM(q)
  assert norm.min()>1.e-4,(k,key)
  qerr=max(qerr,float(abs(norm-1).max()))
  q/=norm[:,:,None];arr[key]=frames
  R=matrix(q);transforms[key]=R
  rotation=deg(q[1:],q[:-1]);speed=NORM(pos[1:]-pos[:-1])
  angles.append([*worst(rotation,names),key])
  motion.append([*worst(speed,names),key])
  if rotation.max()>=40:pops[key]=dict(over40=int((rotation>=40).sum()),worst=worst(rotation,names))
  observed=pos[:,j]-pos[:,i]
  difference=np.abs(NORM(observed)-lengths)
  gap=NORM(observed-np.einsum('bfmn,fn->bfm',R[:,i],axis))
  for label,values in [('length',difference),('link_gap',gap)]:
   err,name,frame=worst(values,ids)
   errors.append((err,label,name,key,frame-1))
  # Include the largest displacement and angular step, low hip,
  # maximum knee fold and minimum head height in the surface sample.
  picks[key]=[int(rotation.max(axis=1).argmax()+1),int(speed.max(axis=1).argmax()+1),
              int(pos[:,names.index('body'),2].argmin()),int(pos[:,names.index('head'),2].argmin())]
  for chain in limbs.values():
   span=NORM(pos[:,chain[0]]-pos[:,chain[-2]])
   picks[key].extend([int(span.argmin()),int(span.argmax())])
 tests,speeds=route(k,clips,arr,P,names,H)
 floor,fold=skin(orig,P,W,limbs,tests,arr,transforms,picks,stride)
 for t in tests.values():t.pop('mask',None)
 stance={name+':'+leg:entry for (name,leg),entry in tests.items()}
 joins={}
 for a,b in ([(key,key) for key in ['idle',*gait.KEYS,'Sleep','SleepCurl']]+
     [('Accel','Run'),('Sprint','Brake'),('Brake','Stop'),('Jump','Land'),
      ('Lie','Sleep'),('Sleep','Wake'),('LieCurl','SleepCurl'),('SleepCurl','Rise'),
      ('Stop','idle'),('Land','idle'),('Wake','idle'),('Rise','idle')]):
  if a not in arr or b not in arr:continue
  startpose=arr[a][-1];endpose=arr[b][0]
  distance=NORM(startpose[:,:3]-endpose[:,:3]);spin=deg(startpose[:,3:],endpose[:,3:])
  joins[a+'>'+b]=dict(position=float(distance.max()),position_joint=names[distance.argmax()],
    angle=float(spin.max()),angle_joint=names[spin.argmax()])
 warnings=[]
 for tag,detail in joins.items():
  if detail['position']>H*.002 or detail['angle']>.3:warnings.append('seam '+tag)
 for tag in pops:warnings.append('40deg+ '+tag)
 for name,entry in stance.items():
  if entry['drift']>H*.005:warnings.append('drift '+name)
  if entry.get('high_z',0)>H*.025 or entry.get('low_z',0)<-H*.015:warnings.append('sole '+name)
 for name,area in fold['areas'].items():
  if area['percent']>.5:warnings.append('fold '+name+' '+area['clip'])
 if max(errors)[0]>H*.001:warnings.append('joint gap')
 return dict(animal=k,actions=len(clips),frames=sample_count,hip_height=float(H),joints=len(P),
   max_influences=int((W>1e-8).sum(1).max()),weight_error=float(np.abs(W.sum(1)-1).max()),
   quaternion_error=qerr,largest_length=max(e for e in errors if e[1]=='length'),
   largest_gap=max(e for e in errors if e[1]=='link_gap'),rotation_steps=sorted(angles,reverse=True)[:8],
   position_steps=sorted(motion,reverse=True)[:6],rotation_flags=pops,
   seams=joins,stance_intervals=sum(e['intervals'] for e in stance.values()),
   stance=stance,speeds={key:H*v for key,v in speeds.items()},floor=floor,fold=fold,
   warnings=warnings,elapsed=round(time.perf_counter()-start,3))
def summary(report):
 def peak(key):return max((entry[key] for entry in report['seams'].values()),default=0.)
 slip=max((entry['drift'] for entry in report['stance'].values()),default=0.)
 folds=report['fold']['areas']
 severity,tag=max([(v['percent'],n+'/'+v['clip']) for n,v in folds.items() if n!='other']+[(0.,'none')])
 print('%s %d clips %d frames | length %.7f gap %.7f drift %.6f | seam %.6f/%.3fdeg max %.1fdeg | folds %.3f%% %s | %d flags %.2fs'%(
   report['animal'],report['actions'],report['frames'],report['largest_length'][0],report['largest_gap'][0],slip,
   peak('position'),peak('angle'),report['rotation_steps'][0][0],severity,tag,len(report['warnings']),report['elapsed']),flush=True)
def main():
 parser=argparse.ArgumentParser(description=__doc__)
 parser.add_argument('animals',nargs='+')
 parser.add_argument('--stride',type=int,default=10,help='surface sampling stride in frames. 1 tests every triangle every frame')
 flags=parser.parse_args()
 for k in flags.animals:
  d=ROOT/k
  g=json.loads((d/'rig.json').read_text(encoding='utf-8-sig'))
  with np.load(d/'poses.npz') as cache,np.load(d/'orig.npz') as orig:
   report=check(k,g,cache,orig,max(1,flags.stride))
  (d/'checks.json').write_text(json.dumps(report,indent=2,allow_nan=False),encoding='utf-8')
  summary(report)
if __name__=='__main__':main()
