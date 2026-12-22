"""Build an editor-only comparison package from the packed clip banks."""
from pathlib import Path
import base64, json, xml.etree.ElementTree as ET
from itertools import count
loc=Path(__file__).resolve().parent
keys=json.loads((loc/'queue.json').read_text())['active']
out=Path('outputs/Animal_Studies.rbxmx')
doc=ET.Element('roblox',version='4')
for s in ('null','nil'):ET.SubElement(doc,'External').text=s
ids=count(1)
def prop(node,kind,key,val):
 ET.SubElement(node.find('Properties'),kind,name=key).text=val
def item(root,kind,name,file=None):
 node=ET.SubElement(root,'Item',{'class':kind,'referent':'RBX'+str(next(ids))})
 ET.SubElement(node,'Properties')
 prop(node,'string','Name',name)
 if file:prop(node,'ProtectedString','Source',(loc/(file+'.luau')).read_text(encoding='utf-8-sig'))
 return node
def value(root,name,text):
 prop(item(root,'StringValue',name),'string','Value',text)
host=item(doc,'Script','AtlasRigReview','Host')
prop(host,'bool','Disabled','false')
gui=item(host,'ScreenGui','AnimalStudies')
prop(gui,'int','DisplayOrder','5100')
for name,flag in [('ResetOnSpawn','false'),('IgnoreGuiInset','true')]:prop(gui,'bool',name,flag)
item(gui,'RemoteFunction','Fetch')
ctl=item(gui,'LocalScript','Study','Study')
value(ctl,'Roster',json.dumps(keys,separators=(',',':')))
for n in ['Viewer','Panel','Coat','Fx']: item(ctl,'ModuleScript',n,n)
takes=item(host,'Folder','Takes')
for k in keys:
 raw=(loc/k/'preview.json').read_text()
 group=item(takes,'Folder',k)
 for index,i in enumerate(range(0,len(raw),95000),1):value(group,str(index),raw[i:i+95000])
ET.ElementTree(doc).write(out,encoding='utf-8')
t=ET.parse(out)
groups=t.findall('./Item/Item[@class="Folder"]/Item')
assert len(groups)==len(keys)
for k,f in zip(keys,groups):
 assert f.find('Properties/string[@name="Name"]').text==k
 raw=''.join(obj.text for obj in f.findall('Item/Properties/string[@name="Value"]'))
 assert raw==(loc/k/'preview.json').read_text()
 r=json.loads(raw)
 cf=json.loads(r.pop('config'))
 assert cf['k']==k and len(cf['clips'])==50 and set(cf['clips'])|{'skin'}==set(r)-{'surface'}
 for v in r.values():assert base64.b64decode(v,validate=True).startswith(bytes.fromhex('28b52ffd'))
print('Verified',out,out.stat().st_size,len(keys),'rigs',50*len(keys),'takes')
