from audit import *
def profile(x,w,n,pz=.92,wp=.6,hin=.35):
 t=w.copy()
 a,b,z=x.T;I=n.index
 def smooth(x):
  x=x.clip(0,1); return x*x*(3-2*x)
 def s(a,b): return smooth((z-a)/(b-a))
 for k,d in zip([1,-1],['bl','br']):
  ix=(k*a>0)&((z<.81)|((z<1.42)&(b<-.19)))&(z>.174)
  # Weight the pads as a unit, blending the toe's flexion over their leading edges.
  foot=1.-s(.235,.56)
  mix=s(.218,.50)
  shin=s(.268,.64)
  roll=s(.385,.89)
  calf=1.-roll
  hip=s(pz-wp*.5,pz+wp*.5)
  # Belly and tail-root cannot be dragged by the legs.
  belly=s(.76,1.04)*smooth((.38-k*a)/.18)
  hip=1.-(1.-hip)*(1-belly)
  sh=(1-foot)*calf*(1-hip)
  thigh=(1-foot)*(1-calf)*(1-hip)
  f=(1-hip)*foot
  toe=smooth((-b-.666)/.296)*.90
  t[ix]=0
  for name,pts in [('body',hip),('leg_'+d,thigh),('lower_'+d,sh*shin),('Hock_'+d,sh*(1-shin)),('foot_'+d,f*(1.-toe)),('Toe_'+d,f*toe)]:
   t[ix,I(name)]=pts[ix]
  m=s(.174,.3)
  t[ix]=w[ix]*(1-m[ix,None])+t[ix]*m[ix,None]
  m=s(1.08,1.42)
  t[ix]=w[ix]*m[ix,None]+t[ix]*(1.-m[ix,None])
 top=np.argsort(-t,axis=1)[:,4:];np.put_along_axis(t,top,0.,axis=1)
 return quant(t/t.sum(1,keepdims=True))
if __name__=='__main__':
 W=profile(X,W,names)
 res=val(F,X,W,Z,True)
 np.savez(K/'raw.npz',weights=W,**dict(zip('f p ti E widths sh si ex ei'.split(),res)))
