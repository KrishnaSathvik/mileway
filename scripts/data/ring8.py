from edit import *
import sys
sys.argv=['x']; src=open('states.py').read(); a=src.index('def rows('); b=src.index("T=lambda"); from chain import build,solve; from roads1 import loop_solve; from roads2 import orient; RT=R3.D; SG=R3.S; exec(src[a:b])
print([(k,len(v)) for k,v in RT.items() if k[1]=='8' and k[0] and 'Beltway' in k[0] or k[2] and 'Sam Houston' in str(k[2])])
def rows(ks,no=()): return [x for k in RT if k[1]=='8' and k[0]=='US:TX:Beltway' or k[2]=='Sam Houston Tollway' for x in RT[k]]
draw('sam-houston',None,ring=True)
r=B['sam-houston']; print(r['mi'],r['toll'],r['dir'],det['sam-houston']['toll'][:4],r.get('place'))
p=P['sam-houston'][0]; print(p[0],p[-1])
r['dir']='loop'; r['a']=r['b']=r['place']=['Houston','TX']; det['sam-houston']['toll']=[[5.2,80.2]]; r['toll']=75.0; r['gaps']=0; r['src']='official'
save_all()
