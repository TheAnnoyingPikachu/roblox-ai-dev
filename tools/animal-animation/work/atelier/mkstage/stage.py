"""Local standalone Meerkat comparison. No uploads. Use --trial for a packaging test with old data."""
from pathlib import Path
import sys,numpy as np,struct,json,xml.etree.ElementTree as ET,itertools,argparse
Q=Path(__file__).resolve().parent;D=Q.parent
sys.path.insert(0,str(D/'bridge'));import build as bd
args=argparse.ArgumentParser()
args.add_argument('--trial',action='store_true')
args.add_argument('--source',type=Path,default=D/'sentry/intermediate/meerkat')
args.add_argument('--lids',type=Path,default=D/'sentry/lids.json')
args.add_argument('--out',type=Path)
args=args.parse_args()
k='meerkat'
p=D/k if args.trial else args.source
out=args.out or Q/('test.rbxlx' if args.trial else 'Meerkat_Rigify.rbxlx')
book,counts=bd.bank(k);ref=json.loads(book['config'])
print('Earlier',*counts,ref['texture'])
z=np.load(p/'poses.npz')
w=z['weights']
g=json.loads((p/'rig.json').read_text(encoding='utf-8-sig'))
if args.trial:
 surf=bd.geometry(k,ref)[0]
 num,nu,nf=struct.unpack_from('<III',surf)
 points=np.frombuffer(surf,dtype=bd.RECORD,count=nu,offset=12+12*num)
 indices=np.frombuffer(surf,dtype='<u2',offset=12+12*num+10*nu).reshape((-1,3))
 uv=points['uv'][indices].copy();uv[:,:,1]=1-uv[:,:,1]
 # Deliberately add a test joint to exercise independent armatures.
 g['P']['testAnchor']=g['P']['chest'];g['parents']['testAnchor']='chest'
 w=np.pad(w,((0,0),(0,1)))
with np.load(p/'skin.npz') as skin:
 x=skin['x'].astype(float);faces=skin['a'].astype(int)
 if not args.trial:uv=skin['uv'].astype(float).copy()
base=len(x)
names=list(g['P']);par=g['parents']
assert names[0]=='root' and len(names)==len(par)+1 and all(par[n] in names[:i] for i,n in enumerate(names) if i)
assert len(names)==w.shape[1] and len(w)==base
assert set(g['clips'])==set(ref['clips']) and all(abs(v[1]-ref['clips'][n][1])<1e-6 for n,v in g['clips'].items())
assert set(g['markers'])==set(ref['markers']) and all(np.allclose(v,ref['markers'][n],atol=1e-6,rtol=0) for n,v in g['markers'].items())
shapes=[]
if args.lids.exists() and not args.trial:
 for lid in json.loads(args.lids.read_text(encoding='utf-8-sig')):
  a=np.array(lid['a'])+len(x);frames=np.array(lid['points']);shapes.append(frames)
  faces=np.vstack([faces,a]);x=np.vstack([x,frames[0]]);uv=np.vstack([uv,lid['uv']])
  anchors=np.zeros((len(frames[0]),len(names)));anchors[:,names.index('head')]=1.;w=np.vstack([w,anchors])
assert faces.min()>=0 and faces.max()<len(x) and np.all(np.diff(np.sort(faces,axis=1),axis=1)>0)
assert x.shape==(len(x),3) and faces.shape==(len(faces),3) and uv.shape==(len(faces),3,2)
assert np.isfinite(x).all() and np.isfinite(uv).all()
span=np.ptp(x,axis=0)
b={**ref,'names':names,'parents':par,'pivots':[bd.game(v) for v in g['P'].values()],
   'size':span[[0,2,1]].tolist(),'center':bd.game((x.min(0)+x.max(0))*.5),
   'clips':g['clips'],'markers':g['markers'],'precision':19000/max(span)}
def studio_coord(x):return (x[...,[0,2,1]]*[-1,1,1]-np.array(b['center']))*100
v=studio_coord(x);uv[:,:,1]=1-uv[:,:,1]
distinct,indices=np.unique(np.column_stack((faces.ravel(),uv.reshape(-1,2))),axis=0,return_inverse=True)
records=np.empty(len(distinct),dtype=bd.RECORD);records['id']=distinct[:,0];records['uv']=distinct[:,1:]
assert len(v)<60000 and len(faces)<20000 and len(records)<65536,(len(v),len(faces),len(records))
surf=struct.pack('<III',len(v),len(records),len(faces))+v.astype('<f4').tobytes()+records.tobytes()+indices.astype('<u2').tobytes()
ix=np.frombuffer(surf,'<u2',offset=12+12*len(v)+10*len(records)).reshape((-1,3))
assert np.array_equal(records['id'][ix],faces) and np.array_equal(records['uv'][ix],uv.astype('<f4'))
B=dict(config=b,surface=bd.compress(surf),skin=bd.compress(bd.skin(k,w,len(v),names)),body=base)
if shapes:
 lids3d=studio_coord(np.concatenate(shapes,axis=1)).astype('<f4')
 assert lids3d.shape[1:]==(len(v)-base,3) and len(lids3d)>1
 B.update(eye=bd.compress(lids3d.tobytes()),stops=len(lids3d)-1)
