import re, sys
def parse_values(s):
    rows=[];i=0;n=len(s)
    while i<n:
        if s[i]=='(':
            i+=1;row=[];cur=None
            while True:
                c=s[i]
                if c=="'":
                    i+=1;buf=[]
                    while True:
                        c=s[i]
                        if c=='\\': buf.append({'n':'\n','r':'\r','t':'\t','0':'\0'}.get(s[i+1],s[i+1])); i+=2; continue
                        if c=="'":
                            if s[i+1]=="'": buf.append("'"); i+=2; continue
                            i+=1;break
                        buf.append(c);i+=1
                    cur=''.join(buf)
                elif c==',' :
                    row.append(cur);cur=None;i+=1
                elif c==')':
                    row.append(cur);i+=1;break
                else:
                    j=i
                    while s[j] not in ',)': j+=1
                    tok=s[i:j].strip(); i=j
                    if tok=='NULL': cur=None
                    else:
                        try: cur=int(tok)
                        except ValueError:
                            try: cur=float(tok)
                            except ValueError: cur=tok
            rows.append(row)
        else: i+=1
    return rows
def table(path, name):
    cols=[];rows=[];inc=False
    with open(path,encoding='utf-8',errors='replace') as f:
        for line in f:
            if line.startswith('CREATE TABLE `%s`'%name): inc=True; continue
            if inc:
                m=re.match(r'\s+`(\w+)`',line)
                if m: cols.append(m.group(1)); continue
                if line.startswith(')'): inc=False; continue
            if line.startswith('INSERT INTO `%s` VALUES'%name):
                rows+=parse_values(line[line.index('VALUES')+6:])
    return [dict(zip(cols,r)) for r in rows]
