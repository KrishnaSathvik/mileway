"""Corrections to state roads, after all 311 were compared with their own articles (states.json in scripts/data)."""
from edit import *
from chain import Segs,build,solve
from roads1 import loop_solve
from roads2 import orient
import json,collections,sys
X=json.load(open('/home/user/mileway/scripts/data/states.json')); RT=R3.D; SG=R3.S
def rows(ks,no=()):
    bad={x[0] for k in RT if (k[0],k[1]) in no for x in RT[k]}; return [x for k in RT if (k[0],k[1]) in ks for x in RT[k] if x[0] not in bad]
def draw(i,ks,ring=False,no=(),least=.8,want=None):
    P_,E=build(SG,rows(ks,no)); C_=[c for c in solve(P_,E) if c['mi']>least]
    if ring: l=[loop_solve(P_,E,C_[0]['line'])]
    else:
        l=[orient(c['line'],B[i]['dir']) for c in (C_ if want is None else [C_[want]])]; l.sort(key=lambda z:z[:,0 if B[i]['dir']=='ew' else 1].mean())
    old=R3.rows_of; R3.rows_of=lambda r:{x[0] for x in rows(ks,no)}; redraw(i,l); R3.rows_of=old
T=lambda *a:[(f'US:{a[0]}'+x,a[1]) for x in('',':Toll')]
for i in('TX-T360','TX-365'): remove(i)
B['TX-45']['dir']='ew'
draw('TX-L1604',[('US:TX:Loop','1604')],ring=True); draw('TX-L12',[('US:TX:Loop','12')],ring=True); draw('KY-4',[('US:KY','4')],ring=True); draw('GA-L10',[('US:GA:Loop','10')],ring=True)
for i in('TX-L1604','TX-L12','KY-4','GA-L10'): B[i]['dir']='loop'
draw('FL-414',T('FL','414')); draw('FL-528',T('FL','528')); draw('TX-130',T('TX','130')); draw('TX-249',T('TX','249')); draw('TX-99',T('TX','99'))
draw('TX-45',T('TX','45'),no=T('TX','130')); draw('OK-3',[('US:OK','3'),('US:OK','3E')]); draw('OK-4',[('US:OK','4')],want=0); draw('MN-62',[('US:MN','62')],want=1)
B['OK-4']['dir']='ns'
print({i:(B[i]['mi'],[round(x,1) for x in det[i]['parts']]) for i in CHANGED})
if len(sys.argv)>1: sys.exit()
# ends, in the order of the old line
for i,x in X.items():
    if i not in B or not x.get('checked'): continue
    if x.get('first_end') and not x.get('ends_ok',True): B[i]['a']=x['first_end']; B[i]['b']=x['second_end']
B['CA-180']['b']=['Kings Canyon National Park','CA']; B['CA-198']['b']=['Three Rivers','CA']; B['OK-4']['a'],B['OK-4']['b']=['Piedmont','OK'],['Newcastle','OK']
B['MN-62']['a'],B['MN-62']['b']=['Eden Prairie','MN'],['Inver Grove Heights','MN']
B['TX-45']['a'],B['TX-45']['b']=['Austin','TX'],['Pflugerville','TX']
# cuts: the line ran past the end
drop_start('TX-130',9.8); cut('CO-21',21.2); cut('UT-177',16.0)
for i in('CO-21','UT-177'): CHANGED.add(i)
# directions as on the signs
WAY={i:x['direction'] for i,x in X.items() if x.get('checked') and x.get('direction') in('ew','ns') and i in B and x['direction']!=B[i]['dir']}
WAY['OK-4']='ns'; WAY['NY-400']='ns'
for i,w in WAY.items():
    a=(B[i]['a'],B[i]['b']); turn(i,w); print('turn',i,w,a[0][0],a[1][0],'->',B[i]['a'][0],B[i]['b'][0])
# lengths
SKIP={'OH-10','WI-29','TX-146','CA-23','CA-120','CA-180','FL-9B','CA-138','CA-33','CA-49','CA-22','OK-312','TX-L340','TN-155','CA-198','NJ-18','TX-114','VA-164','MO-21','TN-386','UT-177','CO-21','CA-54','TX-6','TX-71','MD-295','TX-45','TX-365','CA-113'}
log=[]
for i,x in X.items():
    m=x.get('miles'); 
    if i not in B or not x.get('checked') or not m or i in SKIP: continue
    r=B[i]; d=(r['mi']-m)/m
    if -.085<=d<=.03 or (abs(d)<=.1 and r['mi']<62):
        if abs(r['mi']-m)>.04: scale(i,m)
        r['src']='official'; log.append(i)
    elif abs(d)>.03: print('left as measured',i,r['mi'],m)
print('published lengths',len(log))
# tolls
for r in R:
    if r['kind']=='state': r.pop('pay',None)
def toll(i,v): det[i]['toll']=[[round(a,2),round(min(b,B[i]['mi']),2)] for a,b in v]; B[i]['toll']=round(sum(b-a for a,b in det[i]['toll']),1)
for i in('DE-1','NH-16','WA-509'): B[i]['pay']='part'
for i in('CA-85','WA-167','CO-470','TX-183','CA-91','TX-L12','TX-288','TX-71','TX-114'): toll(i,[]); B[i]['pay']='lanes'
for i in('WA-16','NY-9A','WA-99','IN-912','CA-92','CA-84','NY-440','KY-841'): toll(i,[]); B[i]['pay']='bridge'
for i in('IL-53','NY-49','OK-4','TX-191','MN-62'): toll(i,[])
for i,x in X.items():
    if i in B and x.get('checked') and x.get('toll')=='whole': toll(i,[[0,B[i]['mi']]])
mi=lambda i:B[i]['mi']
toll('OK-351',[[0,33],[37,mi('OK-351')]]); toll('TX-130',[[mi('TX-130')-87.4,mi('TX-130')]]); toll('FL-528',[[0,30.8]]); toll('FL-869',[[0,21.2]]); toll('FL-23',[[0,31.5]]); toll('TX-249',[[16,45.1]])
toll('TX-360',[[0,9.7]]); toll('VA-76',[[mi('VA-76')-11.7,mi('VA-76')]]); toll('CA-125',[[0,11.7]]); toll('VA-168',[[0,13.9]]); toll('FL-414',[[0,9.4]]); toll('CA-73',[[0,12]]); toll('TX-99',[[0,12.6],[17.9,mi('TX-99')]]); toll('TX-45',[[2.3,mi('TX-45')]])
toll('FL-417',[[0,mi('FL-417')-1]])
# pieces
for i in('FL-A1A','OK-74','MN-101','CA-168','WA-99','TN-385','TN-162','NE-2','CA-54','NJ-440','CA-65','CA-84','TX-45'): B[i]['gaps']=len(P[i])-1
for i in('TN-22','CA-120','CA-99'): B[i]['gaps']=0
# a state highway stays in its state
for r in R:
    if r['kind']=='state': s=r['id'][:2]; r['states']=[s]; det[r['id']]['states']=[[s,0,r['mi']]]
    if r['kind']=='state' and r['id'].startswith('MI-'): r['short']=r['title']='M-'+r['id'][3:]
B['NY-400']['a'],B['NY-400']['b']=['Aurora','NY'],['West Seneca','NY']; B['TX-121']['a']=['Fort Worth','TX']
save_all(); print('roads',len(R))
print('roads',len(R))
