from pathlib import Path
import sys,numpy as np,struct,json,xml.etree.ElementTree as ET,itertools,copy
Q=Path('work/atelier/qa5');D=Q.parent
sys.path.insert(0,str(D/'bridge'));import build as bd
k='rhino_earth';g=bd.config(k)
cache=Q/'bank.json'
if not cache.exists():cache.write_text(bd.fmt(bd.bank(k)[0]))
book=json.loads(cache.read_text());q=np.load(Q/'basalt.npz')
xyz=q['x'][:,[0,2,1]]*[-1,1,1];f=q['a'];n=len(xyz)
center=(xyz.min(0)+xyz.max(0))/2;other=copy.deepcopy(g)
other.update(texture='',size=np.ptp(xyz,axis=0).tolist(),center=center.tolist())
v=(xyz-center)*100
rec=np.zeros(n,dtype=bd.RECORD);rec['id']=np.arange(n);rec['uv'][:]=.5
surf=struct.pack('<III',n,n,len(f))+v.astype('<f4').tobytes()+rec.tobytes()+f.astype('<u2').tobytes()
book['B']=dict(config=other,surface=bd.compress(surf),skin=bd.compress(bd.skin(k,q['w'],n,g['names'])),color=bd.compress(q['c'].astype('u1').tobytes()))
# Correspondence shared by both render meshes. The original atlas is only used on A.
book['takes']=list(g['clips'])
z=np.load(D/k/'poses.npz')
book['lids']={s:np.round(z['blink_'+s],2).tolist() for s in book['takes'] if 'blink_'+s in z}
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
out=Path('outputs/Earth_Rhino_Review.rbxlx')
ET.ElementTree(doc).write(out,encoding='utf-8');ET.parse(out)
print(out,out.stat().st_size)
