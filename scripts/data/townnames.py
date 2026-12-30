"""One plain name for each town: "Harrison" and not "Town/Village of Harrison", "Kamiah" and not "Kamiah / qemyexp". In the lists, on the road pages and inside the map file."""
import json,re,zlib,gzip,sqlite3,sys,shutil
D='/home/user/mileway/Mileway/Resources/Data/'; M='/home/user/mileway/Mileway/Resources/Map/atlas.mbtiles'
raw=lambda b:(lambda c:c.compress(b)+c.flush())(zlib.compressobj(9,zlib.DEFLATED,-15))
def town(n):
    n=n.split(' / ')[0]; n=re.sub(r'^(Town/Village of |Village/|Borough of )','',n); n=re.sub(r' (Borough|CDP)$','',n)
    n={'Lower':'Lower Township','Blue Eye, MO':'Blue Eye'}.get(n,n)
    return re.sub(r'^(Wolf Point|Poplar|Busby|Brockton) District$',r'\1',n).replace("'",'’')
def varint(b,i):
    s=v=0
    while 1:
        x=b[i]; i+=1; v|=(x&127)<<s; s+=7
        if x<128: return v,i
def enc(v):
    o=bytearray()
    while v>127: o.append(v&127|128); v>>=7
    o.append(v); return bytes(o)
def fields(b):
    i=0
    while i<len(b):
        k,j=varint(b,i); w=k&7
        if w==2: n,j=varint(b,j); yield k,b[j:j+n]; i=j+n
        elif w==0: v,j=varint(b,j); yield k,v; i=j
        else: n=8 if w==1 else 4; yield k,b[j:j+n]; i=j+n
def pack(k,v): return enc(k)+(enc(len(v))+v if k&7==2 else enc(v) if k&7==0 else v)
def tile(b):
    c=0; out=[]
    for k,v in fields(b):
        if k>>3==3:
            L=list(fields(v)); name=next(x for q,x in L if q>>3==1)
            if name==b'places':
                N=[]
                for q,x in L:
                    if q>>3==4:
                        V=[(a,town(y.decode()).encode() if a>>3==1 else y) for a,y in fields(x)]; y=b''.join(pack(*p) for p in V)
                        if y!=x: c+=1; x=y
                    N.append((q,x))
                v=b''.join(pack(*p) for p in N)
        out.append(pack(k,v))
    return b''.join(out),c
if __name__=='__main__':
    T=json.load(open(D+'towns.json')); n=0
    for t in T: n+=town(t[0])!=t[0]; t[0]=town(t[0])
    json.dump(T,open(D+'towns.json','w'),separators=(',',':'),ensure_ascii=False); print('towns',n)
    I=json.load(open(D+'roads.json')); o=bytearray(); n=0
    for r in I:
        f=f"detail_json/{r['id']}.json"; d=json.load(open(f))
        for k in 'ab':
            if isinstance(r[k],list): r[k][0]=town(r[k][0])
        for t in d['towns']: n+=town(t[0])!=t[0]; t[0]=town(t[0])
        b=json.dumps(d,separators=(',',':'),ensure_ascii=False).encode(); open(f,'wb').write(b); z=raw(b); r['at']=[len(o),len(z)]; o+=z
    open(D+'details.bin','wb').write(o); json.dump(I,open(D+'roads.json','w'),separators=(',',':'),ensure_ascii=False); print('on pages',n)
    db=sqlite3.connect(M); n=k=0
    for i,z,b in db.execute('select rowid,zoom_level,tile_data from tiles').fetchall():
        g=b[:2]==b'\x1f\x8b'; x=gzip.decompress(b) if g else b; y,c=tile(x)
        if c: db.execute('update tiles set tile_data=? where rowid=?',(gzip.compress(y,9,mtime=0) if g else y,i)); n+=c; k+=1
    db.commit(); db.execute('vacuum'); db.close(); print('map names',n,'in',k,'tiles')
