"""Package approved motion data for local Studio Play review. No network or Studio calls."""
from pathlib import Path
import os,sys,subprocess,ctypes as ct,ctypes.util as util
import argparse,itertools,json,hashlib,base64,re,struct,xml.etree.ElementTree as ET
import numpy as np

ROOT=Path(__file__).resolve().parent
D=ROOT.parent
WORKSPACE=D.parents[1]
KEYS=json.loads((D/'list.json').read_text())+['hydra']
OUT=WORKSPACE/'outputs'/'Rigify_Review.rbxmx'
CACHE=ROOT/'cache'
PORTRAITS=json.loads((D.parent/'atlas/portraits.json').read_text(encoding='utf-8-sig'))
MODULES=['Coat','Panel','Viewer']
RECORD=np.dtype([('id','<u2'),('uv','<f4',2)])
ZSTD=None
def getlib():
    global ZSTD
    if ZSTD is None:
        path=os.environ.get("ZSTD_DLL") or util.find_library('zstd') or r'C:\Program Files\Git\ucrt64\bin\libzstd.dll'
        ZSTD=ct.CDLL(path)
        for fn,args in [('ZSTD_compressBound',[ct.c_size_t]),('ZSTD_compress',[ct.c_void_p,ct.c_size_t,ct.c_void_p,ct.c_size_t,ct.c_int]),('ZSTD_decompress',[ct.c_void_p,ct.c_size_t,ct.c_void_p,ct.c_size_t])]:
            f=getattr(ZSTD,fn)
            f.argtypes=args
            f.restype=ct.c_size_t
    return ZSTD

def compress(raw):
    lib=getlib()
    out=ct.create_string_buffer(lib.ZSTD_compressBound(len(raw)))
    n=lib.ZSTD_compress(out,len(out),raw,len(raw),5)
    assert 0<n<=len(out)
    return base64.b64encode(out.raw[:n]).decode('ascii')

def inflate(data,size):
    lib=getlib()
    inp=base64.b64decode(data,validate=True)
    out=ct.create_string_buffer(size)
    assert lib.ZSTD_decompress(out,size,inp,len(inp))==size
    return out.raw

def fmt(a):
    return json.dumps(a,separators=(',',':'),ensure_ascii=True,allow_nan=False)

def game(p):
    return [-p[0],p[2],p[1]]

def readuv(source,blender):
    missing=[]
    for k in KEYS:
        path=CACHE/(k+'.npz')
        asset=source/('boss_hydra_forge.fbx' if k=='hydra' else 'creature_'+k+'_forge.fbx')
        if path.is_file():
            with np.load(path) as data:
                if not asset.exists() or data['digest'].item()==hashlib.sha256(asset.read_bytes()).hexdigest():continue
        assert asset.is_file(),asset
        missing.append(k)
    if missing:
        subprocess.run([str(blender),'-b','-t','2','--factory-startup','--disable-autoexec','--python-exit-code','12','-P',str(ROOT/'uv.py'),'--',str(source),*missing],check=True)

def geometry(k,cfg):
    """Interpolate UVs along the source face's own edge, keeping split charts distinct."""
    with np.load(CACHE/(k+'.npz')) as source, np.load(D/k/'skin.npz') as mesh:
        corners=source['uv']
        edges=mesh['edges'];xyz=mesh['x'];faces=mesh['a'];origin=mesh['src']
        n=len(source['x'])
        assert len(xyz)==n+len(edges)
        assert np.allclose(xyz[:n],source['x'],atol=1e-6,rtol=0),k
        if len(edges):
            assert np.allclose(xyz[n:],xyz[edges].mean(1),atol=1e-6,rtol=0),k
        ref=source['a'][origin];uv=corners[origin]
    assert len(faces)==len(ref) and faces.min()>=0 and faces.max()<len(xyz)
    assert len(faces)<20000 and len(xyz)<60000
    assert np.all(np.diff(np.sort(faces,axis=1),axis=1)>0),k
    rows=np.arange(len(faces))[:,None]
    split=faces>=n
    def sample(end):
        ids=faces.copy()
        if split.any():ids[split]=edges[faces[split]-n,end]
        which=ids[:,:,None]==ref[:,None,:]
        assert which.any(axis=2).all(),k
        return uv[rows,which.argmax(axis=2)]
    values=(sample(0)+sample(1))*.5
    values[:,:,1]=1-values[:,:,1]
    assert np.isfinite(values).all()
    v=(xyz[:,[0,2,1]]*[-1.,1.,1.]-np.array(cfg['center']))*100.
    assert np.allclose(np.ptp(v,axis=0),np.array(cfg['size'])*100,atol=.0008,rtol=0),k
    assert np.max(abs(v.min(axis=0)+v.max(axis=0)))<.001,k
    corners=np.column_stack((faces.ravel(),values.reshape(-1,2)))
    distinct,indices=np.unique(corners,axis=0,return_inverse=True)
    assert len(distinct)<65536
    records=np.empty(len(distinct),dtype=RECORD)
    records['id']=distinct[:,0]
    records['uv']=distinct[:,1:]
    header=struct.pack('<III',len(v),len(records),len(faces))
    surface=header+v.astype('<f4').tobytes()+records.tobytes()+indices.astype('<u2').tobytes()
    assert len(surface)==12+12*len(v)+10*len(records)+6*len(faces)
    # Decode the exact offsets consumed by Coat.restore.
    packed=np.frombuffer(surface,RECORD,count=len(records),offset=12+12*len(v))
    indices=np.frombuffer(surface,'<u2',offset=12+12*len(v)+10*len(records)).reshape(-1,3)
    assert np.array_equal(packed['id'][indices],faces)
    assert np.array_equal(packed['uv'][indices],values)
    return surface,len(v),len(faces),len(edges)

