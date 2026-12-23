"""Earth Rhino. Model space x across the shoulders, -y forward, z up."""
import numpy as np, json,random,math
from math import sin,cos,pi
from pathlib import Path
D=Path('work/atelier').resolve()
Q=D/'qa5'
K='rhino_earth'
P=json.loads((D/K/'rig.json').read_text())['P']
xyz=[];weights=[];F=[];rgb=[];parts=[];component=[];r=random.Random(2079)
# The dark joints are set back from the bevelled edges of the stone.
core='423740';deep='281f29';mid='6e5450';rock='866455';face='936e59';sand='bb9170';rim='ce9854';brass='a96028';gold='efa332';honey='ffd660';lite='fff2a0';moss='6e872b';green='91ad34';lime='bdd84a';pine='395526';black='120f1c'
def section(name,j):
 global part,bone
 bone=j;part=name
 if name not in component:component.append(name)
def col(c,light):
 v=np.array([int(c[i:i+2],16) for i in (0,2,4)])
 return np.clip(np.rint(v*light),0,255).astype('u1')
def weight(j):
 w=np.zeros(len(P))
 for name,v in ({j:1} if isinstance(j,str) else j).items():w[list(P).index(name)]+=v
 return w/w.sum()
def point(x,j=None):
 xyz.append(np.array(x));weights.append(weight(j or bone));return len(xyz)-1
def tri(i,j,k,C,shade=1):
 F.append((i,j,k));rgb.append(col(C,shade));parts.append(component.index(part))
def unit(x):
 a=np.array(x,dtype=float);return a/max(np.linalg.norm(a),.00001)
def rings(rows,C,js=None,vary=.06):
 # Each ring winds anticlockwise when viewed from its positive axis.
 ids=[]
 for i,row in enumerate(rows):ids.append([point(a,js[i] if js else None) for a in row])
 n=len(ids[0]);cc=C if type(C)==list else [C]*(len(rows)-1)
 for h,(a,b) in enumerate(zip(ids,ids[1:])):
  for i in range(n):
   j=(i+1)%n
   t=cc[h] if isinstance(cc[h],str) else cc[h][i%n]
   sh=1+r.uniform(-vary,vary)
   if np.linalg.norm(xyz[a[i]]-xyz[b[j]])<=np.linalg.norm(xyz[a[j]]-xyz[b[i]]):
    tri(a[i],a[j],b[j],t,sh);tri(a[i],b[j],b[i],t,sh*r.uniform(1-vary*.75,1+vary*.75))
   else:
    tri(a[i],a[j],b[i],t,sh);tri(a[j],b[j],b[i],t,sh*r.uniform(1-vary*.75,1+vary*.75))
 for ring,t in ((ids[0][::-1],cc[0]),(ids[-1],cc[-1])):
  for i in range(1,n-1):tri(ring[0],ring[i],ring[i+1],t if type(t)==str else t[0])
def loft(rows,C,n=10,js=None,axis='Z',p=.77,angle=0):
 a=(np.arange(n)+.5)*2*pi/n+angle
 co=np.sign(np.cos(a))*abs(np.cos(a))**p;si=np.sign(np.sin(a))*abs(np.sin(a))**p
 def ring(x,y,z,w,h):
  if axis=='Z':return [[x+w*c,y+h*s,z] for c,s in zip(co,si)]
  if axis=='Y':return [[x+w*c,y,z-h*s] for c,s in zip(co,si)]
  return [[x,y+w*c,z+h*s] for c,s in zip(co,si)]
 rings([ring(*q) for q in rows],C,js)
def pod(a,sz,C,n=8,tilt=0):
 x,y,z=a;w,h,l=sz
 rows=[]
 for e,f in [(-.99,.37),(-.44,.95),(.23,1),(.8,.69),(1,.26)]:
  rows.append((x+e*tilt,y,z+l*e,w*f,h*f))
 loft(rows,C,n,p=.91)
def line(a,d,r,s,C,n=7):
 a=np.array(a);d=np.array(d);z=unit(d-a);x=unit(np.cross(z,[0,0,1] if abs(z[2])<.90 else [0,1,0]));y=np.cross(z,x)
 q=[x*cos(i*2*pi/n)+y*sin(i*2*pi/n) for i in range(n)]
 rings([[a+v*r for v in q],[d+v*max(s,.004) for v in q]],C,vary=.026)
def stroke(pts,w,C,n=5):
 for a,d in zip(pts,pts[1:]):line(a,d,w,w,C,n)
