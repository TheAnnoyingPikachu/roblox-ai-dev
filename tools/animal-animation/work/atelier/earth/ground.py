from source import *
d=Q/sys.argv[1]/k
p=np.load(d/'poses.npz');g=json.load(open(d/'rig.json'));s=np.load(d/'skin.npz')
x=s['x'];f=s['a'];w=p['weights'];names=list(g['P']);P=np.asarray(list(g['P'].values()))
poses=np.concatenate([p[n] for n in g['clips']]).astype('d')
stamps=[(n,i+1) for n in g['clips'] for i in range(len(p[n]))]
rot=check.matrix(poses[:,:,3:])
basis=np.concatenate(((x[:,None,:]-P[None,:,:])*w[:,:,None],w[:,:,None]),axis=2).reshape(len(x),-1)
m=np.concatenate([rot[:,:,2,:],poses[:,:,2:3]],axis=2).reshape(len(poses),-1)
z0=np.full(len(x),100.);at=np.zeros(len(x),int)
for i in range(0,len(m),160):
 z=m[i:i+160]@basis.T;l=z.min(0)
 at[l<z0]=i+z.argmin(0)[l<z0];z0=np.minimum(z0,l)
print('floor',z0.min(),(z0<-.0001).sum())
for i in np.argsort(z0)[:12]:
 print(i,stamps[at[i]],round(z0[i],5),x[i].round(3),[(names[a],round(w[i,a].item(),3)) for a in np.flatnonzero(w[i])])
if (d/'trouble.npz').exists():
 z=np.load(d/'trouble.npz')
 for i,j,mn in zip(z['ids'],z['times'],z['minimum']):print(i,stamps[j],round(mn,3),f[i],x[f[i]].mean(0).round(2))
np.savez(d/'floor.npz',low=z0,at=at)
