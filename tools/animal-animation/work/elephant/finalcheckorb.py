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
for s in (.3,.66,.78,.86):
 power=smooth((t-s)/(1.38-s))
 r=(.18+1.27*power)*(.95+.05*np.cos((t-hit)*17))
 center=rim+np.array([t*0,.7*power,-.38-2.12*power]).T
 center[:,1]=np.maximum(center[:,1],r*1.45+.08)
 ft=mag(tr-center[:,None,:]).min(1)-r*1.15
 fu=mag(tu-center[:,None,:]).min(1)-r*1.15
 d=np.where((t>=.31)&(t<=hit+.001))[0]
 print(s,'trunk',ft[d].min(),'at',t[d][ft[d].argmin()],'tusk',fu[d].min(),'at',t[d][fu[d].argmin()])
 print('times',np.c_[t[d][::5],ft[d][::5],fu[d][::5],center[d][::5,1],r[d][::5]].round(2))
