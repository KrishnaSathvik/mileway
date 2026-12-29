import glob, os, collections, pyarrow as pa, pyarrow.parquet as pq, pyarrow.compute as pc
fs=[f for f in sorted(glob.glob('seg/*.parquet')) if os.path.getsize(f)>0]
t=pa.concat_tables([pq.read_table(f) for f in fs],promote_options='permissive'); print(len(t))
pq.write_table(t,'seg_all.parquet',compression='zstd')
r=t['routes'].combine_chunks(); fl=pc.list_flatten(r); n=fl.field('network'); 
c=collections.Counter(n.to_pylist()); us=[(k,v) for k,v in c.most_common() if k and k.startswith('US')]; print(len(us),us[:260])
print([(k,v) for k,v in c.most_common() if not k or not k.startswith('US')][:60])