def skin(k,w,n,order):
    """Eight bytes per generated vertex, independent of spatial coincidence."""
    assert w.shape==(n,len(order)) and len(order)<256
    assert np.isfinite(w).all() and w.min()>=0 and np.max(abs(w.sum(1)-1))<1e-5
    assert np.max((w>0).sum(1))<=4
    ids=np.argsort(-w,axis=1,kind='stable')[:,:4]
    v=np.take_along_axis(w,ids,axis=1)
    q=np.rint(v*255).astype(int)
    q[:,0]+=255-q.sum(axis=1)
    assert q.min()>=0 and q.max()<=255 and np.max(abs(q/255.-v))<=2/255.
    data=np.empty((len(ids),4,2),dtype='u1')
    data[:,:,0]=ids+1
    data[:,:,1]=q
    return data.tobytes()

def config(k):
    g=json.loads((D/k/'rig.json').read_text(encoding='utf-8-sig'))
    P=g['P'];names=list(P);par=g['parents']
    assert len(g['clips'])==50 and names[0]=='root'
    assert len(names)==len(par)+1 and all(par[n] in names[:i] for i,n in enumerate(names) if i)
    assert 'Jaw' in names
    for d in ['fl','fr','bl','br']:
        if 'foot_'+d not in names:continue
        chain=['leg_'+d,'lower_'+d,('Wrist_' if d.startswith('f') else 'Hock_')+d,'foot_'+d,'Toe_'+d]
        assert all(par[y]==x for x,y in zip(chain,chain[1:]))
    if k=='hydra':
        # Retrieve the boss material from the local portrait at preview time.
        texture=''
        assert set(['Jaw','lJaw','rJaw','head','lhead','rhead']).issubset(P)
    else:
        texture=PORTRAITS[k][10]
        assert re.fullmatch(r'rbxassetid://[1-9]\d+',texture),k
    size=g['bounds']
    return dict(k=k,texture=texture,names=names,parents=par,center=game(g['center']),pivots=[game(i) for i in P.values()],size=[size[0],size[2],size[1]],clips=g['clips'],markers=g['markers'],book=g['book'],speeds=g['speeds'],precision=19000/max(size))

def bank(k,restore=None):
    cfg=config(k)
    out={'config':fmt(cfg)}
    if restore:assert restore['config']==out['config']
    def put(key,raw):
        if restore:
            assert inflate(restore[key],len(raw))==raw,(k,key)
        else:
            out[key]=compress(raw)
    raw,n,nf,ne=geometry(k,cfg)
    put('surface',raw)
    with np.load(D/k/'poses.npz') as data:
        put('skin',skin(k,data['weights'],n,cfg['names']))
        count=0
        for take,(label,duration) in cfg['clips'].items():
            a=data[take].astype('d')
            count+=len(a)
            assert a.shape==(round(duration*24)+1,len(cfg['names']),7),(k,take,a.shape)
            assert np.isfinite(a).all()
            assert np.max(abs(np.linalg.norm(a[:,:,3:],axis=2)-1))<1e-5
            x=a[:,:,[0,2,1,3,4,6,5]]
            x[:,:,:3]*=np.array([-1.,1.,1.])*cfg['precision']
            x[:,:,3:]*=[30000,-30000,30000,30000]
            x=np.rint(x)
            assert abs(x).max()<=32767,(k,take,abs(x).max())
            x=x.astype('<i2')
            z=np.diff(x,axis=0,prepend=np.zeros_like(x[:1]))
            raw=z.transpose(1,2,0).tobytes()
            # Same signed wrap and memory layout as the viewer.
            rows=np.frombuffer(raw,'<i2').reshape(len(cfg['names']),7,len(a)).transpose(2,0,1)
            assert np.array_equal(rows.cumsum(0,dtype='<i2'),x),(k,take)
            put(take,raw)
    return out,(n,nf,ne,count)

