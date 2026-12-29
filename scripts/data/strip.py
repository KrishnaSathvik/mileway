import re
def plain(s):
    """Markdown links to their words. Handles nested parentheses in addresses."""
    o=[];i=0
    while i<len(s):
        k=s.find('](',i)
        if k<0: o.append(s[i:]); break
        # opening bracket for this link
        d=0;j=k-1
        while j>=i:
            if s[j]==']' and s[j-1]!='\\': d+=1
            elif s[j]=='[' and s[j-1]!='\\':
                if d==0: break
                d-=1
            j-=1
        if j<i: o.append(s[i:k+2]); i=k+2; continue
        txt=s[j+1:k]; p=k+2; d=1; q=False
        while p<len(s) and d:
            ch=s[p]
            if ch=="'" and (q and s[p+1:p+2]==')' or not q and s[p-1]==' '): q=not q
            elif not q and ch=='(': d+=1
            elif not q and ch==')': d-=1
            p+=1
        o.append(s[i:j]); o.append('' if txt.startswith('\\[') else txt); i=p
    return ''.join(o)
