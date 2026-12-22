from finalcheck import *
w=np.load(D+'weights.npy')
changes={
 '5769':dict(leg_fr=31,lower_fr=86,Atlas=8,ScapulaR=130),
 **{str(i):dict(chest=101,neck1=41,leg_fr=56,BladeR=57) for i in (7147,4298)},
 **{str(i):dict(chest=69,leg_fr=65,Atlas=27,ScapulaR=94) for i in (1668,1665)}}
ids=list(map(int,changes))
for i in ids:
 w[i]=0.
 for name,weight in changes[str(i)].items():w[i,idOf[name]]=weight/255.
json.dump(changes,open(D+'finalcheckweights.json','w'))
f=triangles(np.array(ids))
printtri("combined",f,w,n=4)
print("old")
printtri("baseline",f,np.load(D+'weights.npy'),n=4)
print('quantization')
for key in keys:
    idx=np.where([k[0]==key for k in tags])[0]
    p=np.frombuffer(decompress('z_'+key),dtype='<i2').reshape((-1,len(joints),6))/np.array([2000]*3+[10000]*3)
    m=np.array([P[n] for n in joints])
    R[idx]=axisrot(p[:,:,[3,5,4]]*[-1,1,1])
    T[idx]=m+p[:,:,[0,2,1]]*[-1,1,1]-np.einsum('nbij,bj->nbi',R[idx],m)
printtri("quantized",f,w,n=2)
