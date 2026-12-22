"""Build the regular Jackal's preview weights. A row is three signed quantised
original mesh coordinates and four joint/weight byte pairs. The two trimmed toes
are deliberately keyed by their pre-edit coordinates. Extra rows follow edge order.
Run after a weight change. Skin.luau is checked, never rewritten here.
"""
from pathlib import Path
import base64, ctypes as ct, json, struct
import numpy as np
D=Path(__file__).resolve().parent
ORIGIN=273.693207
MESH_ID='83188924103977'
row=struct.Struct('<hhh8B')

def meshpos(p):
 return p[..., [0,2,1]]*[-100.,100.,100.]+[0.,-ORIGIN,0.]

def packed_hash(tag):
 x,y,z=map(int,tag)
 return (x*65536+y)*65536+z

def load():
 guide=json.loads((D/'guide.json').read_text(encoding='utf-8-sig'))
 original=np.load(D/'orig.npz');split=np.load(D/'split.npz')
 W=np.load(D/'weights.npy')
 P,F=original['x'],original['a'];V,T=split['x'],split['a'];E=split['edge']
 assert (len(P),len(F),len(E),len(V),len(T))==(6821,14036,328,7149,14690)
 assert W.shape==(len(V),len(guide['bind'])) and W.shape[1]==53
 assert np.isfinite(W).all() and W.min()>=0. and (W>0).sum(1).max()<=4
 assert np.abs(W.sum(1)-1).max()<1e-6
 assert np.array_equal(np.flatnonzero((P!=V[:len(P)]).any(axis=1)),[5865,6770])
 assert not np.isin(E,[5865,6770]).any()
 assert np.array_equal((P[E[:,0]]+P[E[:,1]])*.5,V[len(P):])
 return guide,P,F,V,T,E,W

def triangles(F,T,E,N):
 edge={tuple(sorted((int(a),int(b)))):N+j for j,(a,b) in enumerate(E)}
 assert len(edge)==len(E)
 cuts=[];rebuilt=[]
 for face in F:
  m=[edge.get(tuple(sorted((face[j],face[(j+1)%3])))) for j in range(3)]
  if all(x is None for x in m):
   rebuilt.append(face);continue
  assert m.count(None)==1
  p=(m.index(None)+2)%3
  i,j,k=map(int,np.roll(face,-p))
  h,l=m[p],m[(p-1)%3]
  rebuilt.extend(((i,h,l),(h,j,k),(h,k,l)))
  cuts.append((i,j,k,h,l))
 assert np.array_equal(T,np.array(rebuilt))
 assert len(cuts)==327 and len({tuple(sorted(t[:3])) for t in cuts})==327
 return cuts

def row_text(cuts):
 return '{\n'+''.join(' {'+','.join(str(j+1) for j in f)+'},\n' for f in cuts)+'}'

def meta(guide):
 src=json.loads((D/'orig.json').read_text(encoding='utf-8-sig'))
 order=[n for n,*p in guide['bind']]
 parents=guide['parents']
 extras={n:np.array(x)*100-[0,ORIGIN,0] for n,*x in guide['bind'] if n not in src and not n.startswith('Cuff_')}
 done=set(src);declarations=[];sequence=[]
 while extras:
  available=[n for n in extras if parents[n] in done]
  assert available
  for n in available:
   values=','.join('%.6f'%a for a in extras.pop(n))
   declarations.append(' '+n+'={"'+parents[n]+'",'+values+'},')
   done.add(n);sequence.append(n)
 def literal(rows):return '{'+','.join(json.dumps(v) for v in rows)+'}'
 return 'local spec={\n'+'\n'.join(declarations)+'\n}\nlocal createOrder='+literal(sequence)+'\nlocal order='+literal(order)

