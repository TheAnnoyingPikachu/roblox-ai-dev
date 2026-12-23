from audit import *
q=np.load(K/(sys.argv[1]+'.npz'));w=q['weights']
rows=np.flatnonzero(abs(w-quant(W)).max(1)>1e-6)
assert (w>1e-7).sum(1).max()<=4 and np.max(abs(w.sum(1)-1))<1e-7
assert np.max(X[rows,2])<1.8
np.savez(K/(sys.argv[2]+'.npz'),rows=rows,updated=w[rows],names=names)
print(len(rows),abs(W[rows]-w[rows]).max(),X[rows].min(0),X[rows].max(0))
print(q['p'].min(),q['sh'].min(),q['ex'].max(),(q['ex']>2).sum())