import numpy as np,math,json
from math import sin,cos,radians
from pathlib import Path
d=Path('work/step5')
V=lambda *a:np.array(a,dtype=float)
def unit(t):return t/np.linalg.norm(t)
class Mesh:
 def __init__(self,bone):
  self.bone=bone;self.verts=[];self.f=[]
 def vertex(self,v):self.verts.append([round(float(z),5) for z in v]);return len(self.verts)
 def face(self,i,j,k,c):self.f.append([i,j,k,c])
 def tri(self,a,b,c,ref,m):
  if np.dot(np.cross(np.array(self.verts[b-1])-self.verts[a-1],np.array(self.verts[c-1])-self.verts[a-1]),ref)<0:b,c=c,b
  self.face(a,b,c,m)
 def export(self):return dict(v=self.verts,f=self.f,bone=self.bone)
def line(a):
 t=radians(a)
 return V(3.31*sin(t),6.59+3.51*cos(t),-4.82+3.41*abs(sin(t))**1.33)
def axes(a):
 t=radians(a);h=unit(line(a+.01)-line(a-.01))
 b=unit(np.cross(V(sin(t),cos(t),.77*sin(t)**2),h))
 r=unit(np.cross(h,b))
 return h,r,b
arc=Mesh('chest')
for j in range(12):
 sta=-90+15*j+.49;end=sta+14.02
 old=None
 for n,a in enumerate(np.linspace(sta,end,4)):
  pt=line(a);h,r,b=axes(a)
  g=.095
  corners=[pt+g*r+.061*b,pt+g*r-.061*b,pt-g*r-.061*b,pt-g*r+.061*b]
  ring=[arc.vertex(c) for c in corners]
  if old:
   for k,ref in enumerate([r,-b,-r,b]):
    l=(k+1)%4; col=[1,2,4,2][k]
    arc.tri(old[k],ring[k],ring[l],ref,col)
    arc.tri(old[k],ring[l],old[l],ref,col if n!=1 else [2,3,4,3][k])
  if n in (0,3):
   for i in (1,2):arc.tri(ring[0],ring[i],ring[i+1],h*(1 if n==3 else -1),3)
  old=ring
def ray(obj,pt,r,h,length,width,depth,ember=True):
 b=unit(np.cross(h,r));r=unit(r);h=unit(h)
 points=[r*length,-h*width,-r*length*.78,h*width]
 base=[obj.vertex(pt+x) for x in points]
 for sg in (-1,1):
  v=b*sg;peak=obj.vertex(pt+depth*v)
  if ember:
   inset=[obj.vertex(pt+x*.66+v*depth*.61) for x in points]
   for k in range(4):
    l=(k+1)%4
    obj.tri(base[k],base[l],inset[l],v,[1,3,4,2][k])
    obj.tri(base[k],inset[l],inset[k],v,[2,4,2,1][k])
    obj.tri(inset[k],inset[l],peak,v,[5,6,7,8][k])
  else:
   for k in range(4):obj.tri(base[k],base[(k+1)%4],peak,v,9 if k%2 else 10)
for a in range(-90,91,30):
 h,r,b=axes(a);k=1-abs(a)/300
 r=unit(V(.68*sin(radians(a)),cos(radians(a)),1.2*sin(radians(a))**2-.14));h=unit(np.cross(r,V(.825*np.sign(a),0,-1)))
 ray(arc,line(a)+r*.422*k,r,h,.77*k,.35*k,.234*k)
brow=Mesh('head')
ray(brow,V(0,7.081,-7.216),unit(V(0,1,.28)),V(1,0,0),.425,.21,.16,False)
stars=Mesh('Crest')
for x,y,z,s in [(.12,9.53,-5.6,.35),(-.61,9.20,-6.035,.208),(.57,9.04,-6.375,.155)]:
 ray(stars,V(x,y,z),V(0,1,0),V(1,0,0),s,s*.31,s*.32,False)
data=dict(palette=['ffe985','ffbd24','ef8516','ac410a','ff6518','bc1804','ff3300','ffb022','fff9c8','fff0a1'],groups=[o.export() for o in [arc,brow,stars]])
(d/'crown.json').write_text(json.dumps(data,separators=(',',':')))
print('Crown triangles',sum(len(o.f) for o in [arc,brow,stars]))
