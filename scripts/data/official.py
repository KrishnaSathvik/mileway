"""Heights that a sign, a survey or the road's own article states, used in place of the measured ones."""
import json
F='/home/user/mileway/Mileway/Resources/Data/roads.json'
H={'I-70':11158,'US-50':11312,'US-34':12183,'trail-ridge':12183,'I-90':6329,'I-91':1856,'I-26':3760,'blue-ridge':6053,'sun-road':6646,'beartooth':10947,'dalton':4739,'US-395':8134}
d=json.load(open(F))
for r in d:
    if r['id'] in H: print(r['id'],r['hi'][0],'->',H[r['id']]); r['hi'][0]=H[r['id']]; r['signed']=1
json.dump(d,open(F,'w'),separators=(',',':'),ensure_ascii=False)