def mossy(pt,w,h,seed,n=10):
 x,y,z=pt
 for j in range(n):
  t=2*pi*j/n+seed;dx=cos(t)*w*.62;dy=sin(t)*h*.63
  u=.37+.18*r.random()
  pod((x+dx,y+dy,z+.11*r.random()-.045*abs(dx)),(w*u,h*u,.27+r.random()*.17),[pine,'577028',r.choice([green,moss,'809733']),green],6)
 pod((x,y,z+.13),(.81*w,.72*h,.35),[pine,moss,green,'a4ba3b'],9)
 for i in range(5):
  a=x+w*r.uniform(-.55,.55);b=y+h*r.uniform(-.55,.55)
  for s in [-1,1]:line((a,b,z+.36),(a+.23*s,b+.12,z+.48+r.random()*.22),.105,.004,r.choice([green,lime,'9fba3a']),4)
def sigil(origin,u,v,L,w):
 # Square spiral with a glint in the central stone.
 path=[(-.81,-.79),(-.81,.58),(-.55,.84),(.58,.84),(.84,.58),(.84,-.61),(-.29,-.61),(-.29,.27),(.31,.27),(.31,-.1)]
 a=np.array(origin);u=np.array(u)*L;v=np.array(v)*L
 stroke([a+x*u+y*v for x,y in path],w,gold)
 line(a+u*.31-v*.1,a+u*.31-v*.08+[0,0,.03],w*1.49,w*1.7,lite,5)
section('Barrel','spine')
loft([(0,-4.66,5.66,1.56,1.64),(0,-3.47,5.54,2.58,2.67),(0,-1.7,5.61,3.01,3.06),(0,.07,5.59,2.88,3.04),(0,1.46,5.52,2.62,2.75),(0,3.16,5.56,2.48,2.49),(0,4.53,5.78,2.63,2.42),(0,5.89,5.83,2.54,2.15),(0,7.06,5.74,1.62,1.36),(0,7.44,5.72,.79,.86)],[core,mid,mid,core,mid,rock,core,mid,core],16,['neck1',{'neck1':.61,'chest':.39},'chest','chest',{'spine':.62,'chest':.38},'spine',{'spine':.29,'body':.71},'body','body','body'],'Y')
section('Withers','chest')
loft([(0,-4.49,6.94,2.15,1.04),(0,-4.27,7,2.54,1.35),(0,-3.88,7.07,2.81,1.62),(0,-3.39,7.12,3.01,1.83),(0,-1.66,7.18,3.26,2.32),(0,-.85,7.13,3.19,2.39),(0,.56,7.03,2.79,1.66),(0,.99,6.97,2.38,1.29)],[brass,gold,honey,rock,face,mid,core],12,['neck1','neck1','neck1',{'neck1':.75,'chest':.25},'chest','chest','chest','chest'],'Y')
section('Brow moss','neck1');mossy((0,-3.29,8.86),2.01,.78,2)
section('Back garden','spine')
mossy((0,2.04,8.09),2.12,1.68,5,14)
section('Rump','body')
loft([(0,3.56,6.59,2.13,1.19),(0,4.61,6.57,2.82,1.84),(0,5.97,6.41,2.84,1.92),(0,6.95,6.25,2.29,1.42),(0,7.39,6.23,1.72,1.08)],[mid,rock,face,mid],12,axis='Y')
for s in (-1,1):
 section('Hind moss','body');mossy((s*1.36,5.03,8.01),.98,1.05,s,7)
 section('Pauldron moss','chest');mossy((s*2.56,-1.6,8.33),.73,1.21,s,7)
 section('Carved ribs','spine')
 for j,(y,h) in enumerate([(1.31,1.83),(2.5,1.62),(3.57,1.39)]):
  x=s*(2.41-.11*j)
  pod((x,y,5.72),(.57,.83,h),[core,mid,rock,face],7,-s*.19)
  stroke([(x+.45*s,y-.37,5.23),(x+.52*s,y-.23,5.61),(x+.49*s,y+.23,5.77),(x+.41*s,y+.45,6.33)],.042,gold)
 section('Spiral at withers','chest')
 e=np.array([s*1.65,-1.26,9.11]);u=np.array([0,1,0]);v=np.array([-.81*s,0,.58]);nn=np.array([.58*s,0,.81])
 base=[u*cos(j*2*pi/8)+v*sin(j*2*pi/8) for j in range(8)]
 if s<0:base.reverse()
 rings([[e+q*r0+nn*L for q in base] for r0,L in [(1.15,-.74),(1.02,0),(.87,.101)]],[mid,brass])
 sigil(e+nn*.139,u,v,.62,.072)
