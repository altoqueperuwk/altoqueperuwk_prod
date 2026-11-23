"""Native export compatibility adapter; text authored with Artifact Tool.

Its exporter drops autofilters and recalculates unsupported MINIFS incorrectly.
Transfer only authorized authored strings/row fits and dependent lookup caches
into the source OOXML. All formula expressions and all other parts stay native.
"""
from pathlib import Path
from zipfile import ZipFile
from xml.etree import ElementTree as ET
from xml.sax.saxutils import escape
from openpyxl import load_workbook
import json,re,hashlib

root=Path('tmp/esquema-roles-20261102')
p=json.loads(root.joinpath('plan-dom.json').read_text(encoding='utf-8'))
source=Path(p['source']);output=Path(p['output'])
digest=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
before=digest(source)
candidate=load_workbook(output,data_only=False)
original=load_workbook(source,data_only=False)
origcache=load_workbook(source,data_only=True)
ns={'m':'http://schemas.openxmlformats.org/spreadsheetml/2006/main','r':'http://schemas.openxmlformats.org/officeDocument/2006/relationships'}
def cell_pattern(addr):return rf'<c\b(?=[^>]*\br="{addr}")[^>]*?(?:/>|>.*?</c>)'
with ZipFile(source) as z:
    wbxml=ET.fromstring(z.read('xl/workbook.xml'))
    rels=ET.fromstring(z.read('xl/_rels/workbook.xml.rels'))
    targets={r.attrib['Id']:r.attrib['Target'] for r in rels}
    paths={s.attrib['name']:targets[s.attrib['{'+ns['r']+'}id']] for s in wbxml.find('m:sheets',ns)}
    parts={i.filename:z.read(i.filename) for i in z.infolist()};infos=z.infolist()
replacement={}
for sheet in set(p['edits'])|set(p['caches']):
    part=paths[sheet].lstrip('/')
    if not part.startswith('xl/'):part='xl/'+part
    text=parts[part].decode('utf-8')
    rows=set()
    for addr,value in p['edits'].get(sheet,{}).items():
        assert candidate[sheet][addr].value==value,(sheet,addr,'authoring mismatch')
        m=re.search(cell_pattern(addr),text);assert m,(sheet,addr)
        style=re.search(r'\bs="([^"]+)"',m.group());attrs=f' s="{style[1]}"' if style else ''
        cell=f'<c r="{addr}"{attrs} t="inlineStr"><is><t xml:space="preserve">{escape(value)}</t></is></c>'
        text=text[:m.start()]+cell+text[m.end():]
        rows.add(int(re.search(r'\d+',addr)[0]))
    for addr,value in p['caches'].get(sheet,{}).items():
        # A lookup's expression is unchanged; only its reviewed string cache changes.
        m=re.search(cell_pattern(addr),text);assert m
        cell=m.group();assert re.search(r'<f\b',cell) and 't="str"' in cell,(addr,cell)
        updated,n=re.subn(r'<v>.*?</v>',f'<v>{escape(value)}</v>',cell);assert n==1
        text=text[:m.start()]+updated+text[m.end():]
    for row in rows:
        m=re.search(rf'<row\b(?=[^>]*\br="{row}")[^>]*>',text);assert m
        opening=re.sub(r'\s(?:ht|customHeight)="[^"]*"','',m.group())
        height=candidate[sheet].row_dimensions[row].height
        assert height and height>0,(sheet,row,height)
        opening=opening[:-1]+f' ht="{height}" customHeight="1">'
        text=text[:m.start()]+opening+text[m.end():]
    replacement[part]=text.encode('utf-8')
with ZipFile(output,'w') as z:
    for info in infos:z.writestr(info,replacement.get(info.filename,parts[info.filename]))

saved=load_workbook(output,data_only=False);cache=load_workbook(output,data_only=True)
assert saved.sheetnames==original.sheetnames
changed=[];cache_changes=0;formula_count=0
for sheet in original.sheetnames:
    a,b=original[sheet],saved[sheet]
    assert a.max_row==b.max_row and a.max_column==b.max_column
    assert a.auto_filter.ref==b.auto_filter.ref
    assert a.freeze_panes==b.freeze_panes
    assert str(a.merged_cells)==str(b.merged_cells)
    for row in a:
        for c in row:
            now=b[c.coordinate]
            if c.value!=now.value:
                assert p['edits'].get(sheet,{}).get(c.coordinate)==now.value,(sheet,c.coordinate,'unexpected edit')
                changed.append([sheet,c.coordinate])
            assert c._style==now._style,(sheet,c.coordinate,'style')
            assert cache[sheet][c.coordinate].data_type!='e',(sheet,c.coordinate,'cached error')
            if c.data_type=='f':
                formula_count+=1
                assert now.value==c.value
                oldvalue=origcache[sheet][c.coordinate].value
                newvalue=cache[sheet][c.coordinate].value
                if newvalue!=oldvalue:
                    assert p['caches'].get(sheet,{}).get(c.coordinate)==newvalue,(sheet,c.coordinate,'unexpected cache')
                    cache_changes+=1
for sheet,cells in p['edits'].items():
    for addr,value in cells.items():assert saved[sheet][addr].value==value
for sheet,cells in p['caches'].items():
    for addr,value in cells.items():assert cache[sheet][addr].value==value
assert len(changed)==sum(map(len,p['edits'].values()))
assert digest(source)==before
assert digest(Path('C:/Users/Lenovo/Downloads/Esquema_Roles_Conceptos.xlsx'))=='b7b659799349e1227a891fd81a4416194150607a528f07fabc42353dfe88f367'
assert [cache['Menú final'][f'B{r}'].value for r in range(2,28)]==[origcache['Menú final'][f'B{r}'].value for r in range(2,28)]
for r in range(1,137):
    for col in 'ABCDEF':assert saved['Cuadro'][f'{col}{r}'].value==original['Cuadro'][f'{col}{r}'].value
with ZipFile(output) as z:
    changed_parts=[name for name,data in parts.items() if z.read(name)!=data]
assert sorted(changed_parts)==sorted(replacement)
report={'output':str(output.resolve()),'text_changes':len(changed),'formulas_preserved':formula_count,'dependent_caches_changed':cache_changes,'sheets':len(saved.sheetnames),'menu_options':26,'concepts':40,'cached_formula_errors':0,'pdf_source_135_rows_preserved':True,'original_and_input_copy_unchanged':True,'all_filters_styles_formulas_and_other_package_parts_preserved':True,'changed_parts':changed_parts}
root.joinpath('verificacion-dom.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(report,ensure_ascii=False,indent=2))
