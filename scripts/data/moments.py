import json
D='../mileway/Mileway/Resources/Data/'; R={r['id'] for r in json.load(open(D+'roads.json'))}
W=lambda p,t=None: dict(title=(t or p.replace('_',' '))+', Wikipedia',url='https://en.wikipedia.org/wiki/'+p)
IH=W('Interstate_Highway_System'); US=W('United_States_Numbered_Highway_System','U.S. numbered highways')
M=[(1806,'The first national road','Congress agrees to build a road from the East to the Ohio River. US 40 still follows it.',['US-40'],W('U.S._Route_40')),
(1903,'Across the country by car','Two men drive from San Francisco to New York. They are the first people known to have done it.',[],US),
(1918,'Roads get numbers','Wisconsin is the first state to put numbers on its highways.',[],US),
(1926,'The US highways','One list of numbered roads for the whole country is approved. US 1, US 20 and US 66 are on it.',['US-1','US-20','route-66','US-30','US-40','US-50','US-60','US-61','US-101'],US),
(1933,'Over the top of Glacier','Going-to-the-Sun Road opens from end to end in Montana.',['sun-road'],W('Going-to-the-Sun_Road')),
(1937,'The Big Sur road','After 18 years of work, cars can drive along the cliffs of Big Sur.',['pch'],W('California_State_Route_1')),
(1938,'A road out to sea','The Overseas Highway links Key West with the rest of Florida.',['US-1'],W('U.S._Route_1')),
(1940,'The first long freeway','The Pennsylvania Turnpike opens between Irwin and Carlisle.',['penn-turnpike'],W('Pennsylvania_Turnpike')),
(1948,'Texas gets a freeway','The first part of the Gulf Freeway opens in Houston. Today it is I-45.',['I-45'],W('Interstate_45')),
(1956,'The Interstates begin','President Eisenhower signs the law that pays for them. Kansas and Missouri still argue about who had the first one.',['I-70','I-44'],IH),
(1957,'The red and blue sign','The Interstates get their numbers, and their shield.',['I-5','I-10','I-15','I-20','I-25','I-35','I-40','I-45','I-55','I-65','I-70','I-75','I-80','I-85','I-90','I-95'],IH),
(1965,'Across Florida','I-4 is finished from Tampa to Daytona Beach.',['I-4'],W('Interstate_4')),
(1973,'Under the Rockies','The first tube of the Eisenhower Tunnel opens. No Interstate goes higher.',['I-70'],W('Eisenhower_Tunnel')),
(1974,'The first state is done','Nebraska is the first state to finish all its main Interstates.',['I-80'],IH),
(1977,'Down to Tampa','I-75 is complete from the Canadian border to Tampa.',['I-75'],W('Interstate_75')),
(1979,'Canada to Mexico','I-5 is the first freeway to join the two borders without a break.',['I-5'],IH),
(1985,'Goodbye, Route 66','Route 66 comes off the list. The Interstates have taken over its traffic.',['route-66'],W('U.S._Route_66')),
(1986,'Ocean to ocean','I-80 is the first freeway from the Atlantic side to the Pacific without a break.',['I-80'],IH),
(1987,'The last gap in the Blue Ridge','A curved bridge around Grandfather Mountain completes the Blue Ridge Parkway.',['blue-ridge'],W('Blue_Ridge_Parkway')),
(1990,'Two coast roads finished','The last pieces of I-10, in Phoenix, and I-40, in North Carolina, both open.',['I-10','I-40'],W('Interstate_10')),
(1992,'The first plan is complete','I-70 opens through Glenwood Canyon. The Interstates planned in the 1950s are declared done.',['I-70'],IH),
(1997,'Through the mountains of Oʻahu','H-3 opens in Hawaii after years of delays.',['I-H3'],W('Interstate_H-3')),
(2003,'Under Boston Harbor','I-90 is extended under the water to Logan Airport.',['I-90'],W('Interstate_90')),
(2018,'I-95 closes its gap','A new link in Pennsylvania lets you drive from Miami to Maine on one Interstate.',['I-95'],W('Interstate_95')),
(2021,'Around Bella Vista','A new road joins the two parts of I-49 in Missouri and Arkansas.',['I-49'],W('Interstate_49')),
(2024,'Still growing','I-11 goes through Las Vegas, I-57 grows by almost 123 miles in Arkansas, and Indiana joins up its part of I-69.',['I-11','I-57','I-69'],W('Interstate_57'))]
out=[dict(year=y,title=t,text=x,roads=[r for r in rs if r in R],source=s) for y,t,x,rs,s in M]
assert all(r in R for m in M for r in m[3])
json.dump(out,open(D+'moments.json','w'),ensure_ascii=False,separators=(',',':')); print(len(out))
