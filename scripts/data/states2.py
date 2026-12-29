"""The last 29 state roads, and a few lengths of Interstates and US highways, after the comparison with their own articles."""
from edit import *
import edit,sys
sys.argv=['x']; src=open('states.py').read(); a=src.index('def rows('); b=src.index("T=lambda"); from chain import build,solve; from roads1 import loop_solve; from roads2 import orient; RT=R3.D; SG=R3.S; exec(src[a:b]); T=lambda *a:[(f'US:{a[0]}'+x,a[1]) for x in('',':Toll')]
X={x['id']:x for f in('sta','stb') for x in json.load(open(f'/home/user/mileway/scripts/data/states-rest-{f[2]}.json'))}
draw('TX-L289',[('US:TX:Loop','289')],ring=True); B['TX-L289']['dir']='loop'; B['TX-L289']['a']=B['TX-L289']['b']=['Lubbock','TX']
draw('FL-836',T('FL','836')); draw('IL-255',[('US:IL','255')])
for i,x in X.items():
    if x.get('first_end') and not x.get('ends_ok',True) and B[i]['dir']!='loop': B[i]['a']=x['first_end']; B[i]['b']=x['second_end']
turn('VA-199','ew'); print(B['VA-199']['a'],B['VA-199']['b'],B['NJ-440']['a'],B['NJ-440']['b'])
for i,x in X.items():
    m=x.get('miles'); r=B[i]
    if not m or i in('TX-199',): continue
    d=(r['mi']-m)/m
    if -.1<=d<=.03 or (abs(d)<=.11 and r['mi']<62): scale(i,m); r['src']='official'
    else: print('left as measured',i,r['mi'],m)
def toll(i,v): det[i]['toll']=[[round(a,2),round(min(b,B[i]['mi']),2)] for a,b in v]; B[i]['toll']=round(sum(b-a for a,b in det[i]['toll']),1)
for i,x in X.items():
    if x.get('toll')=='whole': toll(i,[[0,B[i]['mi']]])
for i in('TX-199','TX-170'): toll(i,[]); B[i].pop('pay',None)
for i in('CA-237','FL-826'): toll(i,[]); B[i]['pay']='lanes'
for i in('RI-138','WA-520'): toll(i,[]); B[i]['pay']='bridge'
toll('FL-589',[[2,B['FL-589']['mi']]]); toll('CA-261',[[.2,B['CA-261']['mi']]])
for i in('NJ-440',): B[i]['gaps']=1
for i,m in {'I-55':964.2,'I-99':161.7,'US-460':655,'US-82':1625}.items(): scale(i,m); B[i]['src']='official'
for r in R:
    if r['kind']=='state': s=r['id'][:2]; r['states']=[s]; det[r['id']]['states']=[[s,0,r['mi']]]
scale('dallas-tollway',30.2); B['dallas-tollway']['src']='official'; B['VA-199']['a'],B['VA-199']['b']=['Lightfoot','VA'],['Williamsburg','VA']
det['OK-364']['toll']=[[0,B['OK-364']['mi']]]; B['OK-364']['toll']=B['OK-364']['mi']
for r in R:
    if r['toll']>r['mi']: print('cap',r['id'],r['toll'],r['mi']); r['toll']=r['mi']
save_all(); print('ok',[(i,B[i]['mi'],B[i]['toll'],B[i].get('pay')) for i in X])
