import numpy as np
from solve import apply,between,mag,arc,unit,col,qmul
import check

def densify(p,g,x):
 P=np.array(list(g['P'].values()));names=list(g['P']);I=names.index
 W=p['weights']
 def interp(y,m):
  z=y[:-1,None]+np.diff(y,axis=0)[:,None]*np.linspace(0.,1.,m+1)[:-1].reshape(1,m,*([1]*(y.ndim-1)))
  return np.concatenate([z.reshape(-1,*y.shape[1:]),y[-1:]])
 def split(name,m):
  a=p[name].astype('d');b=interp(a,m);b[:,:,3:]=unit(b[:,:,3:])
  err=0
  for leg in ['bl','br']:
   i,j,h,f,t=map(I,[s+leg for s in ['leg_','lower_',('Wrist_' if leg[0]=='f' else 'Hock_'),'foot_','Toe_']])
   A,B,H,F,T=[b[:,z,:3].copy() for z in [i,j,h,f,t]]
   # Interpolate in support space and keep the toe at its socket.
   toe=apply(b[:,f,3:],P[t]-P[f])
   vi=np.where((W[:,f]+W[:,t]>.99999)&(x[:,2]<.155))[0]
   def floor(q1,q2):
    r=check.matrix(q1);u=check.matrix(q2)
    base=(r[:,2]@(x[vi]-P[f]).T)*W[vi,f]
    tip=((u[:,2]@(x[vi]-P[t]).T)+(r[:,2]@(P[t]-P[f]))[:,None])*W[vi,t]
    return (base+tip).min(1)
   base=floor(b[:,f,3:],b[:,t,3:])
   desired=interp(a[:,f,2]+base[::m],m)
   F[:,2]=desired-base
   l1,l2,l3=[mag(P[v]-P[u]) for u,v in [(i,j),(j,h),(h,f)]]
   L=interp(mag(a[:,f,:3]-a[:,j,:3]),m)
   L=np.clip(L,mag(F-A)-l1+.00001,l2+l3-.00001)
   B=arc(A,F,l1,L,B-A)
   H=arc(B,F,l2,l3,H-B)
   for a0,ns,goal in [(i,j,B-A),(j,h,H-B),(h,f,F-H)]:
    v=apply(b[:,a0,3:],P[ns]-P[a0])
    b[:,a0,3:]=qmul(between(v,goal),b[:,a0,3:])
    err=max(err,abs(mag(goal)-mag(P[ns]-P[a0])).max())
   b[:,j,:3]=B;b[:,h,:3]=H;b[:,f,:3]=F;b[:,t,:3]=F+toe
   for helper,u,v in [('Carpal_',j,h),('KneePad_',i,j)]:
    c=I(helper+leg)
    mid=(b[:,u,:3]+apply(b[:,u,3:],P[c]-P[u])+b[:,v,:3]+apply(b[:,v,3:],P[c]-P[v]))*.5
    b[:,c,:3]=mid
  b[::m]=a
  assert np.isfinite(b).all() and err<.0001,(name,err)
  p[name]=b.astype('f')
  if 'blink_'+name in p:p['blink_'+name]=interp(p['blink_'+name],m).astype('f')
 for name,m in {'Guard':4,'LieCurl':4,'Drowsy':2,'Watch':2,'Groom':2,'Scratch':2,'Eat':2,'Drink':2,'Sip':2,'Chew':2,'Yawn':2,'Habit':2,'Sniff':2,'Rest':2,'idle':2,'win':5,'Battle':4,'Alert':4,'Shake':4,'Stretch':4,'Stop':4,'Wake':4,'Lie':4,'Rise':4,'Run':8,'Sprint':8,'Trot':8,'walk':4,'Reverse':4,'Accel':8,'Brake':8,'Jump':4,'Land':4,'Heavy':4,'hit':4,'RecoilR':4,'Turn':3,'Left':3,'Right':3,'Sharp':3,'Knockout':4,'die':4,'flare':4,'sunfall':4,'pounce':4,'attack':4,'Claw':4,'magic':4}.items():
  split(name,m)
 
 return p
