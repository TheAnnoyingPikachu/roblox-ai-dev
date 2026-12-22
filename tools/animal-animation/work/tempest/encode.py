from pack import compress,D,np,json
g=json.load(open(D+'/guide.json'))
sizes={}
for k,n,_ in g['clips']:
 v=np.load(D+'/pose_'+k+'.npy')
 rot=v[:,:,3:]
 a=np.linalg.norm(rot,axis=2)
 mask=a>np.pi
 rot[mask]*=((a[mask]-np.pi*2)/a[mask])[:,None]
 sc=np.array([2000]*3+[10000]*3)
 q=np.rint(v*sc)
 assert np.max(abs(q))<32767,k
 data=compress(q.astype('<i2').tobytes())
 open(D+'/z_'+k+'.txt','w').write(data)
 sizes[k]=len(data)
print(json.dumps(sizes))
