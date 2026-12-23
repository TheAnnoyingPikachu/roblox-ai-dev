"""Palmate feet, folded flight feathers and plume-safe head binds."""
from pathlib import Path
import numpy as np
from skin import components,bounds,ease
D=Path(__file__).resolve().parent

def refine(k,P,par,W):
 if not k.startswith('flamingo'):return P,par,W
 with np.load(D/k/'orig.npz') as data:
  v=data['x'];a=data['a']
 W=W.copy();names=list(P);I=names.index
 h=P['leg_bl'][2];xc=P['body'][0]
 edges=np.stack((a.ravel(),a[:,[1,2,0]].ravel()),axis=1)
 c=components(edges,len(v))
 v=(v-[xc,0,0])/h
 lo,hi=bounds(v,c)
 # Keep the thin bevels of the feathers on the same side of the boundary.
 dist=np.linalg.norm(v[edges[:,0]]-v[edges[:,1]],axis=1)
 sm=components(edges[dist<.018],len(v))
 a,b=bounds(v,sm)
 x,y,z=np.where(((b-a).max(1)<.079)[:,None],.5*(a+b),v).T
 R=abs(x)
 def assign(mask,mix):
  W[mask]=0
  for n,amt in mix.items():W[mask,I(n)]=np.broadcast_to(amt,(len(W),))[mask]
 # Columnar ankle supports and separate knee caps. Isolated foot plates
 # follow one side even where a long toe reaches across the sagittal plane.
 pelvis=P['leg_bl'][1]/h
 side=(lo[:,0]+hi[:,0])*.5
 leg=(hi[:,2]<1.41)&(lo[:,2]<.93)&(abs(side)<.31)&(hi[:,0]-lo[:,0]<.6)&(lo[:,1]<pelvis+.19)&(hi[:,1]<pelvis+.42)&(hi[:,1]-lo[:,1]<.96)
 if k=='flamingo_dino':leg=(z<.94)&(R<.274)&(abs(y-pelvis)<.42)
 else:side=np.where(abs(side)>.017,side,x)
 if k=='flamingo_dino':side=x;leg[:]=False
 for d,sign in [('bl',1),('br',-1)]:
  mask=leg&(side*sign>0)
  # Tie feather cuffs to the lower shank. Webbing starts slightly
  # forward of the heel and rotates with the toes as a single plate.
  lift=P['foot_'+d][2]/h
  pad=ease(z,lift+.135,lift+.023)
  toe=ease(P['foot_'+d][1]/h-y,.03,.33)*.67
  if k=='flamingo_frost':pad=ease(z,.33,.235)
  collar=ease(z,.48,.285)
  top=ease(z,.40,.65)
  root=ease(z,.78,1.12)
  assign(mask,{'foot_'+d:pad*(1-toe),'Toe_'+d:pad*toe,
               'Hock_'+d:(1-pad)*collar,'lower_'+d:(1-pad)*(1-collar)*(1-top),
               'leg_'+d:top*(1-root),'Blade_'+d:top*root})
 # Wings and trailing mantle occupy the same height as the knees and
 # breast. Separate their attachment along the rear edge of the scapula.
 front=P['neck1'][1]/h
 fan=(lo[:,1]>.38) if k=='flamingo_peacock' else np.zeros(len(v),bool)
 if k=='flamingo_frost':fan|=(hi[:,1]>.95)&(lo[:,2]<.35)
 if k=='flamingo_phoenix':fan|=(lo[:,1]>.47)&(hi[:,2]>1.82)
 if k=='flamingo_thunderbird':fan|=(lo[:,1]>.46)&(hi[:,2]<1.55)
 if k=='flamingo':fan|=(lo[:,1]>.17)&(hi[:,1]>.8)
 crest=(lo[:,2]>1.94)&(lo[:,1]<-.31)&(hi[:,1]<.35)
 fan&=~crest
 # Single layered train. Distal quills follow a little later.
 lag=ease(y,pelvis+.22,pelvis+.94)
 assign(fan,{'tail':.76-.29*lag,'tail2':.24+.11*lag,'tail3':.18*lag})
 # Neutral shoulder strip separates the neck from the root of the wing.
 # Outer feathers are driven as a coherent group, even on the large
 # Thunderbird where the lowest quills almost touch the floor.
 spread=ease(R,.072,.42)
 rear=ease(y,pelvis+.02,pelvis+.77)
 if k=='flamingo_peacock':rear=ease(y,.04,.58)
 if k=='flamingo_thunderbird':rear=ease(y,.22,.62)
 if k=='flamingo_phoenix':rear=ease(y,-.02,.58)
 if k=='flamingo':rear=ease(y,.22,.76)
 wsum=W[:,[I(j) for j in ('neck1','neck2','neck3','head','Jaw')]].sum(1)
 level=ease(z,.51,.99)*ease(z,2.04,1.44)
 if k=='flamingo_thunderbird':
  level=ease(z,2.05,1.58)*ease(z,.12,.32)
  rear*=1-ease(R,.31,.46)
 armweight=.56*spread*level*(1.-rear)*ease(y,front-.13,front+.23)
 armweight[armweight<.025]=0
 zone=~(leg|crest)&((z>.87)|((R>.365)&(z>.31))|(y>pelvis+.46))&(wsum<.30)
 zone&=~(fan&(y>pelvis+.86))
 for sig,arm in ((1,'leg_fl'),(-1,'leg_fr')):
  mask=zone&((x>=0) if sig==1 else (x<0))
  assign(mask,{arm:armweight,'spine':1-armweight-rear,'tail':rear*(.76-.29*lag),'tail2':rear*(.24+.11*lag),'tail3':rear*(.18*lag)})
 # Whole skull and its tall crest must stay together. Beak and eyelids
 # retain the facial weights from the fitted bind.
 assign(crest,{'head':.87,'Crest':.13})
 head=(z>1.94)&(y<.22)&~fan&(W[:,I('head')]>.18)
 skull=W[:,[I(j) for j in ('tail','tail2','tail3','tail4','leg_fl','leg_fr')]].sum(1)
 assign(head&(skull>.08),{'head':1.})
 idx=np.argpartition(-W,3,axis=1)[:,:4]
 vals=np.maximum(np.take_along_axis(W,idx,axis=1),0.)
 vals=np.rint(255.*vals/vals.sum(1,keepdims=True))
 vals[np.arange(len(v)),vals.argmax(1)]+=255.-vals.sum(1)
 W.fill(0.);np.put_along_axis(W,idx,vals/255.,axis=1)
 assert np.all(np.isfinite(W)) and np.max(abs(W.sum(1)-1))<1.e-6
 return P,par,W

