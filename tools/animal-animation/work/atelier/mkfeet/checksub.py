from audit import *
sys.path.insert(0,'work/atelier')
import densify
q=np.load(K/(sys.argv[1]+'.npz'))
w=q['weights'];p=dict(A);p['weights']=w
densify.densify(p,g,X)
z=np.vstack([p[k] for k in CS]);print('Dense',z.shape,flush=True)
fids=np.flatnonzero(X[:,2]<.142)
def feet(z):
 m=getM(z).astype('f')[:,:,2,:].reshape(len(z),-1)
 t=(np.column_stack((X[fids],np.ones(len(fids))))[:,None,:]*w[fids,:,None]).reshape(len(fids),-1).T.astype('f')
 print('min',np.min(m@t),flush=True)
feet(z)
if len(sys.argv)>2:
 import audit
 audit.L=[(k,round(1+j*(len(A[k])-1)/(len(p[k])-1),2)) for k in CS for j in range(len(p[k]))]
 res=val(F,X,w,z,True);out=dict(zip('f p ti E widths sh si ex ei'.split(),res))
 np.savez(K/'dense.npz',weights=w,**out)
