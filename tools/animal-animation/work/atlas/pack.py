from pathlib import Path
import json,sys,numpy as np,ctypes as ct,base64,coat
D=Path(__file__).resolve().parent
lib=ct.CDLL(r'C:\Program Files\Git\ucrt64\bin\libzstd.dll')
def compress(data):
 b=ct.create_string_buffer(2*len(data)+16384)
 r=lib.ZSTD_compress(b,len(b),data,len(data),7)
 assert 0<r<len(b)
 u=ct.create_string_buffer(len(data))
 assert lib.ZSTD_decompress(u,len(data),b.raw[:r],r)==len(data)
 assert u.raw==data
 return base64.b64encode(b.raw[:r]).decode()
def game(p):return [-p[0],p[2],p[1]]
def pack(k):
 d=D/k
 g=json.load(open(d/'rig.json'))
 P=g['P'];J=len(P)
 data=np.load(d/'poses.npz')
 portraits=json.load(open(D/'portraits.json'))
 size=g['bounds'];config=dict(k=k,asset=portraits.get(k),names=list(P),parents=g['parents'],center=game(g['center']),pivots=[game(i) for i in P.values()],size=[size[0],size[2],size[1]],clips=g['clips'],markers=g['markers'],book=g['book'],speeds=g['speeds'])
 out={'skin':compress(coat.pack(k,P,data['weights']))}
 # wxyz rotation and world XYZ position, delta coded separately per bone axis
 scale=19000/max(size)
 config['precision']=scale
 for name in g['clips']:
  a=data[name].astype('d')
  p=a[:,:,:3][:,:,[0,2,1]]*[-1,1,1]
  q=a[:,:,[3,4,6,5]]*[1,-1,1,1]
  x=np.concatenate((p*scale,q*30000),axis=2).round()
  assert abs(x).max()<=32767,(k,name,abs(x).max())
  x=x.astype('<i2')
  z=np.diff(x,axis=0,prepend=np.zeros_like(x[:1]))
  assert np.all(np.cumsum(z,axis=0,dtype='<i2')==x)
  out[name]=compress(z.transpose(1,2,0).tobytes())
  assert len(out[name])<199999
 out['config']=json.dumps(config,separators=(',',':'))
 assert max(map(len,out.values()))<199999
 if (d/'surface.bin').exists():out['surface']=compress((d/'surface.bin').read_bytes())
 s=json.dumps(out,separators=(',',':'))
 (d/'preview.json').write_text(s)
 print(k,len(s),max(map(len,out.values())),flush=True)
if __name__=='__main__':
 for k in sys.argv[1:]:pack(k)
