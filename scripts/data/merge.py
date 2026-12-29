import sqlite3,os
os.path.exists('atlas.mbtiles') and os.remove('atlas.mbtiles')
db=sqlite3.connect('atlas.mbtiles'); a=sqlite3.connect('atlas_0.db')
db.executescript('create table metadata(name text,value text);create table tiles(zoom_level int,tile_column int,tile_row int,tile_data blob);create unique index i on tiles(zoom_level,tile_column,tile_row);')
db.executemany('insert into metadata values(?,?)',a.execute('select * from metadata'))
for f in(0,7,9,10): db.executemany('insert into tiles values(?,?,?,?)',sqlite3.connect(f'atlas_{f}.db').execute('select * from tiles order by 1,2,3'))
db.commit(); print(db.execute('select count(*),sum(length(tile_data)) from tiles').fetchall())
