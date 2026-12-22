from finalcheck import *
n=idOf['TrunkTip']
b=np.array(guide['bind'][n][1:])
packed=np.frombuffer(decompress('z_flare'),dtype='<i2').reshape((-1,len(joints),6))
f=packed[:,n,:]/np.array([2000]*3+[10000]*3)
Rf=axisrot(f[:,None,3:])[:,0]
origin=f[:,:3]+b
rim=origin+Rf@np.array([.0,.748,.15])
hit=guide['markers']['flare'][3]
j=hit/guide['lens']['flare']*(len(rim)-1)
def smooth(a):
 x=np.clip(a,0,1)
 return x*x*(3.-2*x)
w=np.load(D+'weights.npy')
F=np.array([i for i,k in enumerate(tags) if k[0]=='flare'])
t=(np.arange(len(F))*.5)/24
tr=skin(np.where(trunk)[0],w,F)[:,:,[0,2,1]]*[-1,1,1]
tu=skin(np.where(tusks)[0],w,F)[:,:,[0,2,1]]*[-1,1,1]

power=smooth((t-.48)/.90)
u=np.clip((t-hit)/.68,0,1)
r=(.18+1.27*power)*(.95+.05*np.cos((t-hit)*17))*(1-.26*u)
grab=rim+np.array([t*0,.7*power,-2.50+t*0]).T
lift=smooth((t-.93)/.2)
center=grab*lift[:,None]+(1-lift[:,None])*np.array([-.08,1.4,-12.9])
center[:,1]=np.maximum(center[:,1],r*1.45+.08)
launch=np.array([-.062,9.320348,-14.431274])
release_error=np.linalg.norm(launch-center[round(j)])
flight=np.array([0*t,1.8*u-5.2*u**2,-13.8*u]).T
center[t>hit]=flight[t>hit]+launch
ft=mag(tr-center[:,None,:]).min(1)-r*1.45
fu=mag(tu-center[:,None,:]).min(1)-r*1.45
d=np.where((t>=.30)&(t<=hit+.68))[0]
floor=center[:,1]-r*1.45
print('Titan Orb release error',release_error,'clearance trunk, tusks and floor',ft[d].min(),fu[d].min(),floor[d].min())
assert release_error<1e-6 and ft[d].min()>0 and fu[d].min()>0 and floor[d].min()>0