def write(staged):
    assert len(KEYS)==len(set(KEYS))==40
    ids=itertools.count(1)
    doc=ET.Element('roblox',version='4')
    for s in ['null','nil']:ET.SubElement(doc,'External').text=s
    def prop(obj,kind,key,v):
        ET.SubElement(obj.find('Properties'),kind,name=key).text=v
    def item(parent,kind,name,file=None):
        obj=ET.SubElement(parent,'Item',{'class':kind,'referent':'RBX'+str(next(ids))})
        ET.SubElement(obj,'Properties')
        prop(obj,'string','Name',name)
        if file:prop(obj,'ProtectedString','Source',(ROOT/(file+'.luau')).read_text(encoding='utf-8-sig'))
        return obj
    def value(parent,name,v):
        prop(item(parent,'StringValue',name),'string','Value',v)
    host=item(doc,'Script','AtelierMotionReview','Host')
    prop(host,'bool','Disabled','false')
    gui=item(host,'ScreenGui','AtelierMotionScreen')
    prop(gui,'int','DisplayOrder','5110')
    prop(gui,'bool','ResetOnSpawn','false')
    prop(gui,'bool','IgnoreGuiInset','true')
    item(gui,'RemoteFunction','Fetch')
    ctl=item(gui,'LocalScript','Study','Study')
    value(ctl,'Roster',fmt(KEYS))
    for key in MODULES:item(ctl,'ModuleScript',key,key)
    banks=item(host,'Folder','Takes')
    for k in KEYS:
        parts=item(banks,'Folder',k)
        data,counts=bank(k)
        raw=fmt(data)
        for j,i in enumerate(range(0,len(raw),95000),1):value(parts,str(j),raw[i:i+95000])
        print('PACK',k,*counts,'bytes',len(raw),flush=True)
    ET.ElementTree(doc).write(staged,encoding='utf-8')

def verify(file):
    tree=ET.parse(file)
    def key(obj):return obj.find('Properties/string[@name="Name"]').text
    host=tree.find('Item')
    assert key(host)=='AtelierMotionReview'
    gui=host.find('Item[@class="ScreenGui"]')
    assert key(gui)=='AtelierMotionScreen'
    ctl=gui.find('Item[@class="LocalScript"]')
    assert json.loads(ctl.find('Item[@class="StringValue"]/Properties/string[@name="Value"]').text)==KEYS
    assert sorted([key(m) for m in ctl.findall('Item[@class="ModuleScript"]')])==sorted(MODULES)
    for obj in tree.iter('Item'):
        src=obj.find('Properties/ProtectedString[@name="Source"]')
        if src is None:continue
        name='Host' if obj is host else key(obj)
        assert src.text==(ROOT/(name+'.luau')).read_text(encoding='utf-8-sig')
        assert 'fx' not in src.text.lower()
        if name=='Host':assert 'IsStudio()' in src.text and 'GetAttribute("Admin")' in src.text
        if name=='Study':assert 'AtelierMotionButton' in src.text and ',-81,0,146)' in src.text
    groups=host.findall('Item[@class="Folder"]/Item[@class="Folder"]')
    assert [key(g) for g in groups]==KEYS
    totals=np.zeros(4,dtype='i8')
    for g in groups:
        k=key(g)
        nodes=g.findall('Item[@class="StringValue"]')
        d={int(key(o)):o.find('Properties/string[@name="Value"]').text for o in nodes}
        assert len(d)==len(nodes) and max(map(len,d.values()))<=95000
        data=json.loads(''.join(d[i+1] for i in range(len(nodes))))
        cfg=json.loads(data['config'])
        assert cfg['k']==k and len(cfg['clips'])==50 and set(data)==set(cfg['clips'])|{'config','skin','surface'}
        _,counts=bank(k,restore=data)
        totals+=counts
    print('VERIFIED',len(groups),'models',50*len(groups),'takes',totals[0],'vertices',totals[1],'triangles',totals[2],'support vertices',totals[3],'sampled poses',file.stat().st_size,'bytes',flush=True)

if __name__=='__main__':
    from shutil import which
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--blender',default=which('blender') or r'C:\Program Files\Blender Foundation\Blender 5.2\blender.exe')
    parser.add_argument('--assets',type=Path,default=WORKSPACE.parent/'new-chat-4/integration/assets/stations')
    parser.add_argument('--verify-only',action='store_true')
    parser.add_argument('--update',action='store_true',help='Rewrite only the previously generated Rigify_Review.rbxmx after verification.')
    args=parser.parse_args()
    if not __debug__:raise RuntimeError('Validation requires Python assertions to be enabled.')
    if not args.verify_only and OUT.exists() and not args.update:raise FileExistsError(OUT)
    readuv(args.assets.resolve(),args.blender)
    if args.verify_only:verify(OUT)
    else:
        stage=ROOT/'Rigify_Review.staged'
        write(stage)
        verify(stage)
        OUT.parent.mkdir(exist_ok=True,parents=True)
        if args.update:stage.replace(OUT)
        else:stage.rename(OUT)
        print(OUT)


