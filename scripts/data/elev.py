import numpy as np,os,io,sys,pickle,time,concurrent.futures as cf,http.client,ssl,urllib.request
from PIL import Image
def dec(p):
    a=np.asarray(Image.open(p).convert('RGB')).astype(np.float32); return a[...,0]*256+a[...,1]+a[...,2]/256-32768
def fn(z,x,y): return f'tiles/{z}/{x}/{y}.png'
def get(t):
    p=fn(*t)
    if os.path.exists(p): return
    os.makedirs(os.path.dirname(p),exist_ok=True)
    for a in range(5):
        try:
            d=urllib.request.urlopen('https://s3.amazonaws.com/elevation-tiles-prod/terrarium/%d/%d/%d.png'%t,timeout=25).read()
            open(p+'.t','wb').write(d); os.replace(p+'.t',p); return
        except Exception as e: err=e; time.sleep(.3+a)
    print('fail',t,err)
def chunk(ts):
    with cf.ThreadPoolExecutor(24) as ex: list(ex.map(get,ts))
def fetch(ts):
    ts=[t for t in ts if not os.path.exists(fn(*t))]; print('to fetch',len(ts),flush=True)
    if ts:
        with cf.ProcessPoolExecutor(6) as ex: list(ex.map(chunk,[ts[i::48] for i in range(48)]))
def px(z,lon,lat):
    n=256*2**z; la=np.radians(lat); return (np.asarray(lon)+180)/360*n,(1-np.log(np.tan(la)+1/np.cos(la))/np.pi)/2*n
_c={}
def tile(z,x,y):
    k=(z,x,y)
    if k not in _c:
        if len(_c)>400: _c.clear()
        p=fn(z,x,y); _c[k]=dec(p) if os.path.exists(p) else np.zeros((256,256),np.float32)
    return _c[k]
def sample(z,lon,lat):
    "bilinear"
    X,Y=px(z,lon,lat); X=X-.5;Y=Y-.5; x0=np.floor(X).astype(int); y0=np.floor(Y).astype(int); fx=X-x0; fy=Y-y0; o=np.zeros(len(X))
    for dx,dy,w in((0,0,(1-fx)*(1-fy)),(1,0,fx*(1-fy)),(0,1,(1-fx)*fy),(1,1,fx*fy)):
        xi=x0+dx; yi=y0+dy; key=(xi//256)*100000+yi//256
        for k in np.unique(key):
            m=key==k; o[m]+=w[m]*tile(z,int(k//100000),int(k%100000))[yi[m]%256,xi[m]%256]
    return o
if __name__=='__main__':
    A=pickle.load(open('roads2.pkl','rb')); T=set()
    for r in A:
        for l in r['parts']:
            X,Y=px(11,l[:,0],l[:,1])
            for d in((-1,-1),(1,1)): T|=set(zip(((X+d[0])//256).astype(int).tolist(),((Y+d[1])//256).astype(int).tolist()))
    T=[(11,x,y) for x,y in T]; print(len(T)); a=time.time(); 
    T=[t for t in T if not os.path.exists(fn(*t))][:int(sys.argv[1])]; fetch(T); print(round(time.time()-a))
