import os
os.environ['OPENBLAS_NUM_THREADS']='1'
from ewqa import *
from pack import decompress
def chest():
    w=np.load(D+'weights.npy')
    for side in ('fl','fr'):
        rows=np.where(limbs[side]&main)[0]
        f=triangles(rows)
        ii,jj,kk=f.T
        A0=mag(np.cross(v[jj]-v[ii],v[kk]-v[ii]))*.5
        AF=A0.sum()
        N=[];A=[];E=[]
        for start in range(0,len(tags),220):
            F=slice(start,start+220)
            ar,dot,edlen,e,mh=evaltri(f,w,F)
            N.append(dot.astype('f'));A.append(ar.astype('f'));E.append(edlen.astype('f'))
        N=np.concatenate(N);A=np.concatenate(A);E=np.concatenate(E)
        D1=N<0
        flagged=(D1|(A<.4)|(A>1.65))
        stats=(flagged@A0)/AF
        areas=(D1@A0)/AF
        ff,ix=np.unravel_index(N.argmin(),N.shape)
        print('audit',side,len(tags),len(f),'flips',D1.sum(),'unique flipped triangles',np.sum(D1.any(0)),'maxflip%',100*areas.max(),'dot min',N.min(),'at',tags[ff], 'worst face', f[ix],'location',v[f[ix]].mean(0),'peak flag%',100*stats.max(),tags[stats.argmax()],'avg %',100*stats.mean(),'edges',E.min(),E.max(),flush=True)
        for key in keys:
            F=np.array([q[0]==key for q in tags])
            if stats[F].max()>.004 or areas[F].max()>0:
                print(key, 'peak flag%',round(float(stats[F].max()*100),3),'flips',D1[F].sum(),'peak frame',stats[F].argmax(),flush=True)
def tipData():
    n=idOf['TrunkTip']
    b=np.array(guide['bind'][n][1:])
    packed=np.frombuffer(decompress('z_flare'),dtype='<i2').reshape((-1,len(joints),6))
    f=packed[:,n,:]/np.array([2000]*3+[10000]*3)
    Rf=axisrot(f[:,None,3:])[:,0]
    origin=f[:,:3]+b
    rim=origin+Rf@np.array([.0,.748,.15])
    hit=guide['markers']['flare'][3]
    j=hit/guide['lens']['flare']*(len(rim)-1)
    print('flare',len(rim),j)
    for i in range(round(j)-4,round(j)+8):
        print(i, 'pivot',origin[i], 'rim',rim[i].round(5),'source',(rim[i]+[0,.7,-2.5]).round(5))
    print('entire charge',rim[:round(j)+1:5])
if __name__=='__main__':
    tipData()
    if 'audit' in sys.argv:chest()
