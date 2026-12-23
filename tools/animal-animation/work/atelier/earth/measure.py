from pathlib import Path
import os
os.environ['OPENBLAS_NUM_THREADS']='1'
import sys, json, time, math, numpy as np
sys.path.insert(0,str(Path('work/atelier').resolve()))
sys.path.append(str(Path('work/atlas').resolve()))
import skin,daily,gait,combat,books,anatomy
D=Path('work/atelier').resolve()
def vec(x,y,z):return np.stack(np.broadcast_arrays(x,y,z),axis=-1)
def col(x):return np.asarray(x)[...,None]
def dot(a,b):return np.sum(a*b,axis=-1)
def mag(a):return np.maximum(np.sqrt(dot(a,a)),1e-10)
def unit(a):return a/col(mag(a))
def cross(a,b):return np.cross(a,b)
def smooth(x):
 x=np.clip(x,0,1)
 return x*x*(3-2*x)
def qmul(a,b):
 a0,a1=a[...,:1],a[...,1:];b0,b1=b[...,:1],b[...,1:]
 return np.concatenate((a0*b0-col(dot(a1,b1)),a0*b1+b0*a1+cross(a1,b1)),axis=-1)
def rot(p=0,r=0,y=0):
 # Positive pitch lifts the nose (-Y). Positive yaw turns toward +X.
 p,r,y=np.broadcast_arrays(np.deg2rad(-p)*.5,np.deg2rad(r)*.5,np.deg2rad(y)*.5)
 x,u,z=np.sin(p),np.sin(r),np.sin(y);a,b,c=np.cos(p),np.cos(r),np.cos(y)
 return np.stack((a*b*c+x*u*z,x*b*c-a*u*z,a*u*c+x*b*z,a*b*z-x*u*c),axis=-1)
def apply(q,v):
 w,x=q[...,:1],q[...,1:]
 a=cross(x,v)
 return v+2*(w*a+cross(x,a))
def between(a,b):
 a=unit(a);b=unit(b)
 return unit(np.concatenate((col(1+dot(a,b)),cross(a,b)),axis=-1))
def mix(a,b,t):return a+(b-a)*col(t)
def arc(a,b,l,m,pole):
 d=mag(b-a)
 n=(b-a)/col(d)
 along=(d*d+l*l-m*m)/(2*d)
 p=unit(pole-n*col(dot(n,pole)))
 return a+n*col(along)+p*col(np.sqrt(np.maximum(0,l*l-along*along)))
def zrow(q):
 w,x,y,z=q.T
 return vec(2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y))
def curve(T,points):
 if len(points)<2:return np.full_like(T,points[0][1])
 t,y=np.array(points,dtype=float).T;h=np.diff(t);s=np.diff(y)/np.maximum(h,1e-9)
 m=np.zeros_like(y);j=np.where(s[:-1]*s[1:]>0)[0]
 c1=h[j]+2*h[j+1];c2=2*h[j]+h[j+1]
 m[j+1]=(c1+c2)/(c1/s[j]+c2/s[j+1])
 m[0]=s[0] if h[0]<.049 else 0;m[-1]=s[-1] if h[-1]<.049 else 0
 i=np.searchsorted(t,T,side='right').clip(1,len(t)-1)-1
 u=((T-t[i])/np.maximum(h[i],1e-9)).clip(0,1)
 return y[i]+(y[i+1]-y[i])*smooth(u)+h[i]*u*(1-u)*((1-u)*m[i]-u*m[i+1])
def solve(k):
 start=time.time();folder=D/k
 P,par,W=skin.fit(k) if k!='hydra' else anatomy.hydra_fit()
 names=list(P);I=names.index
 if k.startswith('flamingo') and (D/'bird.py').exists():
  import bird
  P,par,W=bird.refine(k,P,par,W)
 if (D/'eyes.py').exists():
  import eyes
  W=eyes.adjust(k,P,W)
 v=np.load(folder/'orig.npz')['x']
 sp=k.split('_')[0];bird=sp=='flamingo';kat=sp=='meerkat';ele=sp=='elephant';shell=sp=='tortoise';high=sp in ('giraffe','hydra')
 anatomy.fit(k,P,par)
 if k=='hydra':
  import wyrm
  book,clips=wyrm.score(P)
 else:
  book=books.get(k)
  clips=gait.build(k,sp,book,P)|daily.build(k,sp,book)|combat.build(k,sp,book)
  if '--draft' not in sys.argv:
   import stride,acting,fighting
   for lib in (stride,acting,fighting):lib.direct(k,clips)
 assert len(clips)==50
 line={};slices={};now=0
 for key,(duration,tracks,label) in clips.items():
  n=round(duration*24)+1
  slices[key]=slice(now,now+n);now+=n
 zero=np.zeros(now)
 nt=np.zeros(now)
 for key,(duration,tracks,label) in clips.items():
  seg=slices[key];ts=np.linspace(0,duration,seg.stop-seg.start)
  nt[seg]=ts
  for n,points in tracks.items():
   if n not in line:line[n]=zero.copy()
   if points:line[n][seg]=curve(ts,points)

 for key in sys.argv[1:]:
  print(key)
  s=slices[key]
  for ch in ['U','L','pitch','yaw','roll','neck','nod','look','bend','chestU','hipU','flU','flr','flF','frF','blF','blU','blr','jaw','tail','blink']:
   if ch not in line or not abs(line[ch][s]).max():continue
   p=line[ch][s];print(ch,*np.round(np.interp(np.linspace(0,1,11),np.linspace(0,1,len(p)),p),3))
solve('rhino_earth')