"""Main Interstates: official length, official ends and first year. Wikipedia "List of primary Interstate Highways" (lengths there come from FHWA's Route Log, Table 1), read Dec 29 2026."""
P="""2|46.80|La Joya, TX|Harlingen, TX|2013
4|132.30|Tampa, FL|Daytona Beach, FL|1957
5|1381.29|San Diego, CA|Blaine, WA|1957
8|350.34|San Diego, CA|Casa Grande, AZ|1964
10|2460.34|Santa Monica, CA|Jacksonville, FL|1957
11|54.193|Boulder City, NV|Las Vegas, NV|2017
12|85.59|Baton Rouge, LA|Slidell, LA|1967
14|25.10|Copperas Cove, TX|Belton, TX|2017
15|1433.52|San Diego, CA|Sweetgrass, MT|1957
16|166.81|Macon, GA|Savannah, GA|1966
17|145.93|Phoenix, AZ|Flagstaff, AZ|1961
19|63.43|Nogales, AZ|Tucson, AZ|1972
20|1539.38|Reeves County, TX|Florence, SC|1957
22|202.22|Byhalia, MS|Birmingham, AL|2012
24|316.36|Pulleys Mill, IL|East Ridge, TN|1962
25|1061.67|Las Cruces, NM|Buffalo, WY|1957
26|328.09|Kingsport, TN|Charleston, SC|1960
27|128.332|Lubbock, TX|Amarillo, TX|1969
29|750.58|Kansas City, MO|Pembina, ND|1957
30|366.76|Aledo, TX|North Little Rock, AR|1957
35|1569.06|Laredo, TX|Duluth, MN|1956
37|143.00|Corpus Christi, TX|San Antonio, TX|1959
39|306.14|Normal, IL|Rib Mountain, WI|1984
40|2556.61|Barstow, CA|Wilmington, NC|1957
41|175.00|Russell, IL|Howard, WI|2015
42w|10.00|Tontitown, AR|Springdale, AR|2026
42e|52.4|Garner, NC|La Grange, NC|2024
43|191.55|Beloit, WI|Howard, WI|1981
44|636.69|Wichita Falls, TX|St. Louis, MO|1957
45|284.91|Galveston, TX|Dallas, TX|1971
49|547.52|Lafayette, LA|Kansas City, MO|1984
55|964.25|LaPlace, LA|Chicago, IL|1960
57|508.92|North Little Rock, AR|Chicago, IL|1965
59|445.23|Slidell, LA|Wildwood, GA|1960
64|963.52|Wentzville, MO|Chesapeake, VA|1961
65|887.30|Mobile, AL|Gary, IN|1958
66|76.28|Middletown, VA|Washington, DC|1961
68|113.15|Morgantown, WV|Hancock, MD|1991
69|910.10|Rosenberg, TX|Port Huron, MI|1957
70|2171.71|Cove Fort, UT|Baltimore, MD|1956
71|345.57|Louisville, KY|Cleveland, OH|1959
72|179.29|Hannibal, MO|Champaign, IL|1970
73|101.10|Rockingham, NC|Stokesdale, NC|1997
74|571.72|Davenport, IA|Lumberton, NC|1974
75|1786.47|Miami Lakes, FL|Sault Ste. Marie, MI|1958
76w|187.29|Arvada, CO|Big Springs, NE|1975
76e|435.66|Westfield Township, OH|Bellmawr, NJ|1964
77|610.10|Cayce, SC|Cleveland, OH|1958
78|146.28|Union Township, PA|New York, NY|1957
79|343.46|Charleston, WV|Erie, PA|1967
80|2900.76|San Francisco, CA|Teaneck, NJ|1956
81|855.02|Dandridge, TN|Wellesley Island, NY|1961
82|143.58|Ellensburg, WA|Hermiston, OR|1957
83|85.03|Baltimore, MD|Harrisburg, PA|1959
84w|769.62|Portland, OR|Echo, UT|1980
84e|232.71|Dunmore, PA|Sturbridge, MA|1963
85|666.05|Montgomery, AL|Petersburg, VA|1958
86w|62.85|Declo, ID|Chubbuck, ID|1980
86e|254.02|Greenfield Township, PA|Windsor, NY|1999
87s|12.90|Raleigh, NC|Wendell, NC|2017
87n|333.49|New York, NY|Champlain, NY|1957
88w|140.60|East Moline, IL|Hillside, IL|1987
88e|117.75|Chenango, NY|Rotterdam, NY|1968
89|191.12|Bow, NH|Highgate, VT|1960
90|3099.74|Seattle, WA|Boston, MA|1956
91|290.37|New Haven, CT|Derby Line, VT|1958
93|189.95|Canton, MA|Waterford, VT|1957
94|1555.43|Lockwood, MT|Port Huron, MI|1956
95|1905.96|Miami, FL|Houlton, ME|1957
96|192.032|Norton Shores, MI|Detroit, MI|1959
97|17.62|Parole, MD|Brooklyn Park, MD|1987
99|161.68|Bedford, PA|Painted Post, NY|1998
H1|27.16|Kapolei, HI|Honolulu, HI|1960
H2|8.33|Pearl City, HI|Wahiawa, HI|1960
H3|15.32|Halawa, HI|Kaneohe, HI|1997"""
P={l.split('|')[0]:dict(mi=float(l.split('|')[1]),a=l.split('|')[2],b=l.split('|')[3],year=int(l.split('|')[4])) for l in P.split('\n')}
if __name__=='__main__': print(len(P))
