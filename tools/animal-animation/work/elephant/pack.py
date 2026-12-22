import ctypes as ct,base64,os,json,numpy as np
D=os.path.abspath('work/elephant')
lib=ct.CDLL(r'C:\Program Files\Git\ucrt64\bin\libzstd.dll')
def decompress(name):
 s=base64.b64decode(open(D+'/'+name+'.txt').read().strip())
 b=ct.create_string_buffer(1600000)
 r=lib.ZSTD_decompress(b,len(b),s,len(s))
 assert r>0,(r,name)
 return b.raw[:r]
def compress(data):
 b=ct.create_string_buffer(1700000)
 r=lib.ZSTD_compress(b,len(b),data,len(data),12)
 assert r>0 and r<len(b)
 return base64.b64encode(b.raw[:r]).decode()
if __name__=='__main__':
 info=json.load(open(D+'/guide.json'))
 for name,n,k in info['clips']+[('skin',0,0)]:
  data=decompress(name)
  if name=='skin': print(len(data))
  else: assert len(data)==(n+1)*40*12
  open(D+'/'+name+'.raw','wb').write(data)
 print('complete')
