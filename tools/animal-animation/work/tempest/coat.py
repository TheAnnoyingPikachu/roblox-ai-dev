from pack import *
import struct
p=np.load(D+'/orig.npz')['x'];w=np.load(D+'/skin_lid.npy')
o=bytearray()
for v,r in zip(p,w):
 a=[k for i in np.argsort(-r)[:4] for k in (i+1,int(round(r[i]*255)))]
 x,y,z=v
 xyz=np.floor(np.array([-100*x,100*z-422.837097,100*y])*20+.5).astype(int)
 o.extend(struct.pack('<hhh8B',*xyz,*a))
s=compress(bytes(o))
open(D+'/z_Coat.txt','w').write(s)
print(len(s))
