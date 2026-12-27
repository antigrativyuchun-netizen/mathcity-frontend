"""Build a local Flutter asset from the two documented public JSON inputs. Python 3.10+."""
from pathlib import Path
from collections import defaultdict
import csv, json, re, sys, unicodedata
ROOT=Path(__file__).resolve().parents[1]
def lat(s):
    abc=dict(zip('абвгдежзийклмнопрстуфхцчшъыьэюяқғҳў', 'a b v g d e j z i y k l m n o p r s t u f x s ch sh ’ i - e yu ya q g‘ h o‘'.split()))
    def letter(c):
        t=abc.get(c.lower(),c)
        return t.capitalize() if c.isupper() else t
    s=s.replace("нгие","нгийе").replace("ё","yo").replace("Ё","Yo")
    return ''.join(map(letter,s)).replace("Sirg‘ali","Sergeli")
fix={"shaxrixon":"shahrixon","marxamat":"marhamat","jalolquduq":"jalaquduq","buvaydo":"buvayda","shrashidov":"sharofrashidov","qbozor":"qorovulbozor","navbaxor":"navbahor","tayloq":"toyloq","sergili":"sergeli","shayxontoxur":"shayxontohur","pskent":"piskent","xazorasp":"hazorasp","muzrabot":"muzrabot","qoshkoprik":"qoshkopir","qonlikol":"qonlikol","chimboy":"chimboy"}
def key(n):
    z=re.sub('[^a-z]','',n.lower().replace(" sh.",""))
    z=re.sub(r'(tumani?|sha[ hx]a?ri?)$','',z)
    return fix.get(z,z)
def display(s):
    s=' '.join(s.replace('«','').replace('»','').split())
    s=s.translate(str.maketrans('үҮәөӨң','úÚáóÓń'))
    s=re.sub(r"['ʻʼ‘’]",'‘',s)
    s=re.sub('(?<![gGoO])‘','’',s)
    s=re.sub(r'(?i)\s*(mfy|ofy|qfy|shfy)$','',s).strip()
    if s.isupper(): s=' '.join(w[:1]+w[1:].lower() for w in s.split())
    s=re.sub(r"(^|[.(])([a-z])",lambda m:m[1]+m[2].upper(),s)
    return s
def order(s): return re.sub('[^a-z0-9]','',unicodedata.normalize('NFD',s.lower()))
def main(raw_path,census_path):
    source=json.loads(Path(raw_path).read_text(encoding='utf-8'))
    census=json.loads(Path(census_path).read_text(encoding='utf-8'))
    codes={'Andijon viloyati':2,'Namangan':7,'Fargʻona':12,'Jizzax':4,'Buxoro':3,'Navoiy':6,'Qashqadaryo':5,'Samarqand':8,'Sirdaryo':10,'Surxondaryo':9,'Toshkent':14,"QORAQALPOG'ISTON":1,'TOSHKENT VILOYATI':11,'XORAZM':13}
    tables={t['id']:t['r'] for t in census['tables']}
    def ident(r):return r['_id']['$oid']
    children=defaultdict(list)
    for r in source:
        if r.get('parent'): children[r['parent']['$oid']].append(r)
    counts=[]; regs=[]; aliases=[]; seen=set()
    for r in source:
        if r['type']!='region':continue
        num=codes[r['name']]; rows=tables[f'1.35.{num}']
        region=lat(rows[0][0]); expected={lat(row[0]):row[1] for row in rows[1:] if isinstance(row[1],int)}
        if num==1:region='Qoraqalpog‘iston Respublikasi'
        districts=[]
        for d in children[ident(r)]:
            name=d['name']
            options=[n for n in expected if key(n)==key(name)]
            if len(options)>1:
                suffix=' shahri' if 'SHAHAR' in name or name.endswith(' sh.') or name=='XIVA' else ' tumani'
                options=[n for n in options if n.endswith(suffix)]
            if len(options)!=1:
                raise ValueError((name,key(name),[(n,key(n)) for n in expected]))
            district=options[0]; target=expected.pop(district)
            groups=defaultdict(list)
            for m in children[ident(d)]:
                assert m['type']=='mfy' and m['status']=='active' and ident(m) not in seen
                seen.add(ident(m)); label=display(m['name'])
                assert label
                if re.search(r'(?i)(ofy|qfy|shfy)$',m['name']):label+=' '+re.search(r'(?i)(shfy|ofy|qfy)$',m['name'])[1].upper()
                groups[label.casefold()].append((label,ident(m)))
            places=[]
            for group in groups.values():
                if len(group)>1:aliases.append([region,district,group[0][0],','.join(x[1] for x in group)])
                places.append([group[0][0],[x[1] for x in group]])
            places.sort(key=lambda p:order(p[0]))
            counts.append([region,district,target,len(children[ident(d)]),len(places),len(places)-target])
            districts.append({'id':ident(d),'name':district,'items':places})
        assert not expected, expected
        regs.append({'id':ident(r),'name':region,'districts':sorted(districts,key=lambda d:order(d['name']))})
    assert len(seen)==len([x for x in source if x['type']=='mfy'])
    assert len(regs)==14 and len(counts)==208 and sum(c[2] for c in counts)==8992
    path=ROOT/'assets'/'uz.json'
    path.write_text(json.dumps({'schema':1,'country':'UZ','regions':sorted(regs,key=lambda r:order(r['name']))},ensure_ascii=False,separators=(',',':')),encoding='utf-8')
    for fname,header,lines in [('coverage',['Hudud','Tuman yoki shahar','Statistika 2026','Ochiq bazada','Tanlovda','Farq'],counts),('duplicates',['Hudud','Tuman yoki shahar','Nomi','Manba ID lari'],aliases)]:
        with open(ROOT/'docs'/(fname+'.csv'),'w',encoding='utf-8-sig',newline='') as out:
            writer=csv.writer(out);writer.writerow(header);writer.writerows(sorted(lines))
    print(len(regs),len(counts),len(seen),sum(c[4] for c in counts),len(aliases),'groups, district counts differing',sum(1 for c in counts if c[-1]))
if __name__=='__main__':main(*sys.argv[1:])
