"""Hills printed in one green ink. The same arithmetic runs on the phone (InkRelief.swift) for the closer zooms."""
import numpy as np,elev,math,sys,os,sqlite3,io
from scipy.ndimage import gaussian_filter
from PIL import Image
INK=np.array([22,88,68.]); PAPER=np.array([255,255,255.])
def ink(h,z,lat):
    """h: meters on a grid twice as fine as 256 to a tile. Returns the amount of ink, 0 to 1."""
    mpp=40075016.7*math.cos(math.radians(lat))/(512*2**z); away=8-z
    ex=min(max(1.9*2**(away*.62),.75),16)
    def light(a,k): 
        gy,gx=np.gradient(a*(ex*k/mpp)); return (gx*.5+gy*.5+.70711)/np.sqrt(gx*gx+gy*gy+1)-.70711
    f=light(gaussian_filter(h,.7),1); w=light(gaussian_filter(h,4),1.5); b=light(gaussian_filter(h,14),2.2)
    s=.58*f+.34*w+.22*b
    above=np.clip(h/3000,0,1)
    i=.045+.05*above+np.where(s<0,1-np.exp(s*1.55),-s*.35)
    return np.clip(i,0,.86)
def color(i): return (PAPER+(INK-PAPER)*i[...,None]).clip(0,255).astype(np.uint8)
def lat_of(z,y): return math.degrees(math.atan(math.sinh(math.pi*(1-2*y/2**z))))
def xy(z,lon,lat): x,y=elev.px(z,lon,lat); return float(x)/256,float(y)/256
def region(z,box):
    x0,y0=xy(z,box[0],box[3]); x1,y1=xy(z,box[2],box[1]); return int(x0),int(y0),min(int(x1),2**z-1),min(int(y1),2**z-1)
def mosaic(z,x0,y0,x1,y1):
    "tiles x0..x1 of zoom z, from heights one zoom deeper, with one tile around"
    d=z+1; n=2**d; X=range(2*x0-1,2*x1+3); Y=range(2*y0-1,2*y1+3)
    elev.fetch([(d,x%n,y) for x in X for y in Y if 0<=y<n])
    M=np.zeros((len(Y)*256,len(X)*256),np.float32)
    for j,y in enumerate(Y):
        for i,x in enumerate(X):
            if 0<=y<n: M[j*256:j*256+256,i*256:i*256+256]=elev.tile(d,x%n,y)
    return np.maximum(M,0)
BOX={0:[(-180,-80,179.9,80)],1:[(-180,-80,179.9,80)],2:[(-180,-10,-20,80)],3:[(-180,0,-40,76)],4:[(-180,8,-48,74)],5:[(-130,20,-62,54),(-179,52,-128,72),(-162,17,-153,24)],6:[(-128,22.5,-64,51),(-170,55,-129,71.5),(-161,18,-154,23)],7:[(-126,24,-66,50),(-161,18,-154,23)]}
if __name__=='__main__':
    os.path.exists('hills.mbtiles') and os.remove('hills.mbtiles'); db=sqlite3.connect('hills.mbtiles'); db.executescript('create table metadata(name text,value text);create table tiles(zoom_level int,tile_column int,tile_row int,tile_data blob);create unique index i on tiles(zoom_level,tile_column,tile_row);')
    for k,v in dict(name='hills',format='jpg',minzoom='0',maxzoom='7',bounds='-180,-80,180,80',type='baselayer').items(): db.execute('insert into metadata values(?,?)',(k,v))
    tot=0
    for z,bs in BOX.items():
        done=set()
        for b in bs:
            x0,y0,x1,y1=region(z,b)
            for ys in range(y0,y1+1,8):
                ye=min(ys+7,y1); M=mosaic(z,x0,ys,x1,ye); I=ink(M,z,lat_of(z,(ys+ye+1)/2))[256:-256,256:-256]
                for y in range(ys,ye+1):
                    for x in range(x0,x1+1):
                        if (x,y) in done: continue
                        done.add((x,y)); t=I[(y-ys)*512:(y-ys)*512+512,(x-x0)*512:(x-x0)*512+512]; o=io.BytesIO(); Image.fromarray(color(t)).save(o,'JPEG',quality=78,subsampling=0 if z<6 else 2); tot+=len(o.getvalue())
                        db.execute('insert into tiles values(?,?,?,?)',(z,x,2**z-1-y,o.getvalue()))
        print(z,len(done),round(tot/1e6,1),'MB',flush=True)
    db.commit()
