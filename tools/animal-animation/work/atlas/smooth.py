"""Correct large creases against fitted poses. All positions here in leg lengths.
Each adjustment acts on short-edge bevel groups; floor rings and face stay fixed.
"""
from pathlib import Path
import numpy as np
import skin
D=Path(__file__).resolve().parent

def mag(v):return np.sqrt((v*v).sum(axis=-1))
def mat(q):
 w,x,y,z=np.moveaxis(q,-1,0)
 return np.stack((1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w),
             2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w),
             2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)),axis=-1).reshape(*q.shape[:-1],3,3)
def controls(poses,names,legs):
 # Gather deep bends, max excursion and hip turnover under load.
 view=poses.items() if isinstance(poses,dict) else [('All',poses)]
 samples=[]
 for k,u in view:
  if not hasattr(u,'shape') or u.ndim!=3 or u.shape[-1]!=7:continue
  n=len(u)
  picks=set(range(0,n,19));picks.add(n-1)
  for d in legs:
   arm,foot=(names.index(p+d) for p in ('leg_','foot_'))
   picks.add(int(np.argmin(mag(u[:,arm,:3]-u[:,foot,:3]))))
  samples.append(u[sorted(picks)])
 A=np.concatenate(samples,axis=0)
 reps=[]
 for clip in ['Run','Sprint','win','Claw','attack','Knockout']:
  if isinstance(poses,dict) and clip in poses:
   sample=poses[clip]
   take=sample[:21] if clip in ('Run','Sprint') else sample[::max(1,len(sample)//6)]
   reps.extend(range(len(A),len(A)+len(take)))
   A=np.concatenate([A,take])
 for d in legs:
  indices=[names.index(t+d) for t in ('leg_','lower_','Wrist_' if d[0]=='f' else 'Hock_','foot_')]
  a,b,c,f=A[:,indices,:3].transpose(1,0,2)
  Q=A[:,indices,3:]
  joints=np.abs((Q[:,1:]*Q[:,:-1]).sum(-1))
  for field in [*joints.T,mag(f-a),*(f-a).T,(b-f)[:,1],(a-b)[:,0]]:
   reps.extend([int(np.argmin(field)),int(np.argmax(field))])
 ix=np.unique(np.r_[reps,np.linspace(0,len(A)-1,27,dtype=int)])
 return A[ix].astype('f')

def apply(k,P,W,poses):
 sp=k.split('_')[0];names=list(P)
 legs=[d for d in ('fl','fr','bl','br') if 'foot_'+d in P]
 if not legs:return W
 # The elongated feline wrists need finer independent bevel groups on
 # the extended claw and a second set of loaded samples on the return.
 feline=k in ('cheetah','cheetah_lightning','lion','lion_shadow','lion_sahara')
 narrow=k in ('cheetah','lion')
 h=.5*(P['leg_br'][2]+P['leg_bl'][2])
 with np.load(D/k/'orig.npz') as cache:
  x=(cache['x']/h).astype('f');faces=cache['a'].astype(np.intp)
 # The old seven-joint Sahara variant puts the neck pivot between the
 # forelegs, pulling the wrists into the mane. Rebuild this specific
 # distal region by side, then solve its shoulder junction below.
 if k=='lion_sahara':
  W=W.copy()
  for d,sign in (('fl',1),('fr',-1)):
   z=x[:,2]
   band=(x[:,1]<-1.23)&(x[:,1]>-2.67)&((x[:,0]+.115)*sign>.07)
   focus=skin.ease(z,1.094,.678)*skin.ease(abs(x[:,0]+.115),.12,.32)*band
   focus*=skin.ease(z,.078,.194)
   pad=skin.ease(z,.404,.212)
   mid=(1-pad)*skin.ease(z,.56,.285)
   upper=(1-pad-mid)*skin.ease(z,.402,.694)
   lower=1-pad-mid-upper
   W*=1-focus[:,None]
   for prefix,wt in [('leg_',upper),('lower_',lower),('Wrist_',mid),('foot_',pad)]:
    W[:,names.index(prefix+d)]+=wt*focus
  pick=np.argpartition(-W,3,axis=1)[:,:4]
  val=np.take_along_axis(W,pick,axis=1)
  val=np.rint(255*val/val.sum(1,keepdims=True))
  val[np.arange(len(val)),val.argmax(1)]+=255-val.sum(1)
  W.fill(0)
  np.put_along_axis(W,pick,val/255.,axis=1)
 # An edge shared by a bevel tighter than the wrist should move as one.
 edges=np.concatenate((faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]))
 short=mag(x[edges[:,0]]-x[edges[:,1]])<(.0065 if narrow else .0095 if feline else .012 if sp in ('flamingo','giraffe') else .017)
 contact=edges[short]
 if k in ('elephant_dino','elephant_sahara'):
  _,seed,n=np.unique(x,axis=0,return_index=True,return_inverse=True)
  contact=np.r_[contact,np.stack([np.arange(len(x)),seed[n.reshape(-1)]],axis=-1)]
 g=skin.components(contact,len(x))
 ng=int(g.max())+1;weights=np.zeros((ng,len(names)),dtype='f')
 np.add.at(weights,g,W)
 weights/=np.bincount(g)[:,None]
 z=np.full(ng,100.,dtype='f')
 np.minimum.at(z,g,x[:,2])
 # Free groups in the loaded range. A small margin above the pad is
 # frozen so a newly weighted vertex can never become a sole contact.
 candidates=weights.copy();allowed=np.zeros(ng,bool)
 control=np.zeros((ng,len(legs)),dtype='f')
 for l,d in enumerate(legs):
  ids=[names.index(t+d) for t in ('Blade_','leg_','lower_','Wrist_' if d[0]=='f' else 'Hock_','foot_','Toe_')]
  control[:,l]=weights[:,ids].sum(axis=-1)
 for l,d in enumerate(legs):
  ids=[names.index(t+d) for t in ('Blade_','leg_','lower_','Wrist_' if d[0]=='f' else 'Hock_','foot_','Toe_')]
  a,b,c,w,f,toe=ids
  active=(control[:,l]>.00001)&(control.argmax(axis=1)==l)&(z>(.105 if feline else .116))&(z<1.25)
  active&=(weights[:,[f,toe]].sum(axis=1)<.985)|(z>(.15 if feline else .175))
  allowed|=active
  # Reserve space for anatomically adjacent controls before top-four clamp.
  for bone,knot,scale in [(a,.91,.17),(b,.726,.235),(c,.48,.224),(w,.31,.136),(f,.20,.124),
       (names.index('chest' if d[0]=='f' else 'body'),1.,.236)]:
   candidates[:,bone]+=active*.00024*np.maximum(0,1-abs(z-knot)/(2*scale))
 if sp=='flamingo':
  # Flight feathers and dorsal plumes meet on wide triangles. Carry
  # their bases with the same chest hinge on the outward fanning pose.
  for side in ('l','r'):
   j=names.index('leg_f'+side)
   region=(weights[:,j]>.0001)&(z>.72)
   allowed|=region
   for n in ('chest','body','spine','tail'):
    candidates[region,names.index(n)]+=.00011
 # Preserve any separate rigid facial, tusk and tail elements.
 if not allowed.any():return W
 tri=g[faces]
 norm=np.cross(x[faces[:,1]]-x[faces[:,0]],x[faces[:,2]]-x[faces[:,0]])
 size=mag(norm)
 pick=allowed[tri].any(axis=1)&(tri!=tri[:,0,None]).any(axis=1)&(size>3e-7)
 if not pick.any():return W
 faces=faces[pick];norm=norm[pick];size=size[pick];tri=tri[pick]
 unit=norm/size[:,None]
 # Exclude oversized bevel unions containing different painted regions.
 disagreement=np.zeros(ng,'f')
 np.maximum.at(disagreement,g,np.abs(W-weights[g]).sum(axis=1))
 allowed&=disagreement<(.22 if narrow else .38)
 # Freeze the inactive region even when some of its vertices share
 # a short edge with an eligible neighbour.
 free=(allowed[g])
 slots=np.argsort(-candidates,axis=1)[:,:4]
 selected=np.take_along_axis(weights,slots,axis=1)
 options=(np.take_along_axis(candidates,slots,axis=1)>0)&allowed[:,None]
 selected/=np.maximum(1e-7,selected.sum(axis=1,keepdims=True))
 # A simplex projection with four non-negative channels bounded above
 # by one. Position ties prefer the initial painting.
 q0=selected.astype('f')
 frames=controls(poses,names,legs)
 if feline:
  frames=np.concatenate([frames]+[poses[n][::4] for n in ('Jump','sunfall','pounce','Rest','attack','Claw','Groom','Heavy') if n in poses])
 if sp=='flamingo':
  frames=np.concatenate([frames]+[poses[n][::9] for n in ('Jump','sunfall','pounce','Rest') if n in poses])
 R=mat(frames[:,:,3:])
 T=frames[:,:,:3]/h-np.einsum('ibpq,bq->ibp',R,np.array(list(P.values()),dtype='f')/h)
 rft=R.transpose(0,2,3,1).reshape(-1,len(names));T=T.astype('f')
 # LBS transport at every triangle. Directed area agrees with the
 # area normal rotated by the triangle's mean skin.
 verts,ii=np.unique(faces,return_inverse=True);ii=ii.reshape(-1,3)
 rigid=np.concatenate((R,T[:,:,:,None]),axis=3).transpose(0,2,1,3).reshape(len(R)*3,-1)
 rest=np.column_stack([x[verts],np.ones(len(verts),'f')])
 def export(Q):
  t=np.rint(255*Q)
  t[np.arange(ng),t.argmax(axis=1)]+=255-t.sum(1)
  out=weights.copy()
  out.fill(0.)
  np.put_along_axis(out,slots,t/255.,axis=1)
  result=W.copy()
  result[free]=out[g[free]]
  return result
 def assess(Q):
  w=export(Q).astype('f')
  pts=(rigid@(w[verts,:,None]*rest[:,None,:]).reshape(len(verts),-1).T).reshape(-1,3,len(verts))
  u=pts[:,:,ii[:,1]]-pts[:,:,ii[:,0]]
  v=pts[:,:,ii[:,2]]-pts[:,:,ii[:,0]]
  normals=np.cross(u,v,axis=1)
  rf=(rft@w[faces].mean(axis=1).T).reshape(len(R),3,3,len(faces))
  target=np.einsum('fm,inmf->inf',unit,rf)
  ratio=np.einsum('inf,inf->if',normals,target)/size[None]
  return ratio,target
 def fit(q,rate,steps):
  ratio,target=assess(q)
  # Prioritize threatened triangles plus neighboring support.
  severity=np.maximum(.52-ratio,(ratio-1.75)*.21)
  ft=np.flatnonzero(severity.max(axis=0)>0)
  if not len(ft):return q
  ts=np.argpartition(-severity[:,ft],1,axis=0)[:2].ravel()
  ft=np.tile(ft,2)
  mask=severity[ts,ft]>(-.19 if narrow else -.22)
  ts=ts[mask];ft=ft[mask]
  # Gather affine transforms for the selected sparse (pose,face) pairs.
  tri_ids=tri[ft]
  ids=faces[ft]
  src=slots[tri_ids]
  frame_index=ts[:,None,None]
  A=R[frame_index,src]
  X=np.einsum('kclij,kcj->kcli',A,x[ids])+T[frame_index,src]
  fixed=~allowed[tri_ids]
  N=target[ts,:,ft]
  N/=np.maximum(.15,mag(N))[:,None]
  qbase=q[tri_ids]
  base=np.einsum('kcli,kcl->kci',X,qbase)
  # Fixed barrier vertices must represent their exact incoming pose.
  if fixed.any():
   ij=np.nonzero(fixed)
   vi=ids[ij];frame=ts[ij[0]]
   base[ij]=np.einsum('mb,mbi->mi',W[vi],np.einsum('mbij,mj->mbi',R[frame],x[vi])+T[frame])
  X-=base[:,:,None,:]
  X[fixed]=0.
  den=np.maximum(size[ft],.000018)
  importance=np.minimum(2.8,(den/.006)**.76) if narrow else np.minimum(1.8,(den/.006)**.52)
  G=tri_ids.flatten()
  count=options.sum(1,keepdims=True).clip(1).astype('f')
  gradavg=np.zeros_like(q);vavg=np.zeros_like(q)
  def project(z):
   z=np.where(options,z,-100)
   s=np.sort(z,axis=1)[:,::-1]
   b=((s.cumsum(1)-1)/np.arange(1,5,dtype='f')).max(1)
   return np.where(allowed[:,None],np.maximum(0,z-b[:,None]),q0)
  for iteration in range(steps):
   p=base+np.einsum('kcli,kcl->kci',X,q[tri_ids]-qbase)
   ab=p[:,1]-p[:,0];ac=p[:,2]-p[:,0]
   signed=np.sum(N*np.cross(ab,ac),axis=1)/den
   d=np.minimum(0.,signed-(.361 if narrow else .279))+.25*np.maximum(0.,signed-1.85)
   factor=(np.clip(d,-1.,1.)*importance/den)[:,None]
   gb=np.cross(ac,N)*factor;gc=np.cross(N,ab)*factor
   item=np.stack([-gb-gc,gb,gc],axis=1)
   item+=.115*(p-base)
   item[:,:,2]+=np.minimum(0,p[:,:,2]-.005)*121
   raw=np.einsum('kcli,kci->kcl',X,item).reshape(-1,4)
   grad=np.stack([np.bincount(G,w,minlength=ng) for w in raw.T],axis=1).astype('f')+(.008 if narrow else .019)*(q-q0)
   grad=(grad-((grad*options).sum(1,keepdims=True)/count))*options
   gradavg=.70*gradavg+.3*grad;vavg=.89*vavg+.11*grad**2
   step=rate*(1-iteration/steps)**.81
   q=project(q-step*gradavg/(np.sqrt(vavg)+1.e-5))
  return q
 q=q0
 schedule=[(.026,35),(.022,28),(.016,24),(.012,24),(.008,20),(.006,18),(.004,15)]
 if feline:schedule=[(.022,35),(.021,34),(.020,28),(.016,25),(.014,22),(.013,22),(.011,22),(.009,22),(.007,22),(.005,18),(.003,16)]
 for rate,steps in schedule:q=fit(q,rate,steps)
 out=export(q)
 return out