# A low skull and square, prehensile muzzle with a separate chin.
section('Neck','neck1')
pod((0,-4.18,5.66),(2.01,1.66,2.18),[core,mid,mid,core],11)
section('Skull','head')
loft([(0,-9.37,3.91,.69,.45),(0,-9.08,3.98,1.13,.71),(0,-8.35,4.19,1.33,.86),(0,-7.56,4.52,1.3,1.04),(0,-6.6,5.11,1.39,1.25),(0,-5.87,5.51,1.79,1.64),(0,-5.14,5.78,1.96,1.82),(0,-4.21,5.91,1.63,1.67),(0,-3.64,5.96,1.24,1.12)],[core,mid,rock,mid,rock,face,mid,core],12,axis='Y',p=.66)
section('Lower lip','Jaw')
loft([(0,-9.14,3.43,.73,.18),(0,-8.3,3.32,1.06,.39),(0,-7.05,3.71,1.19,.56),(0,-6.1,4.34,1.32,.77),(0,-5.4,4.7,1.15,.65)],[mid,rock,mid,core],10,axis='Y')
for s in (-1,1):
 section('Muzzle','head')
 pod((s*.75,-9.14,4.06),(.29,.26,.23),core,7)
 pod((s*.78,-9.29,4.08),(.18,.135,.136),black,6)
 stroke([(s*.84,-9.26,3.52),(s*1.17,-8.72,3.48),(s*1.29,-7.87,3.69),(s*1.26,-7.36,3.98)],.056,deep)
 section('Cheek escarpment','head')
 pod((s*1.58,-5.54,4.98),(.54,.92,1.16),[brass,rim,face,mid],7,s*.15)
 stroke([(s*1.82,-6.18,4.54),(s*2.06,-5.69,4.92),(s*2.05,-5.47,4.88),(s*1.99,-5.06,5.3)],.046,honey)
 # The brow tilts above a deep inset eye. The socket, iris and lid share the skull.
 section('Eyes','head')
 a=np.array([1.346*s,-6.82,5.33]);u=np.array([.39*s,.92,.32]);n=np.array([.88*s,-.47,0])
 for lift,l,w,t in [(0,.56,.27,deep),(.177,.36,.174,'f9aa1d'),(.243,.24,.127,'fff081')]:
  b=a+n*lift
  if lift>0:section('Iris','head')
  line(b-u*l,b+u*l,w*.52,w,t,7)
  line(b-u*l,b-u*(l+.09),w*.53,.02,t,6)
 pod(a+n*.37-u*.045,(.075,.081,.132),black,6)
 pod(a+n*.45-u*.105+[0,0,.063],(.047,.049,.055),'ffffb6',5)
 section('Brow','head')
 line(a-u*.76+[0,0,.14],a+u*.73+[0,0,.38],.17,.4,mid,6)
 line(a-u*.65+[0,0,.27],a+u*.55+[0,0,.51],.061,.153,rim,6)
 section('Ear','EarL' if s>0 else 'EarR')
 loft([(s*1.21,-4.93,6.36,.42,.49),(s*1.61,-4.95,7.23,.64,.49),(s*2.03,-4.92,8.08,.46,.31),(s*2.21,-4.83,8.65,.068,.062)],[core,mid,face],7)
 line((s*1.64,-5.29,7.08),(s*2.13,-5.1,8.36),.33,.058,deep,6)
section('Basalt horn','head')
loft([(0,-8.58,4.51,.96,.92),(0,-8.74,4.95,1.01,.98),(0,-8.87,5.37,.85,.82),(0,-9.07,5.95,.71,.66),(0,-9.15,6.15,.67,.59),(0,-9.41,6.77,.52,.43),(0,-9.64,7.44,.31,.27),(0,-9.69,8.17,.106,.104),(0,-9.66,8.51,.018,.018)],[brass,rock,face,gold,sand,'d3a16f','edc28e','ffe4ab'],9,p=.89)
loft([(0,-7.17,5.38,.59,.65),(0,-7.32,5.99,.55,.51),(0,-7.57,6.37,.41,.39),(0,-7.71,7.04,.055,.05)],[rock,gold,sand],8)
for s in [-1,1]:
 stroke([(s*.86,-9,5.09),(s*.67,-9.39,5.65),(s*.51,-9.15,5.98),(s*.41,-9.35,6.45)],.059,honey)
