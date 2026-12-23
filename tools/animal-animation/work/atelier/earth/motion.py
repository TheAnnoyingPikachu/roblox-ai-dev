from pathlib import Path
import os
os.environ['OPENBLAS_NUM_THREADS']='1'
import sys, json, time, math, numpy as np
sys.path.insert(0,str(Path('work/atelier').resolve()))
sys.path.append(str(Path('work/atlas').resolve()))
import skin,daily,gait,combat,books,anatomy
D=Path('work/atelier').resolve()
from source import prep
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
 start=time.time();folder=prep('motion')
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
 if k in ['cheetah_lightning','lion_shadow','cheetah','lion','elephant_war','lion_sahara']:
  for leg in ['fl','fr']:
   for chan in ['U','r','F']:
    for take in (['Groom'] if k=='lion' else ['RecoilR'] if k=='elephant_war' else ['Sprint','Brake'] if k=='lion_sahara' else ['attack','Claw']):
     if leg+chan in line and (k!='lion_sahara' or chan!='F'):line[leg+chan][slices[take]]*=.65 if k=='cheetah' else .77
 if bird:
  for foot in ['bl','br']:
   for key in ['Lie','Sleep','Wake','LieCurl','SleepCurl','Rise','Rest']:
    for part in ['U','r']:line[foot+part][slices[key]]*=.676
 if shell:
  for key in ['flF','frF','flU','frU','flr','frr']:line[key][slices['Stretch']]*=.78
 # Limit wrist closure and retain hip clearance in low poses.
 if k in ('cheetah','cheetah_thunder','lion_shadow'):
  takes=['magic','Heavy','pounce','flare','sunfall']
  if k=='cheetah_thunder':takes+=['Sprint','Brake']
  for leg in ('fl','fr'):
   for ch in ('U','r'):
    for t in takes:line[leg+ch][slices[t]]*=.73 if k=='lion_shadow' else .51
 if k=='cheetah':
  for ch in ('U','hipU'):
   for t in ('Lie','LieCurl','Wake','Rise','Sleep','SleepCurl','Rest'):line[ch][slices[t]]*=.78
 if k=='cheetah_dino':
  for t in ('Lie','Sleep','Wake','LieCurl','SleepCurl','Rise'):
   sl=slices[t]
   line['hipU'][sl]=(line['hipU'][sl]-.31*line['U'][sl])*.78
   for foot in ('bl','br'):
    for ch,factor in zip('FUrL',(.97,.68,.68,.85)):line[foot+ch][sl]*=factor
 # Keep contact markers fixed while limiting carpal flex on high hits.
 strength={'giraffe':.57,'giraffe_amber':.75,'giraffe_acacia':.58,'giraffe_diamond':.67,
           'rhino_sahara':.77,'rhino_earth':.78,'lion':.68,'cheetah_thunder':.79,'flamingo_thunderbird':.78}
 if k in strength:
  take={'giraffe':'Heavy','lion':'pounce','rhino':'sunfall','cheetah':'attack','flamingo':'Heavy'}[sp]
  for d in (['bl','br'] if bird else ['fl','fr']):
   for ch in ('U','r'):
    line[d+ch][slices[take]]*=strength[k]
 if k=='lion_sahara':
  for t in ('Lie','LieCurl','Sleep','SleepCurl','Rise','Wake','Rest'):
   for ch in ('U','chestU'):line[ch][slices[t]]*=.92
 if high and k!='hydra':
  for name in ('Lie','LieCurl','Sleep','SleepCurl','Rise','Wake','Rest'):
   for ch in ('hipU','U','chestU'):line[ch][slices[name]]*=.90
 if k in ('tortoise_mesa','tortoise_gemshell','tortoise'):
  for ch in ('flU','frU','flr','frr'):line[ch][slices['Stretch']]*=.74
 import direction
 direction.perform(line,slices,curve)
 def g(n,delay=0):
  x=line.get(n,zero)
  if not delay or n not in line:return x
  a=np.empty_like(x)
  for key,seg in slices.items():
   t=nt[seg]
   if key in ('idle','Sleep','SleepCurl','walk','Run','Trot','Sprint','Reverse'):
    t=t-delay*smooth(t/.26)*smooth((t[-1]-t)/.26)
   else:t=t-delay*smooth(t/.22)*smooth((t[-1]-t)/.22)
   a[seg]=np.interp(t,nt[seg],x[seg])
  return a
 h=float((P['leg_bl'][2]+P['leg_br'][2])/2)
 span=np.ptp(v,axis=0);base=(v.max(axis=0)+v.min(axis=0))*.5
 pos={};ang={}
 def setbone(n,p,q):
  pos[n]=p;ang[n]=q
 def follow(n,q=None,offset=0,scale=1):
  p=par[n]
  setbone(n,pos[p]+apply(ang[p],(P[n]-P[p])*col(scale))+offset,ang[p] if q is None else qmul(ang[p],q))
 def delta(prefix=''):
  return vec(g(prefix+'L'),-g(prefix+'F'),g(prefix+'U'))*h
 world=rot(0,0,g('turn'));shift=vec(g('strafe'),-g('travel'),g('lift'))*h
 setbone('root',zero[:,None]+P['root'],rot(zero))
 trunk=rot(g('pitch'),g('roll'),g('yaw'))
 pivot=P['spine']
 a=delta()
 if shell:a[:,2]*=.65
 if high:a[:,2]*=.91
 if bird:a[:,2]*=.83
 for s,n in [('hip','body'),('chest','chest')]:
  elevate=(.009 if s=='chest' else .003)*g('breath')
  q=qmul(trunk,rot(g('arch')*(.44 if s=='chest' else -.4),g(s+'Tilt'),g(s+'Swing')))
  setbone(n,pivot+apply(trunk,P[n]-pivot)+a+delta(s)+vec(zero,zero,h*elevate),q)
 setbone('spine',pivot+a+.43*(delta('hip')+delta('chest'))+vec(zero,zero,h*(.007*g('breath')+.003*g('arch'))),trunk)
 for side,sign in [('L',1),('R',-1)]:
  follow('Rib'+side,offset=vec(sign*g('breath')*h*(.003 if shell else .013),0,zero))
 # Rig-specific head lift, balanced over the forward shoulder. Keep the skull rigid.
 target=g('drink')
 neck=g('neck')-target*({'hydra':47,'giraffe':38,'flamingo':44,'meerkat':10,'tortoise':7,'elephant':1}.get(sp,9))
 nod=g('nod')-target*(6 if not ele else 0)
 necknames=['neck1']+(['neck2','neck3'] if bird or high else [])
 for i,n in enumerate(necknames):
  if bird:q=rot(neck*[.51,.29,.2][i],g('tilt')*.065,g('bend')/3)
  elif high:q=rot(neck*[.57,.3,.13][i],g('tilt')*.05,g('bend')/3)
  else:q=rot(neck,g('tilt')*.08,g('bend'))
  follow(n,q,scale=1-.24*g('retract'))
 follow('head',rot(nod+target*(19 if high or bird else 0),g('tilt')*.9,g('look')),scale=1-.27*g('retract'))
 follow('Jaw',rot(-g('jaw')*.83))
 follow('Crest',rot(g('crest')*.72,g('crest',.044)*.22,zero))
 for s,sig in [('L',1),('R',-1)]:
  e=g('ear'+s)
  if ele:follow('ear_'+s.lower(),rot(e*.39,0,e*sig*.73))
  follow('Ear'+s,rot(e*.46,e*sig*.35,e*sig*.63))
  if bird:follow('leg_f'+s.lower(),rot(-g('flap'+s)*.35,-sig*g('flap'+s),sig*g('flap'+s)*.22))
  if kat:
   reach=g('reach'+s)
   follow('leg_f'+s.lower(),rot(reach*.71,sig*reach*.12,0))
   follow('Forearm'+s,rot(reach*.36,sig*reach*.04,0))
 if ele:
  for i in range(4):
   follow('trunk'+str(i+1),rot(-g('trunk',.035*i)*[.22,.31,.42,.53][i],-g('sway',.044*i)*.31,0))
 for i,n in enumerate(['tail','tail2','tail3','tail4']):
  follow(n,rot(-g('wag',.039*i)*(.42 if i==0 else .25),-g('tail',.04*i)*.24,-g('tail',.04*i)*.27))
 if k=='hydra':
  wyrm.spines(g,follow,rot)
 # Composite transforms for independently tracked feet.
 legs=('bl','br') if bird or kat else ('fl','fr','bl','br')
 def solvelegs():
  for d in legs:
   front=d[0]=='f';sig=1 if d[1]=='l' else -1
   blade,up,low,hinge,paw,toe=[s+d for s in ('Blade_','leg_','lower_','Wrist_' if front else 'Hock_','foot_','Toe_')]
   A,B,J,F=[P[n] for n in (up,low,hinge,paw)]
   a=pos[par[blade]]+apply(ang[par[blade]],A-P[par[blade]])+vec(0,-g(d+'s')*h,zero)
   f=F+delta(d)
   fq=rot(g(d+'r'),0,g(d+'y'));tq=qmul(fq,rot(-g(d+'r')*.14))
   t0=P[toe]-F
   samples=W[:,I(paw)]+W[:,I(toe)]>.64
   if samples.sum()<4:samples=W[:,I(paw)]+W[:,I(toe)]>.25
   pts=v[samples]-F;tw=W[samples,I(toe),None];dp=tw*(pts-t0)
   rz=zrow(fq);tz=zrow(tq)
   zmin=np.full(now,1000.)
   for j in range(0,len(pts),120):
    sl=slice(j,j+120)
    zmin=np.minimum(zmin,(rz@(pts[sl]-dp[sl]).T+tz@dp[sl].T).min(1))
   f[:,2]=np.maximum(g(d+'U'),0)*h-zmin
   l1,l2,l3=mag(A-B),mag(B-J),mag(J-F)
   compression=smooth((mag(F-A)-mag(f-a))/(h*.36))
   shorten=0. if bird else (.012 if shell else .025)
   L=np.maximum(mag(B-F)-h*shorten*compression,mag(f-a)-l1+.002*h)
   L=np.minimum(L,l2+l3-.0008*h)
   ext=mag(f-a)-l1-L+(.024 if kat else .002)*h
   a+=unit(f-a)*col(.5*(ext+np.sqrt(ext**2+((.091 if kat else .005)*h)**2)))
   axis=unit(F-A)
   pole=B-A-dot(B-A,axis)*axis
   if mag(pole)<.01*h:pole=np.array([0.,0.,0.])
   prefer=np.array([sig*(.48 if shell else .115),1. if front or bird else -1.,0.])
   pole=unit(unit(pole)*.24+prefer)
   knee=arc(a,f,l1,L,apply(between(F-A,f-a),pole))
   axis=unit(F-B)
   pole=J-B-dot(J-B,axis)*axis
   if mag(pole)<.003*h:pole=np.array([sig*.06,1 if not front else -1,0])
   wrist=arc(knee,f,l2,l3,apply(between(F-B,f-knee),pole))
   setbone(blade,a+apply(ang[par[blade]],P[blade]-A),ang[par[blade]])
   for name,start0,end0,p0,p1 in [(up,A,B,a,knee),(low,B,J,knee,wrist),(hinge,J,F,wrist,f)]:
    setbone(name,p0,between(end0-start0,p1-p0))
   setbone(paw,f,fq);setbone(toe,f+apply(fq,t0),tq)
 
 solvelegs()
 # Floor probes use the actual weighted surface. In particular, keep low tails above the hind feet.
 def floor(ids,selected):
  idx=np.flatnonzero(selected);p=v[idx];w=W[idx]
  basis=[];factors=[]
  for n in ids:
   colw=w[:,I(n)]
   if not np.any(colw):continue
   basis.extend([pos[n][:,2],*zrow(ang[n]).T])
   factors.extend([colw,*((p-P[n])*colw[:,None]).T])
  if not basis:return zero+100
  mat=np.array(basis,dtype='f').T;vert=np.array(factors,dtype='f')
  low=np.full(now,np.inf)
  for j in range(0,len(p),256):low=np.minimum(low,(mat@vert[:,j:j+256]).min(1))
  return low
 for group in [[n for n in names if n.startswith('tail')],[n for n in names if n.startswith(('trunk','neck','head','Jaw','Ear','Crest','ear_','rneck','lneck','rJaw','lJaw','rhead','lhead'))]]:
  vi=W[:,[I(n) for n in group]].sum(axis=1)>.75
  bottom=floor(names,vi)
  clearance=.013*h
  off=clearance-bottom
  move=.5*(off+np.sqrt(off**2+(.009*h)**2))
  for n in group:
   pos[n]=pos[n].copy()
   pos[n][:,2]+=move
 A=np.stack([np.concatenate([pos[n],ang[n]],axis=1) for n in names],axis=1)
 output={key:A[s].astype('f') for key,s in slices.items()}
 if '--smooth' in sys.argv:
  import smooth as refine
  W=refine.apply(k,P,W,output)
  if (D/'eyes.py').exists():W=eyes.adjust(k,P,W)
  import pastern
  W=pastern.refine(k,P,W)
  if (folder/'paint.npz').exists():W=np.load(folder/'paint.npz')['weights'].copy()
  if k=='cheetah_dino':
   with np.load(D/'carno.npz') as support:W[support['rows']]=support['weights']
  import support as brace
  W=brace.refine(k,P,W)
 # Evaluate the complete deformed surface in flexion, including bevels above the ankle.
 # Only correct the body height, then solve the three-link legs again to keep feet fixed.
 check=zero.copy()
 under=v[:,2]<h*1.04
 under&=W[:,[I(n) for n in names if n.startswith(('foot_','Toe_'))]].sum(1)<.96
 zbound=floor(names,under)
 for repeat in range(8 if k in ("lion_sahara","hydra") else 4):
  if zbound.min()>-h*.0003:break
  adjust=np.clip(-zbound*1.46+.0028*h,0,.044*h)
  adjust[zbound>-.00015*h]=0
  for key,s in slices.items():
   p=adjust[s].copy()
   for delay in range(1,6):
    ease=(1-delay/6)**1.4
    p[delay:]=np.maximum(p[delay:],adjust[s][:-delay]*ease)
    p[:-delay]=np.maximum(p[:-delay],adjust[s][delay:]*ease)
   adjust[s]=np.convolve(np.pad(p,(2,2),mode='edge'),[.0625,.25,.375,.25,.0625],mode='valid')
  for first,last in [('Lie','Sleep'),('Sleep','Wake'),('LieCurl','SleepCurl'),('SleepCurl','Rise'),('Accel','Run'),('Sprint','Brake'),('Brake','Stop'),('Jump','Land')]:
   l,r=adjust[slices[first]],adjust[slices[last]]
   l[-1]=r[0]=max(l[-1],r[0])
  for key in ['idle','walk','Run','Sprint','Trot','Reverse','Sleep','SleepCurl']:
   f=adjust[slices[key]]
   f[-1]=f[0]=max(f[-1],f[0])
  for n in names:
   if n=='root' or n.startswith(('foot_','Toe_')):continue
   pos[n]=pos[n].copy()
   pos[n][:,2]+=adjust
  solvelegs()
  zbound=floor(names,under)
 for name in names:
  pos[name]=apply(world,pos[name])+shift
  ang[name]=qmul(world,ang[name])
 A=np.stack([np.concatenate([pos[n],ang[n]],axis=1) for n in names],axis=1)
 # Choose the closest equivalent quaternion on every segment, including long turns.
 for key,s in slices.items():
  u=A[s,:,3:];x=np.where(dot(u[:-1],u[1:])<0,-1.,1.)
  u[1:]*=np.cumprod(x,axis=0)[...,None]
 assert np.isfinite(A).all() and abs(mag(A[:,:,3:])-1).max()<1e-5
 ground=floor(names,np.ones(len(v),dtype=bool))
 P,par,A,W=anatomy.refine(k,P,par,A,W,v,slices)
 ref=json.load(open(D/k/'rig.json'))
 assert list(ref['P'])==list(P) and np.allclose(list(P.values()),list(ref['P'].values())),set(P)^set(ref['P'])
 W=np.load(D/k/'poses.npz')['weights'][:len(v)].copy()
 q={'P':{n:p.tolist() for n,p in P.items()},'parents':par,'clips':{n:[str(r[2]),float(r[0])] for n,r in clips.items()},'markers':combat.markers(book),'book':book,'bounds':span.tolist(),'center':base.tolist(),'height':h,'speeds':{n:h*x for n,x in gait.speeds(k if k!='hydra' else 'rhino').items()},'low':{key:round(float(ground[s].min()),5) for key,s in slices.items()}}
 json.dump(q,open(folder/'rig.json','w'),indent=1)
 output={key:A[s].astype('f') for key,s in slices.items()}
 output.update({'blink_'+key:g('blink')[s].astype('f') for key,s in slices.items()})
 np.savez(folder/'poses.npz',weights=W,**output)
 print(k,'joints',len(P),'frames',now,'ground',round(ground.min(),4),'worst',min(q['low'],key=q['low'].get),'sec',round(time.time()-start,1),flush=True)
if __name__=='__main__':
 for k in sys.argv[1:]:
  if not k.startswith('--'):solve(k)
