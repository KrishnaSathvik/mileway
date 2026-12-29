import sys, os, time, pyarrow as pa, pyarrow.fs as fs, pyarrow.parquet as pq, pyarrow.compute as pc, multiprocessing as mp, threading
from pull import groups
T='theme=transportation/type=segment'
C=['id','names','class','subclass','connectors','road_flags','routes','destinations','level_rules','geometry']
s3=None; L=threading.local()
def one(a):
    global s3
    p,g,n=a; o=f"seg/{os.path.basename(p)[5:10]}_{g}.parquet"
    if os.path.exists(o): return 0
    if s3 is None: s3=fs.S3FileSystem(anonymous=True,region='us-west-2')
    for k in range(4):
        try:
            f=pq.ParquetFile(s3.open_input_file(p),pre_buffer=True)
            t=f.read_row_group(g,columns=['class','routes'])
            r=t['routes'].combine_chunks(); has=pc.greater(pc.fill_null(pc.list_value_length(r),0),0)
            m=pc.or_kleene(has,pc.is_in(t['class'],value_set=pa.array(['motorway','trunk'])))
            m=pc.fill_null(m,False)
            if pc.sum(m).as_py() is None or pc.sum(m).as_py()==0: pq.write_table(t.slice(0,0).select([]),o) if False else open(o,'w').close(); return 0
            t=f.read_row_group(g,columns=C).filter(m); pq.write_table(t,o+'.t',compression='zstd'); os.replace(o+'.t',o); return len(t)
        except Exception as e: err=e; time.sleep(1+k)
    print('FAIL',a,err,flush=True); return 0
if __name__=='__main__':
    g=groups(T); g=g[:int(sys.argv[1])] if len(sys.argv)>1 else g
    a=time.time(); s=0
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(12) as ex:
        for i,n in enumerate(ex.map(one,g)):
            s+=n
            if i%200==0: print(i,s,round(time.time()-a),flush=True)
    print('done',s,round(time.time()-a))
