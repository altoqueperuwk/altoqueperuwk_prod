"""Transfer Artifact-authored fill only; preserve unsupported native formulas/caches."""
from pathlib import Path
from zipfile import ZipFile
from xml.etree import ElementTree as ET
from openpyxl import load_workbook
import re,json,hashlib
source=Path('outputs/esquema-menu-marcado-20261102/Esquema_Roles_Conceptos_menu_marcado.xlsx')
output=Path('outputs/esquema-menu-colaboradores-20261102/Esquema_Roles_Conceptos_menu_marcado.xlsx')
rows={25};n={'m':'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
before=hashlib.sha256(source.read_bytes()).hexdigest()
a=load_workbook(source);candidate=load_workbook(output)
with ZipFile(source) as z:parts={i.filename:z.read(i.filename) for i in z.infolist()};infos=z.infolist()
with ZipFile(output) as z:
    ct=ET.fromstring(z.read('xl/styles.xml'))
    fillid=candidate['Menú final']['A3']._style.fillId
    authoredfill=ET.tostring(ct.find('m:fills',n)[fillid],encoding='unicode')
authoredfill=re.sub(r' xmlns:ns0="[^"]*"','',authoredfill).replace('ns0:','')
styles=parts['xl/styles.xml'].decode('utf-8')
f=re.search(r'<fills\b[^>]*>(.*?)</fills>',styles,re.S);assert f
oldfills=ET.fromstring(parts['xl/styles.xml']).find('m:fills',n)
newfillid=len(oldfills)
newfills=re.sub(r'count="\d+"',f'count="{newfillid+1}"',f.group(),count=1).replace('</fills>',authoredfill+'</fills>')
styles=styles[:f.start()]+newfills+styles[f.end():]
x=re.search(r'<cellXfs\b[^>]*>(.*?)</cellXfs>',styles,re.S);assert x
xfs=re.findall(r'<xf\b[^>]*?(?:/>|>.*?</xf>)',x[1],re.S)
assert len(xfs)==len(ET.fromstring(parts['xl/styles.xml']).find('m:cellXfs',n))
mapping={};added=[]
sheet='xl/worksheets/sheet3.xml';text=parts[sheet].decode('utf-8')
for row in sorted(rows):
    for col in 'ABCDEFGH':
        addr=f'{col}{row}';assert candidate['Menú final'][addr].fill.fgColor.rgb.endswith('FFC7CE')
        m=re.search(rf'<c\b(?=[^>]*\br="{addr}")[^>]*>',text);assert m
        sm=re.search(r'\bs="(\d+)"',m.group());oldid=int(sm[1]) if sm else 0
        if oldid not in mapping:
            node=re.sub(r'fillId="\d+"',f'fillId="{newfillid}"',xfs[oldid],count=1)
            mapping[oldid]=len(xfs)+len(added);added.append(node)
        opening=re.sub(r'\bs="\d+"',f's="{mapping[oldid]}"',m.group()) if sm else m.group()[:-1]+f' s="{mapping[oldid]}">'
        text=text[:m.start()]+opening+text[m.end():]
# Transfer just the three authorized text changes and their fitted row heights.
from xml.sax.saxutils import escape
edits={addr:candidate['Menú final'][addr].value for addr in ['F6','F25','H25']}
for addr,value in edits.items():
    m=re.search(rf'<c\b(?=[^>]*\br="{addr}")[^>]*?(?:/>|>.*?</c>)',text);assert m
    st=re.search(r'\bs="(\d+)"',m.group());style=f' s="{st[1]}"' if st else ''
    cell=f'<c r="{addr}"{style} t="inlineStr"><is><t xml:space="preserve">{escape(value)}</t></is></c>'
    text=text[:m.start()]+cell+text[m.end():]
for r in [6,25]:
    m=re.search(rf'<row\b(?=[^>]*\br="{r}")[^>]*>',text);assert m
    opening=re.sub(r'\s(?:ht|customHeight)="[^"]*"','',m.group())
    opening=opening[:-1]+f' ht="{candidate["Menú final"].row_dimensions[r].height}" customHeight="1">'
    text=text[:m.start()]+opening+text[m.end():]
# Keep original conditional rule styles and priorities, excluding just red rows.
exclusion=','.join(f'ROW()={r}' for r in sorted(rows))
def cf_update(match):
    return re.sub(r'<formula>(.*?)</formula>',lambda fm:'<formula>AND('+fm[1]+',NOT(OR('+exclusion+')))</formula>',match.group())
text=re.sub(r'<conditionalFormatting sqref="C2:C27">.*?</conditionalFormatting>',cf_update,text)
newx=re.sub(r'count="\d+"',f'count="{len(xfs)+len(added)}"',x.group(),count=1).replace('</cellXfs>',''.join(added)+'</cellXfs>')
styles=styles[:x.start()]+newx+styles[x.end():]
repl={sheet:text.encode('utf-8'),'xl/styles.xml':styles.encode('utf-8')}
with ZipFile(output,'w') as z:
    for info in infos:z.writestr(info,repl.get(info.filename,parts[info.filename]))
b=load_workbook(output);ac=load_workbook(source,data_only=True);bc=load_workbook(output,data_only=True)
assert a.sheetnames==b.sheetnames
count=0
for s in a.sheetnames:
    assert a[s].auto_filter.ref==b[s].auto_filter.ref
    for row in a[s]:
        for cell in row:
            new=b[s][cell.coordinate]
            if s=='Menú final' and cell.coordinate in edits:
                assert new.value==edits[cell.coordinate]
            else:
                assert cell.value==new.value
                assert ac[s][cell.coordinate].value==bc[s][cell.coordinate].value
            if s=='Menú final' and cell.row in rows and cell.column<=8:
                st=cell._style.__copy__();st.fillId=new._style.fillId
                assert st==new._style
                assert new.fill.fgColor.rgb.endswith('FFC7CE');count+=1
            else:assert cell._style==new._style
assert count==8
for r in [3,13,22,23,25,26]:
    for col in 'ABCDEFGH':assert b['Menú final'][f'{col}{r}'].fill.fgColor.rgb.endswith('FFC7CE')
assert hashlib.sha256(source.read_bytes()).hexdigest()==before
with ZipFile(output) as z:assert sorted(p for p in parts if parts[p]!=z.read(p))==sorted(repl)
print(json.dumps({'red_rows':sorted(rows),'red_cells':count,'all_values_formulas_caches_filters_and_unrelated_styles_preserved':True,'output':str(output.resolve())}))
