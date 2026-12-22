from pack import D,np,json,compress
import math,struct
g=json.load(open(D+'/guide.json'))
ns=[r[0] for r in g['bind']]
raw=np.fromfile(D+'/skin.raw',dtype=[('pos','<f4',(3,)),('w','u1',(4,2))])
def soft(x):
 x=max(0,min(1,x));return x*x*(3-2*x)
def solve(pt,weights):
 x,y,z=pt
 s='L' if x<0 else 'R'
 k=('f' if z<-320 else 'b')+s.lower()
 aw={ns[n-1]:float(w)/sum(int(t) for _,t in weights) for n,w in weights if w}
 def move(src,dst,factor):
  if src not in aw or factor<=0:return
  a=factor*aw[src];aw[src]-=a;aw[dst]=aw.get(dst,0)+a
 hip=soft(min((abs(x)-75)/29,(y+226)/60,(108-y)/49,(z+221)/80,(187-z)/78))
 if hip:
  for n in list(aw):
   if n!='body':move(n,'body',hip)
 # New distal joints preserve the separate metal islands as rigid units.
 edge=-565 if k[0]=='f' else 59
 move('foot_'+k,'Toe_'+k,soft((edge-z)/47)*soft((-y-402)/23))
 move('lower_'+k,('Wrist_' if k[0]=='f' else 'Hock_')+k,.78*soft((-y-217)/102))
 move('leg_'+k,('Wrist_' if k[0]=='f' else 'Hock_')+k,.22*soft((-y-222)/57))
 # Transitions wrap front to back along the body, and feather out at the flank.
 top=soft((y+220)/153)
 for node in ['spine','body']:
  move(node,'Lumbar',.7*top*(1-hip)*soft(1-abs(z+13)/125))
 for node in ['spine','chest','Rib'+s]:
  move(node,'Thorax',.63*top*soft(1-abs(z+246)/166))
 move('Blade'+s,'Scapula'+s,.62*soft((y+88)/138))
 move('leg_f'+s.lower(),'Scapula'+s,.58*soft((y+142)/168)*soft((abs(x)-33)/40))
 move('neck1','Atlas',.42*soft((y+19)/111)*soft((-z-501)/125))
 out=sorted([(v,n) for n,v in aw.items() if v>.0001],reverse=True)[:4]
 total=sum(t for t,n in out)
 out=[[ns.index(n)+1,round(v/total*255)] for v,n in out]
 out[0][1]+=255-sum(q for k,q in out)
 return out+[[0,0]]*(4-len(out))
storage={};totals=np.zeros(len(ns)+1,int);base=raw.copy()
corrections=json.load(open('work/sol/meshqa_allfinal.json'))
corrections.update(json.load(open('work/sol/meshqa_chest.json')))
corrections.update(json.load(open('work/sol/meshqa_mane.json')))
for i,r in enumerate(raw):
 xyz=tuple(float(x) for x in r['pos'])
 tag=tuple(math.floor(x*20+.5) for x in xyz)
 if tag not in storage:
  fix=corrections.get(','.join(map(str,tag)))
  storage[tag]=([[ns.index(n)+1,wt] for n,wt in fix.items()]+[[0,0]]*(4-len(fix))) if fix else solve(xyz,r['w'])
  assert sum(w for n,w in storage[tag])==255 and len(storage[tag])==4
  for n,v in storage[tag]:
   if v:totals[n]+=1
 base['w'][i]=storage[tag]
print(dict(zip(ns,map(int,totals[1:]))))
base.tofile(D+'/skin53.raw')
blob=b''.join(struct.pack('<hhh8B',*key,*(j for pair in val for j in pair)) for key,val in storage.items())
packed=compress(blob);open(D+'/z_Coat.txt','w').write(packed)
print('packed',len(storage),len(packed))