book['takes']=list(ref['clips']);book['lids']={}
steps=0
for take in book['takes']:
 a=z[take].astype('d')
 if args.trial:a=np.concatenate((a,a[:,[3]]),axis=1)
 assert a.shape==(len(a),len(names),7) and np.isfinite(a).all() and len(a)>1
 assert np.max(abs(np.linalg.norm(a[:,:,3:],axis=2)-1))<1e-4
 steps+=len(a)
 x=a[:,:,[0,2,1,3,4,6,5]]
 x[:,:,:3]*=np.array([-1.,1.,1.])*b['precision']
 x[:,:,3:]*=[30000,-30000,30000,30000]
 x=np.rint(x)
 assert abs(x).max()<=32767
 x=x.astype('<i2')
 delta=np.diff(x,axis=0,prepend=np.zeros_like(x[:1]))
 raw=delta.transpose(1,2,0).tobytes()
 B[take]=bd.compress(raw)
 rows=np.frombuffer(bd.inflate(B[take],len(raw)),'<i2').reshape(len(names),7,len(a)).transpose(2,0,1)
 assert np.array_equal(rows.cumsum(0,dtype='<i2'),x)
 if shapes and 'blink_'+take in z:
  values=z['blink_'+take].reshape(-1)
  assert len(values)>1
  book['lids'][take]=np.round(values.astype(float).clip(0,1),4).tolist()
book['B']=B
print('Refined' if not args.trial else 'Trial data',len(v),'points',len(faces),'faces',base,'body verts',len(names),'bones',steps,'poses',len(shapes),'lids')
ids=itertools.count(1);doc=ET.Element('roblox',version='4')
for s in ['null','nil']:ET.SubElement(doc,'External').text=s
def prop(obj,kind,key,v):ET.SubElement(obj.find('Properties'),kind,name=key).text=str(v)
def item(parent,kind,name):
 obj=ET.SubElement(parent,'Item',{'class':kind,'referent':'RBX'+str(next(ids))})
 ET.SubElement(obj,'Properties');prop(obj,'string','Name',name);return obj
world=item(doc,'Workspace','Workspace');prop(world,'bool','StreamingEnabled','false')
lights=item(doc,'Lighting','Lighting')
s=item(doc,'StarterGui','StarterGui')
ui=item(s,'ScreenGui','MeerkatReview')
prop(ui,'bool','IgnoreGuiInset','true');prop(ui,'bool','ResetOnSpawn','false')
controller=item(ui,'LocalScript','Review');prop(controller,'ProtectedString','Source',(Q/'review.luau').read_text('utf-8'))
coat=item(controller,'ModuleScript','Carve');prop(coat,'ProtectedString','Source',(Q/'Carve.luau').read_text('utf-8'))
bank=item(controller,'Folder','Bank')
data=bd.fmt(book)
for i in range(0,len(data),95000):prop(item(bank,'StringValue',str(1+i//95000)),'string','Value',data[i:i+95000])
server=item(doc,'ServerScriptService','ServerScriptService')
s=item(server,'Script','StudioOnly');prop(s,'ProtectedString','Source','game:GetService("Players").CharacterAutoLoads=false\nlocal gui=game:GetService("StarterGui").MeerkatReview\nlocal function on(p) local pg=p:WaitForChild("PlayerGui") if not pg:FindFirstChild("MeerkatReview") then gui:Clone().Parent=pg end end\ngame.Players.PlayerAdded:Connect(on) for _,p in game.Players:GetPlayers() do task.spawn(on,p) end')

ET.ElementTree(doc).write(out,encoding='utf-8')
tree=ET.parse(out)
parts={int(e.find('Properties/string[@name="Name"]').text):e.find('Properties/string[@name="Value"]').text for e in tree.iter('Item') if e.get('class')=='StringValue'}
assert json.loads(''.join(parts[i+1] for i in range(len(parts))))==book
print(out,out.stat().st_size)
