"""Offline inventory and structural checks for the preview assets."""
from pathlib import Path
from hashlib import sha256
import ast, base64, json, xml.etree.ElementTree as ET
T=Path(__file__).resolve().parent
D=T.parents[1]/'assets/animal-animation'
for row in (D/'SHA256SUMS').read_text().splitlines():
    digest,name=row.split('  ',1)
    assert sha256((D/name).read_bytes()).hexdigest()==digest,name
for p in T.rglob('*.py'):
    ast.parse(p.read_text(encoding='utf-8'),filename=p.name)
for name,d in {'SunLion_Step5':'step5','Hurricane_Cheetah_StormEye':'tempest','Jackal':'jackal','Elephant':'elephant'}.items():
    f=D/'blender'/(name+'.blend')
    assert f.stat().st_size>1000000
    tree=ET.parse(D/'studio'/(name+'.rbxmx'))
    items={}
    for obj in tree.iter('Item'):
        key=obj.find('Properties/string[@name="Name"]').text
        code=obj.find('Properties/ProtectedString')
        if code is not None:
            label='Host' if obj.get('class')=='Script' else key
            src=(T/'viewers'/name/(label+'.luau')).read_text(encoding='utf-8')
            assert code.text.strip()==src.strip(),key
            if label=='Host':assert 'IsStudio' in src and 'Admin' in src
        if obj.get('class')=='StringValue':
            assert key not in items
            items[key]=obj.find('Properties/string[@name="Value"]').text
    bank=json.loads((T/'work'/d/'bank.json').read_text())
    assert len(bank)==50
    for k in [*bank,'Coat']:
        blob=base64.b64decode(items.pop(k)+items.pop(k+'_B',''),validate=True)
        assert len(blob)>32,(k,len(blob))
    assert not items
    print(f'{name}: {len(bank)} animations + skin, source matches package')

# Full roster. Read each bank with the standard library so verification does
# not depend on an installed copy of Blender, Roblox Studio or NumPy.
import zipfile
atlas=T/'work/atlas'
q=json.loads((atlas/'queue.json').read_text())
keys=q['active']+q['inactive']
assert len(keys)==len(set(keys))==51
skinned=ET.parse(D/'studio/Animal_Studies.rbxmx')
for obj in skinned.iter('Item'):
    source=obj.find('Properties/ProtectedString')
    if source is not None:
        label='Host' if obj.get('class')=='Script' else obj.find('Properties/string[@name="Name"]').text
        assert source.text.strip()==(atlas/(label+'.luau')).read_text(encoding='utf-8-sig').strip(),label
        if label=='Host':assert 'IsStudio' in source.text and 'Admin' in source.text
groups=skinned.findall('./Item/Item[@class="Folder"]/Item')
assert len(groups)==len(q['active'])==39
frames=0
for i,k in enumerate(keys):
    folder=atlas/k
    data=json.loads((folder/'rig.json').read_text())
    checks=json.loads((folder/'checks.json').read_text())
    assert checks['animal']==k and checks['actions']==50 and checks['largest_gap'][0]<.0001
    frames+=checks['frames']
    clips=set(data['clips'])
    assert len(clips)==50
    for name in ['poses','orig']:
        with zipfile.ZipFile(folder/(name+'.npz')) as z:
            assert z.testzip() is None
            if name=='poses':
                assert {n+'.npy' for n in clips|{'blink_'+c for c in clips}|{'weights'}}==set(z.namelist())
    if i>=len(groups):continue
    group=groups[i]
    assert group.find('Properties/string[@name="Name"]').text==k
    chunks={int(node.find('Properties/string[@name="Name"]').text):node.find('Properties/string[@name="Value"]').text for node in group.findall('Item')}
    bank=json.loads(''.join(chunks[j+1] for j in range(len(chunks))))
    config=json.loads(bank.pop('config'))
    assert config['k']==k and set(config['clips'])==clips and (set(bank)-{'surface'})==(clips|{'skin'})
    for enc in bank.values():assert base64.b64decode(enc,validate=True).startswith(bytes.fromhex('28b52ffd'))
print(f'{len(keys)} new editable action banks, {len(groups)} Studio previews and {frames:,} checked frames')
