"""Last support pass for long narrow faces at the ankle. Apply once, after pastern and any paint overrides, before final floor solve."""
from pathlib import Path
import numpy as np
from skin import ease
settings={
 'jackal_dino':(('fr',),.18,.34,.64,1),
 'jackal_ocean':(('bl','br'),.18,.34,.62,2),
 'flamingo_dino':(('br',),.355,.57,.751,2),
}
def refine(k,P,W):
 if k not in settings:return W
 D=Path(__file__).resolve().parent
 if D.name=='deep_lab':D=D.parent
 with np.load(D/k/'orig.npz') as orig:z=orig['x'].astype('f')[:,2]/float(P['leg_bl'][2])
 legs,factor,bias,top,j=settings[k]
 W=W.copy()
 names=list(P)
 for leg in legs:
  ix=[names.index(n+leg) for n in ('Blade_','leg_','lower_','Wrist_' if leg[0]=='f' else 'Hock_','foot_','Toe_')]
  rows=np.flatnonzero((W[:,ix].sum(1)>.34)&(z>.17)&(z<top))
  blend=factor*ease(z[rows],top,top-.106)*ease(z[rows],.163,.251)
  q=W[rows].astype('f')
  q*=1-blend[:,None]
  q[:,ix[4]]+=blend*(1.-bias)
  q[:,ix[j]]+=blend*bias
  ids=np.argpartition(-q,3,axis=1)[:,:4]
  v=np.take_along_axis(q,ids,axis=1)
  v=np.rint(v*255/v.sum(1)[:,None])
  v[np.arange(len(v)),v.argmax(1)]+=255-v.sum(1)
  q.fill(0)
  np.put_along_axis(q,ids,v/255.,axis=1)
  W[rows]=q
 if k=='jackal_ocean':
  # Hold the inner seam of the fin-ear closer to the neck, keeping
  # separately painted outer ear tips and roots unchanged.
  with np.load(D/k/'orig.npz') as orig:y=orig['x'].astype('f')[:,1]/float(P['leg_bl'][2])
  stiff=.74*ease(z,1.76,2.06)*ease(y,-.82,-.99)
  neck=names.index('neck1')
  for name in ['EarL','EarR']:
   ear=names.index(name)
   ids=np.flatnonzero((stiff>0)&(W[:,ear]>.01)&(W[:,neck]>.035))
   move=np.minimum(W[ids,ear],np.rint(255*stiff[ids]*W[ids,ear])/255.)
   W[ids,ear]-=move
   W[ids,neck]+=move
 return W

