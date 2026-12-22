"""Pack atlas weights for a position-matched Roblox EditableMesh.
Original FBX vertices, including coincident seams, are retained in Blender.
Each distinct point gets one compact, order-independent Studio record.
"""
import json
from pathlib import Path
import numpy as np

HOME = Path(__file__).resolve().parent
PRECISION = 24
ROW = np.dtype([('point','<i2',3),('weights','u1',(4,2))])
assert ROW.itemsize == 14

def geometry(k):
    with np.load(HOME/k/'orig.npz') as f:
        return f['x']

def four(W):
    ids = np.argsort(-W, axis=1, kind='stable')[:, :4]
    values = np.take_along_axis(W, ids, axis=1)
    values = np.rint(255*values/values.sum(axis=1,keepdims=True)).astype(int)
    values[:,0] += 255-values.sum(axis=1)
    assert values.min()>=0 and values.max()<=255 and np.all(values.sum(axis=1)==255)
    return ids,values

def points(v):
    xyz=v[:,[0,2,1]]*[-100.,100.,100.]
    return xyz-(xyz.max(axis=0)+xyz.min(axis=0))*.5

def tags(xyz):
    return np.floor(xyz*PRECISION+.5).astype(np.int64)

def pack(k,P,W):
    """Return raw little-endian bytes. Bone references are 1-based positions in list(P)."""
    v=geometry(k)
    assert W.shape==(len(v),len(P)) and 0<len(P)<256
    assert np.isfinite(W).all() and W.min()>=0 and (np.count_nonzero(W,axis=1)<=4).all()
    assert np.max(np.abs(W.sum(axis=1)-1))<1.e-6
    xyz=points(v)
    unique,ix=np.unique(xyz,axis=0,return_index=True)
    q=tags(unique)
    assert np.abs(q).max()+2<32768 and len(np.unique(q,axis=0))==len(unique),k
    ids,values=four(W[ix])
    rows=np.empty(len(unique),dtype=ROW)
    rows['point']=q
    rows['weights'][:,:,0]=ids+1
    rows['weights'][:,:,1]=values
    return rows.tobytes()

def key(xyz):
    x,y,z=xyz.T
    return (x*65536+y)*65536+z

def verify(k,asset):
    from skin import fit
    P,parents,W=fit(k)
    v=geometry(k)
    xyz=points(v)
    assert np.max(abs(np.ptp(xyz,axis=0)-asset[4:7])) < .001
    assert list(P)[0]=='root' and len(parents)==len(P)-1
    order=list(P)
    assert all(order.index(parents[n])<i for i,n in enumerate(order) if i)
    raw=pack(k,P,W)
    rows=np.frombuffer(raw,dtype=ROW)
    loc=rows['point'].astype(np.int64)
    lookup=dict(zip(key(loc),range(len(loc))))
    assert len(lookup)==len(loc)
    decoded=np.zeros((len(rows),len(P)))
    data=rows['weights']
    np.put_along_axis(decoded,data[:,:,0].astype(int)-1,data[:,:,1]/255.,axis=1)
    assert np.max(abs(decoded.sum(1)-1))<1.e-7
    target=W
    # Imported float32 vertices can round into the next cell. Test shifts
    # in both directions, checking every duplicate against its shared row.
    for delta in (0.,-.0007,.0007):
        shifted=xyz.astype(np.float32).astype(float)+delta
        labels=tags(shifted)
        mapping=np.array([lookup.get(e,-1) for e in key(labels)])
        for i in np.flatnonzero(mapping<0):
            matches=np.flatnonzero(np.max(np.abs(loc-labels[i]),axis=1)<=1)
            err=loc[matches]-shifted[i]*PRECISION
            mapping[i]=matches[np.argmin(np.sum(err*err,axis=1))]
        assert len(np.unique(mapping))==len(lookup)
        assert np.max(abs(decoded[mapping]-target))<1.e-7,k
    return len(v),len(loc),len(raw)

if __name__=='__main__':
    portraits=json.loads((HOME/'portraits.json').read_text(encoding='utf-8-sig'))
    totals=np.zeros(3,dtype=int)
    for k,asset in sorted(portraits.items()):
        totals+=verify(k,asset)
    print('Verified',len(portraits),'portraits. Source points, unique records, raw bytes:',totals)
