import sys, os, time, pyarrow as pa, pyarrow.fs as fs, pyarrow.parquet as pq, pyarrow.compute as pc
from concurrent.futures import ProcessPoolExecutor
from pull import groups
s3=None
def one(a):
    global s3
    kind,p,g,n=a
    if s3 is None: s3=fs.S3FileSystem(anonymous=True,region='us-west-2')
    for k in range(4):
        try:
            f=pq.ParquetFile(s3.open_input_file(p),pre_buffer=True)
            if kind=='infrastructure':
                t=f.read_row_group(g,columns=['class','subtype']); nm=None
                m=pc.is_in(t['class'],value_set=pa.array(['motorway_junction','toll_booth','milestone','rest_area','border_control']))
                br=pc.equal(t['subtype'],'bridge')
                if not (pc.any(m).as_py() or pc.any(br).as_py()): return None
                t=f.read_row_group(g,columns=['id','class','subtype','names','source_tags','wikidata','geometry','bbox'])
                w=pc.is_valid(t['wikidata']); m=pc.or_(pc.is_in(t['class'],value_set=pa.array(['motorway_junction','toll_booth','milestone','rest_area'])),pc.and_(pc.equal(t['subtype'],'bridge'),w))
            elif kind=='division':
                t=f.read_row_group(g,columns=['id','country','region','subtype','class','names','population','wikidata','geometry','capital_of_divisions','cartography','hierarchies'])
                m=pc.is_in(t['country'],value_set=pa.array(['US','PR']))
            elif kind=='land':
                t=f.read_row_group(g,columns=['class','names','wikidata','elevation','source_tags','geometry','subtype'])
                m=pc.and_(pc.is_in(t['class'],value_set=pa.array(['peak','saddle','mountain_pass','volcano','mountain_range','valley','ridge'])),pc.or_(pc.is_valid(t['wikidata']),pc.is_in(t['class'],value_set=pa.array(['saddle','mountain_pass','mountain_range']))))
            elif kind=='land_use':
                t=f.read_row_group(g,columns=['class','subtype','names','wikidata','source_tags','geometry'])
                m=pc.and_(pc.is_valid(t['wikidata']),pc.is_in(t['subtype'],value_set=pa.array(['protected','park','recreation','landmark'])))
                m=pc.or_(m,pc.is_in(t['class'],value_set=pa.array(['national_park','rest_area'])))
            elif kind=='water':
                t=f.read_row_group(g,columns=['class','subtype','names','wikidata','geometry','bbox'])
                m=pc.and_(pc.is_valid(t['wikidata']),pc.is_in(t['subtype'],value_set=pa.array(['river','lake','reservoir','canal'])))
            t=t.filter(pc.fill_null(m,False)); return t if len(t) else None
        except Exception as e: err=e; time.sleep(1+k)
    print('FAIL',a,err,flush=True)
if __name__=='__main__':
    a=time.time()
    for path in sys.argv[1:]:
        kind=path.split('type=')[1]; g=[(kind,*x) for x in groups(path)]
        with ProcessPoolExecutor(8) as ex: r=[t for t in ex.map(one,g) if t is not None]
        t=pa.concat_tables(r,promote_options='permissive'); pq.write_table(t,kind+'.parquet',compression='zstd'); print(kind,len(t),round(time.time()-a),flush=True)
