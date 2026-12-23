"""Rear pastern support for unusually long, uninterrupted hock faces.
Apply once, after pose-driven smoothing, before saving the final weights.
"""
from pathlib import Path
import numpy as np
import skin
D=Path(__file__).resolve().parent
settings={
 'jackal_ocean':(.57,.31,.84),
 'jackal_dino':(.585,0.,.73),
 'lion_ocean':(.16,.26,.56),
}
def refine(k,P,W):
 if k not in settings:return W
 factor,bias,mask=settings[k]
 d=D/k
 v=np.load(d/'orig.npz')['x']
 names=list(P)
 h=P['leg_bl'][2];z=v[:,2]/h
 W=W.copy()
 for foot in ('bl','br'):
  idx=[names.index(j+foot) for j in ('Blade_','leg_','lower_','Hock_','foot_','Toe_')]
  own=W[:,idx].sum(1)
  affect=(own>.44)&(z<mask)&(z>.173)
  amount=factor*skin.ease(z,mask,mask-.12)*skin.ease(z,.16,.26)
  W[affect]*=1.-amount[affect,None]
  W[affect,idx[4]]+=amount[affect]*(1.-bias)
  W[affect,idx[1]]+=amount[affect]*bias
 ids=np.argpartition(-W,3,axis=1)[:,:4]
 v0=np.take_along_axis(W,ids,axis=1);v0=np.rint(v0*255/v0.sum(1)[:,None])
 v0[np.arange(len(v0)),v0.argmax(1)]+=255-v0.sum(1)
 W.fill(0.)
 np.put_along_axis(W,ids,v0/255,axis=1)
 return W

