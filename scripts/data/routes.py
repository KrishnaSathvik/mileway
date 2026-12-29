import pyarrow.parquet as pq, pyarrow as pa, pyarrow.compute as pc, pickle, collections, json
t=pq.read_table('seg_all.parquet',columns=['routes','class','geometry'])
r=t['routes'].combine_chunks(); par=pc.list_parent_indices(r).to_numpy(); fl=pc.list_flatten(r)
net=fl.field('network').to_pylist(); ref=fl.field('ref').to_pylist(); nm=fl.field('name').to_pylist(); btw=fl.field('between').to_pylist()
D=collections.defaultdict(list)
for i,n,f,m,b in zip(par,net,ref,nm,btw): D[(n,f,m if not (n in('US:I','US:US')) else None)].append((int(i),b))
pickle.dump(dict(D),open('routes.pkl','wb'))
I=sorted((f or '',len(v)) for (n,f,m),v in D.items() if n=='US:I'); print(len(I),I)
U=sorted((f or '',len(v)) for (n,f,m),v in D.items() if n=='US:US' if f); print(len(U),[u[0] for u in U])
