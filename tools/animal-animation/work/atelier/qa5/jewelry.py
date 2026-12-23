from math import pi, sin,cos
from mathutils import Vector as V
import bpy as b
def make(k,c,rig):
 pieces={};mats={}
 def begin(name):
  nonlocal v,f,ids
  v,f,ids=pieces.setdefault(name,([],[],[]))
 v=f=ids=None
 begin('chest')
 def poly(points,col):
  i=len(v);v.extend(points);f.append(list(range(i,len(v))));ids.append(col)
 def rod(a,d,r,s,col,n=8,turn=0):
  a=V(a);d=V(d);t=(d-a).normalized();u=t.orthogonal().normalized();w=t.cross(u)
  h=[cos(2*pi*i/n+turn)*u+sin(2*pi*i/n+turn)*w for i in range(n)]
  l=[a+r*x for x in h];p=[d+max(.0002,s)*x for x in h]
  poly(l[::-1],col);poly(p,col)
  for i in range(n):poly([l[i-1],l[i],p[i],p[i-1]],col)
 def tower(x,y,z,h,r,s,C,n=9):rod((x,y,z),(x,y,z+h),r,s,C,n)
 def ball(a,r,C,n=8):
  x,y,z=a;rx,ry,rz=r if isinstance(r,tuple) else (r,r,r)
  def ring(e):return [(x+rx*cos(i*2*pi/n)*cos(e),y+ry*sin(i*2*pi/n)*cos(e),z+rz*sin(e)) for i in range(n)]
  p=ring(-pi*.499)
  for e in [-.51,.21,.84,pi*.499]:
   q=ring(e)
   for i in range(n):poly([p[i-1],p[i],q[i],q[i-1]],C)
   p=q
 def gem(a,r,C):
  x,y,z=a;rx,ry,rz=r
  p=[(x-rx,y,z),(x,y-ry,z),(x+rx,y,z),(x,y+ry,z)]
  for i in range(4):poly([p[i-1],p[i],(x,y,z+rz)],C);poly([p[i],p[i-1],(x,y,z-rz)],C)
 def link(pts,rad,C,n=8):
  for i in range(1,len(pts)):rod(pts[i-1],pts[i],rad[i-1],rad[i],C if isinstance(C,str) else C[i-1],n)
 def hoop(pt,r,w,C,n=16,flat=False):
  x,y,z=pt
  p=[(x+cos(2*pi*i/n)*r,y+(sin(2*pi*i/n)*r if flat else 0),z+(0 if flat else sin(2*pi*i/n)*r)) for i in range(n+1)]
  link(p,[w]*(n+1),C,6)
 def sail(a,d,u,C):
  e=(V(a)+V(d)+V(u))/3+V((0,-.31,0))
  for s,t in ((a,d),(d,u),(u,a)):poly([s,t,e],C)
 def star(pt,r,n,C):
  x,y,z=pt
  for i in range(n):
   a=i*pi*2/n;rod((x+.58*r*cos(a),y,z+.58*r*sin(a)),(x+1.35*r*cos(a),y,z+1.35*r*sin(a)),.135*r,0,C,4)
 def flower(pt,R):
  x,y,z=pt
  for j in range(7):
   t=j*2*pi/7
   rod((x,y,z-.21*R),(x+R*cos(t),y+R*sin(t),z+.66*R),.35*R,.06*R,'fc4578' if j%2 else 'ff92a2',5)
  ball((x,y,z+.43*R),.32*R,'ffcc41')
 gold='ffbb48';bronze='945026';amber='ff7c21';cream='ffedb1';aqua='43fff4';navy='27243e';red='c71931';ebony='381e26';fern='6aad33';jade='279e6e';turq='03b5ac';bone='ffecbc';wood='723924'
 if k=='rhino_earth':
  if c=='D':
   for i in [-2,-1,0,1,2]:
    x=1.54*i;h=3.4-abs(i)*.61;z=8.8-.34*abs(i);a=(x,-1.8,z);p=(x*1.25,-.86,z+h)
    rod(a,p,1.08,.48,'413846',5);rod(a,(x*1.07,-1.61,z+.95),1.16,1.01,bronze,5)
    rod((x*1.16,-1.15,z+h-.56),p,.71,.55,gold,5)
    gem((x*1.16,-1.98,z+h*.61),(.39,.33,.81),'9bffa4')
    rod(p,(x*1.28,-.45,z+h+.58),.53,.01,'63904a',5)
  if c=='E':
   link([(0,-1,8),(-.5,-1,10),(.45,-.95,11.3),(.7,-.65,12.4)],[.89,.61,.44,.24],wood)
   for x,y,z,r in [(-2.2,-1.4,11.88,2.15),(2.48,-.3,11.55,1.99),(.1,-.48,13.27,2.51)]:
    rod((0,-1,10.5),(x,y,z),.38,.21,wood)
    for i in range(3):ball((x+.46*r*cos(i*2.1),y+r*.44*sin(i*2.1),z+.15*i),(r*.79,r*.65,.69),['768f1c','9ebe25','dbd93b'][i])
    rod((x,y-.45,z),(x,y-.45,z-1.51),.04,.04,gold);gem((x,y-.45,z-1.51),(.22,.22,.45),gold)
   for s in (-1,1):rod((0,-1,9.66),(s*3.1,-2,8.42),.52,.05,wood)
  if c=='F':
   begin('head')
   for s in [-1,1]:
    link([(s*1.05,-5.4,5.1),(s*2.21,-6.25,4.86),(s*2.85,-7.63,5.4),(s*2.94,-8.7,6.66),(s*2.64,-9.1,7.49)],[.77,.64,.55,.27,0],[bronze,gold,'b9ddad','f4ffd4'])
    gem((s*2.41,-6.78,5.1),(.38,.43,.67),jade)
 if k=='tortoise_mesa':
  begin('spine')
  if c=='D':
   hoop((0,.36,9.32),1.58,.12,bronze);star((0,.38,9.32),1.38,12,gold)
   ball((0,.25,9.32),(1.08,.28,1.08),'ff7631',12);hoop((0,0,9.32),.99,.085,cream)
   for s in [-1,1]:
    for i in range(3):
     x=s*(1.4+.64*i);tower(x,.64,6,.93+.48*(3-i),.42,.32,'b14b22',6);gem((x,.64,7.13+.48*(3-i)),(.28,.28,.62),gold)
  if c=='E':
   for s in [-1,1]:
    x=s*2.35;y=.97
    tower(x,y,5.63,3.64,.79,.59,'ad4721',6)
    for i in range(4):tower(x,y,6.97+.69*i,.19,.8-i*.045,.81-i*.045,'f7a84b',6)
    tower(x,y,9.15,.47,1.03,1.09,'873a20',6);tower(x,y,9.61,.14,1.1,1.13,'ffac46',6)
    tower(x,y,9.61,1.13,.075,.075,wood);sail((x,y,10.1),(x,y,10.82),(x+s*1.12,y+.2,10.53),'04c5b3')
   line=[(x,.93,8.99+.12*x*x) for x in [-2.34,-1.5,-.7,0,.7,1.5,2.34]]
   link(line,[.08]*len(line),wood,6)
   for x,y,z in line[1:-1]:sail((x-.35,y,z),(x+.35,y,z),(x,y,z-.61),gold if x<0 else turq)
  if c=='F':
   for i,(x,y,z,h) in enumerate([(-2.31,1.25,5.8,3.61),(2.34,.7,5.8,4.35),(1.21,-1.92,5.37,2.09),(-2,-1.36,5.34,2.72)]):
    tower(x,y,z,h,.49,.41,'529535',7);ball((x,y,z+h),.41,fern)
    for s in [-1,1]:
     u=z+h*.59;v0=u+.51+.29*(s==1)
     link([(x,y,u),(x+s*.82,y,u+.15),(x+s*.82,y,v0)],[.25,.22,.23],fern,7);ball((x+s*.82,y,v0),.23,fern);flower((x+s*.82,y,v0+.18),.39)
    flower((x,y,z+h+.3),.77)
 if k=='tortoise_island':
  begin('spine')
  if c=='D':
   x=1.35;y=1.32
   for i in range(5):tower(x,y,7.52+.71*i,.73,1.02-.09*i,.93-.09*i,[cream,red][i%2])
   tower(x,y,10.99,.25,1,1,navy);tower(x,y,11.23,1.13,.61,.61,'ffdb5b')
   for i in range(6):tower(x+.64*cos(i*pi/3),y+.64*sin(i*pi/3),11.21,1.18,.064,.064,navy,5)
   tower(x,y,12.34,.72,.99,.12,red);ball((x,y,13.06),.15,gold)
  if c=='E':
   for s in [-1,1]:
    x=s*2.14;y=.85
    tower(x,y,6.12,6.51,.093,.093,wood,6)
    sail((x,y,8.44),(x,y,12.38),(x+2.04*s,y+.47,8.66),'f9f4b9')
    sail((x,y-.18,8.52),(x,y-.18,11.77),(x+1.45*s,y+.21,8.72),'00acc3')
    sail((x,y,12.18),(x,y,12.87),(x+s*.97,y+.07,12.33),'ff6546')
    rod((x,y,8.44),(x+s*2.08,y+.47,8.65),.093,.08,wood)
  if c=='F':
   for x,y,z,r in [(0,1.27,9.6,2.42),(-2.68,-1.66,6.37,1.23),(2.67,-1.8,6.48,1.13)]:
    for i in range(10):
     a=i*pi/5;rod((x,y,z-.6),(x+r*cos(a),y+r*sin(a),z+.23),.36*r,.01,jade,5)
    flower((x,y,z),r)
    for i in range(5):
     a=i*pi*.4;rod((x,y,z),(x+.4*r*cos(a),y+.4*r*sin(a),z+1.04*r),.26*r,0,'ffd1c0',6)
    gem((x,y,z+.87*r),(.23*r,.23*r,.51*r),gold)

 if k=='elephant_war':
  begin('spine')
  if c=='D':
   tower(0,2.72,10.38,1.27,1.54,1.04,wood,12)
   tower(0,2.72,11.59,.28,1.21,1.26,gold,12)
   tower(0,2.72,11.85,1.22,.78,.54,bronze,8)
   rod((0,4.91,13.19),(0,.35,13.34),.44,.57,wood)
   for s in (-1,1):
    rod((s*.33,4.72,13.44),(s*.33,.28,13.58),.116,.13,gold)
    p=[(0,.88,13.34),(s*1.68,.51,13.42),(s*3.16,.69,13.51),(s*4.59,1.48,13.61),(s*5.52,2.84,13.89),(s*6.17,3.04,14.22)]
    link(p,[.54,.49,.39,.32,.22,.047],[bronze,'cb7833',bronze,'be6624',gold],6)
    for j in [1,3,4]:
     a=V(p[j]);u=(V(p[j+1])-V(p[j-1])).normalized();r=[0,.55,0,.39,.29][j]
     rod(a-u*.16,a+u*.17,r,r,gold,7)
    rod(p[-2],(0,4.95,13.81),.044,.044,cream,5)
    rod((s*.43,2.72,11.17),p[1],.21,.17,bronze,6)
    gem((s*3.15,.34,13.56),(.34,.24,.48),red)
    sail((0,4.97,13.81),(0,3.56,13.81),(s*.58,4.77,14.46),red)
   rod((0,5,13.81),(0,-2.42,14.14),.155,.14,'e4a558')
   rod((0,-1.96,14.11),(0,-3.83,14.24),.57,0,gold,4)
   gem((0,.23,13.22),(.43,.4,.48),red)
  if c=='E':
   rod((-2.84,2.47,11.26),(2.84,2.47,11.26),.32,.32,wood)
   for s in (-1,1):
    x=s*1.73;y=2.44
    tower(x,y,10.92,1.04,1.17,1.45,'a81725',12)
    tower(x,y,11.95,1.28,1.45,1.22,red,12)
    for z,r in [(11.1,1.31),(13.09,1.36)]:
     tower(x,y,z,.21,r,r,bronze,12);tower(x,y,z+.14,.077,r+.018,r+.018,gold,12)
    tower(x,y,13.24,.09,1.22,1.22,cream,12);hoop((x,y,13.36),.76,.042,bronze,12,True)
    tower(x,y,13.315,.03,.35,.35,red,10)
    for i in range(12):
     a=i*pi/6;j=a+pi/12
     u=(x+1.49*cos(a),y+1.49*sin(a),11.99)
     for z in [11.25,13.13]:rod(u,(x+1.36*cos(j),y+1.36*sin(j),z),.057,.057,cream,5)
     gem(u,(.115,.115,.165),gold)
    rod((s*2.19,3.83,11.47),(s*.89,2.47,14.07),.12,.093,wood)
    ball((s*.89,2.47,14.07),.30,gold)
  if c=='F':
   for s in (-1,1):
    x=s*2.39;y=2.52
    tower(x,y,10.59,1.57,.64,.35,bronze,8)
    tower(x,y,11.42,.26,.64,.63,gold,8)
    tower(x,y,11.99,.88,.50,1.38,'703333',10)
    tower(x,y,12.79,.28,1.41,1.44,gold,10)
    for j in range(10):
     a=j*pi/5;u=cos(a);t=sin(a)
     rod((x+.42*u,y+.42*t,12),(x+1.41*u,y+1.41*t,13.37),.10,.055,gold,5)
    for j in range(6):
     a=j*pi/3;u=.62*cos(a);t=.62*sin(a)
     link([(x+u,y+t,13),(x+1.15*u,y+1.15*t,13.69),(x+.9*u,y+t+.46,14.32+.45*(j%2))],[.48,.31,.012],[amber,'ffb31b'],6)
    link([(x,y,12.96),(x-.15*s,y-.14,14.04),(x+.26*s,y+.31,14.86),(x+.14*s,y+.87,15.83)],[.79,.67,.39,.01],['ffd430','fff585',gold],7)
    for j in range(3):gem((x+s*(.92-.39*j),y+.23*j,14.97+.67*j),(.1,.10,.22),cream)
 if k=='elephant_dino':
  if c=='D':
   begin('head')
   for s in (-1,1):
    for x,y,z,dx,dz,L in [(1.02,-4.67,7.19,.44,.92,1.89),(1.93,-4.75,6.54,.81,.59,2.02),(2.38,-4.81,5.59,.98,.19,1.55)]:
     p=[(s*x,y,z),(s*(x+.39*dx),y-.08,z+.39*dz),(s*(x+.78*dx),y-.21,z+.78*dz),(s*(x+.77*L*dx),y-.69,z+.76*L*dz),(s*(x+L*dx),y-1.44,z+L*dz+.09)]
     link(p,[.42,.39,.30,.19,.004],['40263a','ed7525','d8b684',bone],8)
     gem((s*(x+.34*dx),y-.45,z+.41*dz),(.13,.13,.24),amber)
  if c=='E':
   for s in (-1,1):
    for i,(y,h) in enumerate([(-2.62,5.63),(-1.47,5.50),(-.33,5.29),(.83,5.10)]):
     begin('chest' if i<2 else 'spine')
     p=[(s*.41,y-.55,h+.34),(s*1.77,y-.67,h+.24),(s*2.22,y-.55,h-.37),(s*2.15,y+.16,h-1.21),(s*1.99,y+.72,h-.59),(s*1.58,y+.67,h+.42),(s*.46,y+.47,h+.56)]
     q=(s*2.29,y+.02,h-.24)
     for j in range(7):poly([p[j-1],p[j],q],['472642','302238','171028','372141','261a32','5c3651','302238'][j])
     link(p[1:6],[.09,.084,.07,.074,.09],['714037',amber,'f85c14','714037'],5)
     gem(q,(.16,.29,.46),'ff660d');gem((s*2.42,y+.02,h-.18),(.075,.14,.24),'ffde69')
  if c=='F':
   begin('head')
   for j in range(-3,4):
    x=j*.45;h=3.22-.56*abs(j)
    p=[(x*.92,-4.48,7.1-.11*abs(j)),(x*1.18,-4.24,7.61+.26*h),(x*1.49,-3.53,7.5+.69*h),(x*1.74,-2.77,7.52+.90*h),(x*1.97,-1.42,7.43+.96*h)]
    link(p,[.25,.42,.46,.29,.005],['7d263b','cf2730','fe5621','ffb32e'],6)
    line=[(a,d-.32,z+.13) for a,d,z in p[1:-1]]
    link(line,[.082,.059,.018],cream,5)
    gem((x,-4.57,7.34-.09*abs(j)),(.18,.21,.36),gold)
 if k=='jackal_pharaoh':
  violet='401362';lapis='192151'
  if c=='D':
   begin('spine')
   y=.75;z=5.23
   for s in (-1,1):
    rod((s*.36,y,3.78),(s*.24,y,z-.48),.095,.061,gold)
    for j in range(5):
     a=(s*(.45+.04*j),y-.024*j,z+.28-.175*j)
     end=(s*(2.68-.20*j),y+.17,z+1.08-.41*j)
     b0=(s*(1.56-.078*j),y-.016*j,z+.45-.24*j)
     rod(a,b0,.16,.19,[gold,turq,lapis,turq,gold][j],5)
     rod(b0,end,.193,.006,[gold,aqua,'6436b2',turq,gold][j],5)
    gem((s*1.86,y+.1,z-.87),(.102,.10,.22),gold)
   ball((0,y,z),(.75,.27,.75),'ff6517',14);hoop((0,y-.09,z),.77,.081,gold,20)
   ball((0,y-.22,z),(.54,.14,.54),'ffb72e',14);hoop((0,y-.34,z),.37,.031,cream,14)
   gem((0,y-.38,z),(.15,.1,.28),'fff79a')
  if c=='E':
   begin('head')
   link([(0,-2.96,4.84),(0,-2.84,5.39),(0,-2.78,5.91),(0,-3.03,6.27),(0,-3.26,6.22)],[.16,.18,.22,.19,.14],gold,9)
   for s in (-1,1):
    p=[(0,-2.82,5.06),(s*.28,-2.77,5.38),(s*.53,-2.69,5.88),(s*.42,-2.61,6.15),(0,-2.67,6.29)]
    for i in range(1,4):poly([p[i],p[i+1],p[0]],lapis if i%2 else violet)
    link(p,[.066,.055,.063,.064,.062],gold,6)
    for j in range(3):rod((s*.13,-2.91,5.47+.20*j),(s*(.31+.093*j),-2.75,5.54+.19*j),.049,.033,turq,5)
    gem((s*.14,-3.15,6.28),(.068,.079,.053),red)
    rod((s*.071,-3.3,6.15),(s*.09,-3.35,6.01),.033,.002,bone,5)
   gem((0,-3.07,5.18),(.137,.083,.19),turq)
   ball((0,-2.87,6.54),(.238,.13,.238),'e3382d',10);hoop((0,-2.95,6.54),.23,.028,gold,12)
  if c=='F':
   begin('spine')
   y=.89;z=4.77
   hoop((0,y,4.05),.61,.045,gold,16,True)
   hoop((0,y,4.29),.39,.028,'a776ff',16,True);gem((0,y,4.51),(.09,.09,.19),aqua)
   p=[(-.76,y-.76,z),(.76,y-.76,z),(.76,y+.76,z),(-.76,y+.76,z)]
   apex=(0,y,6.25)
   for i in range(4):
    poly([p[i-1],p[i],apex],[lapis,'6b26a4',violet,'2d134e'][i])
    rod(p[i-1],p[i],.052,.052,gold,6);rod(p[i],apex,.049,.041,gold,6)
    for t,w,col in [(.12,.022,aqua),(.72,.037,gold)]:
     rod(V(p[i-1]).lerp(V(apex),t),V(p[i]).lerp(V(apex),t),w,w,col,5)
    gem((p[i][0]*1.17,y+(p[i][1]-y)*1.17,z-.12),(.09,.09,.17),gold)
   poly(p[::-1],violet)
   rod((0,y,5.83),apex,.301,.001,gold,4,pi/4)
   for a in range(4):gem((.59*cos(pi*a/2),y+.59*sin(pi*a/2),5.25),(.13,.13,.23),aqua)

 groups=[]
 for joint,(v,f,colors) in pieces.items():
  if not v:continue
  geo=b.data.meshes.new(k+' '+c+' | '+joint);geo.from_pydata(v,[],f)
  unique=list(dict.fromkeys(colors))
  for col in unique:
   mat=b.data.materials.new('Inlay '+col);mat.diffuse_color=tuple((int(col[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1.,)
   geo.materials.append(mat)
  for p,q in zip(geo.polygons,colors):p.material_index=unique.index(q)
  geo.update()
  groups.append((geo,rig.pose.bones['SOL-'+joint]))
 def get():
  return [(g,rig.matrix_world@j.matrix@j.bone.matrix_local.inverted()) for g,j in groups]
 return get