def check_faces(cuts,F,T,P,V):
 # Reconstruct a crossing triangle from all possible cyclic starts and both
 # windings. UVs are face-local, preserving splits on a shared geometric edge.
 lookup={tuple(sorted(r[:3])):r for r in cuts}
 assert len(lookup)==len(cuts)
 assert len({tuple(sorted(f)) for f in F})==len(F)
 assert len({tuple(sorted(f)) for f in T})==len(T)
 assert sum(tuple(sorted(f)) in lookup for f in F)==len(cuts)
 assert set(j for r in cuts for j in r[3:])==set(range(len(P),len(V)))
 for i,j,k,h,l in cuts:
  UV={i:np.array([.8,.3]),j:np.array([.1,.5]),k:np.array([.4,.8])}
  for f in [(i,j,k),(j,k,i),(k,i,j),(i,k,j),(j,i,k),(k,j,i)]:
   n=f.index(i);same=f[(n+1)%3]==j
   r=(n+1)%3 if same else (n+2)%3
   q=(n+2)%3 if same else (n+1)%3
   a,b,c=f[n],f[r],f[q]
   assert (a,b,c)==(i,j,k)
   u=np.array([UV[a],UV[b],UV[c],(UV[a]+UV[b])*.5,(UV[a]+UV[c])*.5])
   idx=np.array([[0,3,4],[3,1,2],[3,2,4]])
   if not same:idx=idx[:,[0,2,1]]
   def area(abc):
    d=abc[:,1]-abc[:,0];e=abc[:,2]-abc[:,0]
    return d[:,0]*e[:,1]-d[:,1]*e[:,0]
   assert np.allclose(area(u[idx]),np.array([.25,.5,.25])*(.27 if not same else -.27))
  assert np.allclose(V[h],(P[i]+P[j])*.5) and np.allclose(V[l],(P[i]+P[k])*.5)

def zstd(blob):
 # Same codec used in the other Studio previews. Verify decoding before export.
 lib=ct.CDLL(r'C:\Program Files\Git\ucrt64\bin\libzstd.dll')
 dest=ct.create_string_buffer(len(blob)*2)
 size=lib.ZSTD_compress(dest,len(dest),blob,len(blob),12)
 assert 0<size<len(dest)
 packed=dest.raw[:size]
 result=ct.create_string_buffer(len(blob))
 assert lib.ZSTD_decompress(result,len(result),packed,len(packed))==len(blob)
 assert result.raw==blob
 return base64.b64encode(packed)

def build():
 guide,P,F,V,T,E,W=load()
 cuts=triangles(F,T,E,len(P))
 check_faces(cuts,F,T,P,V)
 skin=(D/'Skin.luau').read_text(encoding='utf-8-sig')
 assert meta(guide) in skin and ('local cuts='+row_text(cuts)) in skin
 assert 'rbxassetid://'+MESH_ID in skin
 xyz=meshpos(np.concatenate([P,V[len(P):]]))
 tags=np.floor(xyz*20+.5).astype(int)
 assert abs(tags).max()<32768
 keys={packed_hash(t):i for i,t in enumerate(tags)}
 assert len(keys)==len(V)
 f32=np.floor(xyz.astype('f')*20+.5).astype(int)
 assert all(keys[packed_hash(t)]==i for i,t in enumerate(f32))
 raw=bytearray()
 for key,weights in zip(tags,W):
  z=np.argsort(-weights,kind='stable')[:4]
  q=np.rint(weights[z]*255).astype(int)
  q[0]+=255-q.sum()
  assert q.min()>=0 and q.max()<=255 and q.sum()==255
  raw.extend(row.pack(*key,*[j for col,value in zip(z,q) for j in (int(col)+1,int(value))]))
 assert len(raw)==len(V)*14
 for i,rec in enumerate(row.iter_unpack(raw)):
  assert keys[packed_hash(rec[:3])]==i and sum(rec[4::2])==255
  decoded=np.zeros(W.shape[1])
  for j,b in zip(rec[3::2],rec[4::2]):decoded[j-1]=b/255.
  assert np.max(np.abs(decoded-W[i]))<.004
 encoded=zstd(bytes(raw))
 (D/'z_Coat.txt').write_bytes(encoded)
 print(f'{len(keys)} unique hashes, {len(P)} bind rows, {len(E)} edge rows, {len(F)} -> {len(T)} faces')
 print(f'{len(cuts)} crossings x six winding/start orders, exact split.npz match, UV and weight checks passed')
 print(f'{len(raw)} decoded bytes, {len(encoded)} Base64 characters')
if __name__=='__main__':build()
