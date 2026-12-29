"""Packs one file per road into one file the app can jump around in, and flattens the lettering files."""
import json,zlib,os,glob,shutil
R='../mileway/Mileway/Resources'; D=R+'/Data'
def raw(b): c=zlib.compressobj(9,zlib.DEFLATED,-15); return c.compress(b)+c.flush()
I=json.load(open(D+'/roads.json')); o=bytearray()
for r in I:
    b=open(f"{D}/roads/{r['id']}.json",'rb').read(); z=raw(b); r['at']=[len(o),len(z)]; o+=z
open(D+'/details.bin','wb').write(o); json.dump(I,open(D+'/roads.json','w'),separators=(',',':'),ensure_ascii=False)
shutil.rmtree(D+'/roads'); print(len(o)/1e6,'MB',os.path.getsize(D+'/roads.json')/1e6)
