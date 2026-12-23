from collect import *
import check
mag=lambda v:np.linalg.norm(v,axis=-1)
def norm(v):return v/np.maximum(v.sum(axis=1,keepdims=True),1.e-14)
def quant(w):
 q=np.rint(255*w).astype(np.int32)
 q[np.arange(len(q)),w.argmax(axis=1)]+=255-q.sum(1)
 assert q.min()>=0
 return q/255
def fit(k):
 d=D/k;out=Q/k
 rig=json.load(open(d/'rig.json'))
 names=list(rig['P']);P=np.array(list(rig['P'].values()));h=float(P[names.index('leg_bl'),2])
 with np.load(out/'trouble.npz') as a:
  bad=a['ids'];samples=a['times']
 with np.load(d/'skin.npz') as m:x=m['x'];F=m['a']
 with np.load(d/'poses.npz') as z:
  W=z['weights'];tracks={k:z[k] for k in z.files if k!='weights'}
 active=np.unique(F[bad])
 # Do not disturb the ground, face, tusks, bill, ornament shells, toes or rigid islands.
 limbs=[i for i,n in enumerate(names) if n.startswith(('leg_','lower_','foot_','Hock_','Wrist_','KneePad_','Blade_','Deltoid_','Carpal_','Flank_','Primaries'))]
 eligible=(W[:,limbs].sum(1)>.09)&(x[:,2]>.15*h)&(W.max(1)<.99999)
 use=active[eligible[active]]
 assert len(use)>0
 touched=np.flatnonzero(np.isin(F,use).any(1))
 a,b,c=x[F[touched]].transpose(1,0,2)
 raw=np.cross(b-a,c-a);size=mag(raw)
 mask=size>np.max(size)*1e-8
 ids=touched[mask];area=size[mask];raw=raw[mask];u=raw/area[:,None]
 v,tri=np.unique(F[ids],return_inverse=True);tri=tri.reshape(-1,3)
 editable=np.isin(v,use)
 groups=np.argsort(-W[v],axis=1)[:,:4]
 w0=np.take_along_axis(W[v],groups,axis=1)
 mask=(w0>1e-7)&editable[:,None]
 assert np.allclose(w0.sum(1),1,atol=1e-6)
 sort=np.arange(len(v))
 allframes=np.concatenate([tracks[key] for key in rig['clips']]).astype('d')
 q=allframes[:,:,3:];rot=check.matrix(q/mag(q)[:,:,None])
 trs=allframes[:,:,:3]-np.einsum('tbij,bj->tbi',rot,P)
 def run(w,frames,margin=.185,iterations=74):
  # Positions and transported normals are functions of the 4 existing paint channels.
  rr=rot[frames];tr=trs[frames]
  co=np.einsum('tncij,nj->tnci',rr[:,groups],x[v])+tr[:,groups]
  base=np.einsum('tnci,nc->tni',co,w0)
  rr=rr.transpose(0,2,3,1).reshape(-1,len(P))
  def evalpose(w):
   y=np.einsum('tnci,nc->tni',co,w)
   a,b,c=y[:,tri].transpose(2,0,1,3)
   V=np.zeros_like(W[v]);np.put_along_axis(V,groups,w,1)
   face=V[tri].mean(1)
   surf=np.cross(b-a,c-a)
   n=np.einsum('tijf,fj->tfi',(rr@face.T).reshape(len(frames),3,3,len(tri)),u)
   val=np.einsum('tfi,tfi->tf',n,surf)/area
   return val,y,n,surf
  keep=w.copy();score=np.inf;low=1.
  for iteration in range(iterations):
   val,y,n,surf=evalpose(w)
   violation=np.maximum(0,margin-val.min(0))
   if iteration%3==0 or not violation.any() or iteration==iterations-1:
    qw=quant(w);qv,xyz,_,_=evalpose(qw)
    err=np.maximum(0,margin-qv.min(0))
    quality=np.sum((.01+err**1.3)*(err>0)*area)+np.sum((qv.min(0)<0)*area*2.)+.00005*np.sum((qw-w0)**2)
    if quality<score:keep=qw.copy();score=quality;low=qv.min()
   if not violation.any():break
   fi=np.flatnonzero(violation>0)
   fr=val[:,fi].argmin(0)
   N=n[fr,fi];vertices=tri[fi]
   X=y[fr[:,None],vertices]
   dXYZ=np.cross(np.roll(X,-1,axis=1)-np.roll(X,-2,axis=1),N[:,None,:])
   # d/dA ((B-A)x(C-A)) dot normal = (B-C) x normal
   G=np.einsum('fnci,fni->fnc',co[fr[:,None],vertices],dXYZ)
   rotN=rot[frames[fr,None,None],groups[vertices]]
   G+=np.einsum('fncij,fj,fi->fnc',rotN,u[fi],surf[fr,fi])/3
   G/=area[fi,None,None]
   ok=mask[vertices]
   for _ in range(2):
    grad=(G-((G*ok).sum(-1)/np.maximum(ok.sum(-1),1))[:,:,None])*ok
    ok=ok&((grad>0)|(w[vertices]>.00001))
   change=grad*(violation[fi]/(np.square(grad).sum((1,2))+.000001))[:,None,None]
   dw=np.zeros_like(w);np.add.at(dw,vertices,change)
   num=np.bincount(vertices.ravel(),minlength=len(w))
   dw/=np.maximum(1,num[:,None]**.62)
   w=w+np.clip(dw,-.033,.033)*.84
   w=norm(np.maximum(0,w))
   # Bound travel and the size of a local repaint throughout the take.
   disp=mag(np.einsum('tnci,nc->tni',co,w-w0)).max(0)/h
   t=np.maximum(1,np.maximum(disp/.031,np.abs(w-w0).sum(1)/.36))
   w=w0+(w-w0)/t[:,None]
  return keep
 # Include every detected fold and the key poses of every activity.
 frames=np.unique(np.r_[samples,np.arange(0,len(rot),63)])
 w=run(w0,frames)
 def observe(w,frames):
  weights=np.zeros_like(W[v]);np.put_along_axis(weights,groups,w,1)
  src=np.concatenate([(x[v,None,:]-P[None,:,:])*weights[:,:,None],weights[:,:,None]],-1).reshape(len(v),-1)
  face=weights[tri].mean(1)
  worst=np.full(len(tri),5.);at=np.zeros(len(tri),int)
  stretch=0.;offset=0.;tight=0.;minz=1e9
  S=np.concatenate([(x[v,None,:]-P[None,:,:])*(weights-W[v])[:,:,None],(weights-W[v])[:,:,None]],-1).reshape(len(v),-1)
  for b0 in range(0,len(frames),96):
   sl=frames[b0:b0+96]
   matrix=np.concatenate([rot[sl],allframes[sl,:,:3,None]],axis=3).transpose(0,2,1,3).reshape(-1,len(P)*4)
   y=(matrix@src.T).reshape(-1,3,len(v)).transpose(0,2,1)
   offset=max(offset,mag((matrix@S.T).reshape(-1,3,len(v)).transpose(0,2,1)).max()/h)
   minz=min(minz,y[:,editable,2].min()/h)
   a,b,c=y[:,tri].transpose(2,0,1,3)
   rm=rot[sl].transpose(0,2,3,1).reshape(-1,len(P))
   n=np.einsum('tijf,fj->tfi',(rm@face.T).reshape(len(sl),3,3,len(tri)),u)
   normed=np.cross(b-a,c-a)/area[None,:,None]
   cur=np.einsum('tfi,tfi->tf',n,normed)
   low=cur.min(0);at[low<worst]=sl[cur.argmin(0)[low<worst]];worst=np.minimum(low,worst)
   stretch=max(stretch,mag(normed).max())
  return worst,at,float(offset),float(stretch),float(minz)
 frames0=np.arange(len(rot))
 old=observe(w0,frames0)
 for r in range(3):
  result=observe(w,frames0)
  if result[0].min()>.06:break
  add=result[1][result[0]<.12]
  frames=np.unique(np.r_[frames,add]);new=run(w,frames,.14,42)
  test=observe(new,frames0)
  cost=lambda a:np.sum(area*(np.clip(.12-a[0],0,None)+(a[0]<0)*2.))
  if cost(test)<=cost(result):w=new
  else:break
 result=observe(w,frames0)
 assert result[4]>-.005 or result[4]>=old[4]-.00001
 W1=W.copy();W1[v[editable]]=0.
 new=np.zeros_like(W[v]);np.put_along_axis(new,groups,w,1)
 W1[v[editable]]=new[editable]
 changed=np.flatnonzero(np.abs(W1-W).sum(1)>1.e-7)
 assert np.allclose(W1.sum(1),1) and (W1>=0).all() and (W1>0).sum(1).max()<=4
 # Diagnostics for the changed neighbourhood, including the worst projected area.
 detail=dict(key=k,vertices=len(changed),tested=int(len(ids)),before=int((old[0]<0).sum()),after=int((result[0]<0).sum()),max_change_height=result[2],worst_area_before=old[3],worst_area_after=result[3],min_z=result[4],unresolved=ids[result[0]<0].tolist())
 print(k,detail,flush=True)
 (out/'fit.json').write_text(json.dumps(detail,indent=2))
 np.savez(out/'correction.npz',rows=changed,original=W[changed],updated=W1[changed])
 np.savez(out/'poses.npz',weights=W1,**tracks)
def validate(k):
 out=Q/k
 with np.load(out/'poses.npz') as z,np.load(out/'skin.npz') as mesh:
  g=json.load(open(out/'rig.json'))
  r=check.check(k,g,z,mesh,1)
  (out/'scan.json').write_text(json.dumps(r,indent=1))
  check.summary(r)
if __name__=='__main__':
 for k in sys.argv[1:]:
  try:
   fit(k);validate(k)
  except Exception:
   import traceback
   traceback.print_exc()