# Independent knee, hock, cannon and toes. The armour pivots above each joint.
for end in ['f','b']:
 for side in ['l','r']:
  f=end=='f';s=1 if side=='l' else -1;k=end+side
  a='leg_'+k;b='lower_'+k;h=('Wrist_' if f else 'Hock_')+k;d='foot_'+k;t='Toe_'+k
  x,y,z=P[a];u,v,q=P[b];xx,yy,zz=P[h];X,Y,Z=P[d]
  section(k+' Upper',a)
  loft([(u,v,q-.61,.74,.78),(u,v,q-.15,1.06,1.18),(u,v,q+.71,1.25,1.31),(x,y,4.49,1.46,1.51),(x,y,5.74,1.61,1.62),(x,y,6.75,1.18,1.13)],[core,mid,face,mid,core],10,[{a:.55,b:.45},{a:.69,b:.31},a,a,a,a])
  section(k+' Greave',b)
  pod((u,v,q),(1.15,1.23,1.05),[core,mid,rock,mid],8)
  loft([(xx,yy,zz-.42,.84,.84),(xx,yy,zz+.15,.94,.96),(u,v,q-.22,1.06,1.12),(u,v,q+.37,.78,.84)],[core,face,mid],9,[h,{b:.6,h:.4},b,b])
  section(k+' Ankle',h)
  pod((xx,yy,zz),(1.01,1.09,.89),[mid,core,mid,rock],8)
  section(k+' Cuff',d)
  loft([(X,Y,.88,1.19,1.27),(X,Y,1.05,1.34,1.39),(X,Y,1.23,1.35,1.42),(X,Y,1.65,1.18,1.26),(X,Y,1.77,1.15,1.19),(X,Y,1.79,1.03,1.08)],[deep,brass,gold,honey,brass],10)
  pod((X+1.31*s,Y,1.37),(.158,.32,.27),[brass,brass,honey,gold],5)
  section(k+' Sole',d)
  loft([(X,Y+.31,0,.99,.26),(X,Y+.065,.026,1.18,.965),(X,Y,.22,1.39,1.3),(X,Y,.61,1.39,1.29),(X,Y,1.12,1.25,1.22),(X,Y,1.39,1.10,1.09)],[deep,deep,core,mid,core],10,p=.63)
  section(k+' Toes',t)
  for toe in [-1,0,1]:
   A=X+toe*.79;B=Y-1.15+.19*abs(toe);sh=.91 if toe else 1
   loft([(A,B,.065,.37*sh,.39),(A,B,.185,.45*sh,.47),(A,B+.045,.57,.43*sh,.44),(A-.08*toe,B+.25,.84-.09*abs(toe),.29,.26)],[mid,sand,'d7ad81'],7,p=.65)
  section(k+' Shield',('Deltoid_' if f else 'Flank_')+k)
  m=1 if f else .91
  pod((x,y,5.94 if f else 5.66),(1.79*m,1.99*m,2.1*m),[core,mid,rock,face],9,-s*.19)
  cx=x+s*1.47*m;cz=5.89 if f else 5.61
  def plate(xoff,rad):
   return [(cx+s*xoff*m,y+m*rad*B,cz+s*m*rad*A) for A,B in [(-1.29,-1.49),(-1.22,1.38),(.45,1.66),(1.2,.83),(1.49,-.32),(.97,-1.39)]]
  rings([plate(-.7,1.05),plate(.13,1.04),plate(.3,1.01),plate(.36,.85),plate(.377,.8),plate(.42,.73)],[mid,brass,gold,honey,mid])
  sigil((cx+s*.45*m,y,cz),(0,1,0),(0,0,1),.79*m,.076*m)
  for l in (-1,1):pod((cx+s*.29*m,y+l*m*1.17,cz-.91*m),(.124,.136,.136),honey,5)
  section(k+' Ridge',('Deltoid_' if f else 'Flank_')+k)
  mossy((x+s*.49,y,7.69 if f else 7.24),.88,1.07,s,5)
  section(k+' Fissure',a)
  stroke([(u+s*1.11,v-.21,q+.34),(u+s*1.29,v+.15,q+.72),(u+s*1.28,v-.16,q+1.02),(u+s*1.28,v+.16,q+1.27)],.046,honey)
# A supple stone taper ending in a heavy, angular brush.

ns=['tail','tail2','tail3','tail4']
for i,(a,b) in enumerate(zip(ns,ns[1:])):
 section('Tail stem',a)
 line(P[a],P[b],.43-.065*i,.37-.065*i,mid,8)
 section('Vertebra',b);pod(P[b],(.36-.042*i,)*3,rock,6)
section('Tail brush','tail4')
pod((0,9.91,3.94),(.62,.67,.84),[core,mid,rock,brass],7)
x=np.array(xyz);F=np.array(F);W=np.array(weights);rgb=np.array(rgb)
assert len(F)<20000 and len(W)==len(x) and np.isfinite(x).all()
print('Earth Rhino',len(x),len(F),len(component),len(set(W.argmax(1))),x.min(0),x.max(0))
np.savez(Q/'basalt.npz',x=x,a=F,w=W,c=rgb,parts=parts,component=component)
