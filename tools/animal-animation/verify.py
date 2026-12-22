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
