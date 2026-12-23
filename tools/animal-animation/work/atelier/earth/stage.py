from pathlib import Path
import sys,numpy as np,struct,json,xml.etree.ElementTree as ET,itertools,copy
Q=Path('work/atelier/earth');D=Q.parent
sys.path.insert(0,str(D/'bridge'));import build as bd
k='rhino_earth';g=bd.config(k)
book=json.loads((D/'qa5'/'bank.json').read_text())
prev=json.loads(book['config'])
assert prev['texture']==g['texture']
bd.D=Q/'intermediate'
b=bd.config(k);assert b['names']==prev['names'] and b['clips']==prev['clips'] and b['pivots']==prev['pivots'] and b['markers']==prev['markers']
p=bd.D/k;z=np.load(p/'poses.npz');w=z['weights']
with np.load(D/'bridge/cache/rhino_earth.npz') as s:x=s['x'];faces=s['a'];uv=s['uv'].copy()
assert len(x)==len(w)==7617 and len(faces)==13778
lids=json.load(open(Q/'lids.json'));shapes=[]
for lid in lids:
 a=np.array(lid['a'])+len(x);frames=np.array(lid['points']);shapes.append(frames)
 faces=np.vstack([faces,a]);x=np.vstack([x,frames[0]]);uv=np.vstack([uv,lid['uv']])
 anchors=np.zeros((len(frames[0]),len(b['names'])));anchors[:,b['names'].index('head')]=1.;w=np.vstack([w,anchors])
def studio_coord(x):return (x[...,[0,2,1]]*[-1,1,1]-np.array(b['center']))*100
lids3d=studio_coord(np.concatenate(shapes,axis=1)).astype('<f4')
v=studio_coord(x);uv[:,:,1]=1-uv[:,:,1]
distinct,indices=np.unique(np.column_stack((faces.ravel(),uv.reshape(-1,2))),axis=0,return_inverse=True)
records=np.empty(len(distinct),dtype=bd.RECORD);records['id']=distinct[:,0];records['uv']=distinct[:,1:]
assert len(v)<60000 and len(faces)<20000 and len(records)<65536
surf=struct.pack('<III',len(v),len(records),len(faces))+v.astype('<f4').tobytes()+records.tobytes()+indices.astype('<u2').tobytes()
B=dict(config=b,surface=bd.compress(surf),skin=bd.compress(bd.skin(k,w,len(v),b['names'])),eye=bd.compress(lids3d.tobytes()),body=7617)
book['takes']=list(g['clips'])
book['lids']={}
for take in book['takes']:
 a=z[take].astype('d')
 x=a[:,:,[0,2,1,3,4,6,5]]
 x[:,:,:3]*=np.array([-1.,1.,1.])*b['precision']
 x[:,:,3:]*=[30000,-30000,30000,30000]
 x=np.rint(x)
 assert abs(x).max()<=32767
 x=x.astype('<i2')
 delta=np.diff(x,axis=0,prepend=np.zeros_like(x[:1]))
 raw=delta.transpose(1,2,0).tobytes()
 B[take]=bd.compress(raw)
 rows=np.frombuffer(bd.inflate(B[take],len(raw)),'<i2').reshape(len(b['names']),7,len(a)).transpose(2,0,1)
 assert np.array_equal(rows.cumsum(0,dtype='<i2'),x)
 book['lids'][take]=np.round(z['blink_'+take].astype(float).clip(0,1),4).tolist()
book['B']=B
ids=itertools.count(1);doc=ET.Element('roblox',version='4')
for s in ['null','nil']:ET.SubElement(doc,'External').text=s
def prop(obj,kind,key,v):ET.SubElement(obj.find('Properties'),kind,name=key).text=str(v)
def item(parent,kind,name):
 obj=ET.SubElement(parent,'Item',{'class':kind,'referent':'RBX'+str(next(ids))})
 ET.SubElement(obj,'Properties');prop(obj,'string','Name',name);return obj
world=item(doc,'Workspace','Workspace');prop(world,'bool','StreamingEnabled','false')
lights=item(doc,'Lighting','Lighting')
s=item(doc,'StarterGui','StarterGui')
ui=item(s,'ScreenGui','RhinoReview')
prop(ui,'bool','IgnoreGuiInset','true');prop(ui,'bool','ResetOnSpawn','false')
controller=item(ui,'LocalScript','Review');prop(controller,'ProtectedString','Source',(Q/'review.luau').read_text('utf-8'))
coat=item(controller,'ModuleScript','Carve');prop(coat,'ProtectedString','Source',(Q/'Carve.luau').read_text('utf-8'))
bank=item(controller,'Folder','Bank')
data=bd.fmt(book)
for i in range(0,len(data),95000):prop(item(bank,'StringValue',str(1+i//95000)),'string','Value',data[i:i+95000])
server=item(doc,'ServerScriptService','ServerScriptService')
s=item(server,'Script','StudioOnly');prop(s,'ProtectedString','Source','game:GetService("Players").CharacterAutoLoads=false\nlocal gui=game:GetService("StarterGui").RhinoReview\nlocal function on(p) local pg=p:WaitForChild("PlayerGui") if not pg:FindFirstChild("RhinoReview") then gui:Clone().Parent=pg end end\ngame.Players.PlayerAdded:Connect(on) for _,p in game.Players:GetPlayers() do task.spawn(on,p) end')
out=Path('outputs/Earth_Rhino_Rigify.rbxlx')
ET.ElementTree(doc).write(out,encoding='utf-8');ET.parse(out)
print(out,out.stat().st_size)
