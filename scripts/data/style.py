"""The map's look, light and dark. {hills} {atlas} {glyphs} are filled in by the app."""
import json,sys
def build(dark):
    C=dict(land='#0B1713',ink='#F2F6F4',halo='#0E1512',water='#16211E',abroad='#0B1713',line='#4A6157',road='#E9EFEC',case='#0E1512',us='#8FA39A',state='#64776E',quiet='#A4B5AD',green='#3FB98A',toll='#FFFFFF') if dark else dict(land='#FFFFFF',ink='#17191A',halo='#FFFFFF',water='#E1E9E8',abroad='#FFFFFF',line='#A9BCB3',road='#17191A',case='#FFFFFF',us='#5F6E67',state='#94A49C',quiet='#53605B',green='#006747',toll='#17191A')
    z=lambda *a:['interpolate',['exponential',1.4],['zoom'],*a]; zl=lambda *a:['interpolate',['linear'],['zoom'],*a]
    raster={'raster-opacity':.15,'raster-contrast':.45} if dark else {}
    L=[dict(id='land',type='background',paint={'background-color':C['land']})]
    L.append(dict(id='hills',type='raster',source='hills',paint={**raster,'raster-fade-duration':150,'raster-resampling':'linear'}))
    L.append(dict(id='abroad',type='fill',source='atlas',**{'source-layer':'abroad'},paint={'fill-color':C['abroad'],'fill-opacity':.55}))
    L.append(dict(id='water',type='fill',source='atlas',**{'source-layer':'water'},paint={'fill-color':C['water']}))
    L.append(dict(id='state-lines',type='line',source='atlas',**{'source-layer':'lines'},paint={'line-color':C['line'],'line-width':zl(3,.5,6,.9,10,1.5)}))
    def road(id,kinds,color,w,case,minz=0,op=None):
        f=['in',['get','k'],['literal',kinds]]; lay={'line-join':'round','line-cap':'round'}
        a={'line-color':C['case'],'line-width':z(*[x for p in w for x in (p[0],p[1]+case*2)]),'line-opacity':.9 if not dark else 1}; b={'line-color':color,'line-width':z(*[x for p in w for x in p])}
        if op: a['line-opacity']=op; b['line-opacity']=op
        s={'source':'atlas','source-layer':'roads','filter':f,'type':'line','layout':lay}
        if minz: s['minzoom']=minz
        return [dict(id=id+'-case',**s,paint=a),dict(id=id,**s,paint=b)]
    S=road('state',['state'],C['state'],[(6,.5),(9,1.4),(13,4)],.7,6.2); U=road('us',['us','scenic','historic'],C['us'],[(4,.35),(7,.9),(10,2),(13,5)],.7,4.6)
    M=road('interstate',['main'],C['road'],[(2.5,.7),(4,1.25),(7,2.4),(10,4.4),(13,9)],.9); X=road('city',['city','toll'],C['road'],[(5,.5),(7,1.3),(10,3.4),(13,7.5)],.8,5)
    L+=[S[0],U[0],X[0],M[0],S[1],U[1],X[1],M[1]]
    L.append(dict(id='toll',type='line',source='atlas',**{'source-layer':'toll'},layout={'line-join':'round','line-cap':'round','visibility':'none'},paint={'line-color':'#8B5CC7' if False else C['green'],'line-width':z(3,1.6,7,3.4,10,6,13,11)}))
    w=(3,3.4,6,5.4,10,10,13,16)
    p={'source':'atlas','source-layer':'roads','type':'line','filter':['==',['get','id'],''],'layout':{'line-join':'round','line-cap':'round'}}
    L.append(dict(id='picked-case',**p,paint={'line-color':C['case'],'line-width':z(3,6.2,6,8.6,10,14,13,21)}))
    L.append(dict(id='picked',**p,paint={'line-color':C['green'],'line-width':z(*w)}))
    L.append(dict(id='state-names',type='symbol',source='atlas',**{'source-layer':'states'},minzoom=4.3,maxzoom=7.5,layout={'text-field':['get','name'],'text-font':['OverpassMedium'],'text-size':zl(4,11,7,17),'text-padding':12},paint={'text-color':C['quiet'],'text-halo-color':C['halo'],'text-halo-width':1.6,'text-opacity':.85}))
    def shield(id,kinds,size,space,minz,sort=1):
        return dict(id=id,type='symbol',source='atlas',**{'source-layer':'roads'},minzoom=minz,filter=['in',['get','q'],['literal',kinds]],layout={'symbol-placement':'line','symbol-spacing':space,'icon-image':['get','i'],'icon-size':size,'icon-rotation-alignment':'viewport','icon-pitch-alignment':'viewport','icon-padding':3,'symbol-sort-key':['get','n']})
    L.append(dict(id='exits',type='symbol',source='atlas',**{'source-layer':'exits'},minzoom=11,layout={'text-field':['get','n'],'text-font':['OverpassBold'],'text-size':12,'icon-image':'exit','icon-text-fit':'both','icon-text-fit-padding':[2,5,1,5],'text-padding':4},paint={'text-color':'#FFFFFF'}))
    L.append(dict(id='parks',type='symbol',source='atlas',**{'source-layer':'parks'},minzoom=5.6,layout={'text-field':['get','name'],'text-font':['OverpassMedium'],'text-size':12,'text-max-width':8,'text-padding':8},paint={'text-color':C['green'],'text-halo-color':C['halo'],'text-halo-width':1.5}))
    big=['>=',['get','p'],['step',['zoom'],1500000,5,400000,7,100000,9,30000]]
    def places(id,f):
        L.append(dict(id=id,filter=f,type='symbol',source='atlas',**{'source-layer':'places'},layout={'icon-image':'place','icon-allow-overlap':False,'text-optional':False,'text-field':['get','name'],'text-font':['OverpassBold'],'text-size':zl(3,11.5,6,['case',['>=',['get','p'],400000],14.5,12.5],10,['case',['>=',['get','p'],50000],17,13.5]),'text-variable-anchor':['left','right','top','bottom'],'text-radial-offset':.55,'text-justify':'auto','text-max-width':8,'text-padding':3,'symbol-sort-key':['-',0,['get','p']]},paint={'text-color':C['ink'],'text-halo-color':C['halo'],'text-halo-width':1.7}))
    places('places',['<',['get','p'],250000])
    L+=[shield('state-signs',['state'],.8,320,7.5),shield('us-signs',['us','scenic','historic'],.8,360,5.6),shield('city-signs',['city','toll'],.82,300,6.6),shield('interstate-signs',['main'],zl(2.2,.62,3.5,.78,7,1),zl(2.2,150,5,165,8,210,10,240),1.8)]
    places('cities',['>=',['get','p'],250000])
    return dict(version=8,name='Mileway '+('dark' if dark else 'light'),glyphs='{glyphs}/{fontstack}-{range}.pbf',sources=dict(hills=dict(type='raster',url='{hills}',tileSize=256),atlas=dict(type='vector',url='{atlas}')),layers=L)
if __name__=='__main__':
    for n,d in(('light',0),('dark',1)): json.dump(build(d),open(f'../mileway/Mileway/Resources/Map/map-{n}.json','w'),separators=(',',':'))
