"""Compatibility export adapter for existing unsupported Excel calculations.

Edits/formulas/row fits are authored through Artifact Tool. Transfer just those
edits to the native package, preserve original styles, filters, cached results
and unrelated features, and supply independently verified dependent caches.
No openpyxl authoring.
"""
from pathlib import Path
from zipfile import ZipFile
from xml.etree import ElementTree as ET
from collections import Counter
from openpyxl import load_workbook
from openpyxl.utils import get_column_letter as col, column_index_from_string as ci
import json,re,hashlib,sys
root=Path('tmp/esquema-roles-20261102')
p=json.loads(root.joinpath(sys.argv[1] if len(sys.argv)>1 else 'plan-responsabilidades.json').read_text(encoding='utf-8'))
source=Path(p['source']);output=Path(p['output']);candidate=load_workbook(output,data_only=False)
candidate_values=load_workbook(output,data_only=True)
before=hashlib.sha256(source.read_bytes()).hexdigest()
original=load_workbook(source,data_only=False);oc=load_workbook(source,data_only=True)
NS='http://schemas.openxmlformats.org/spreadsheetml/2006/main'
R='http://schemas.openxmlformats.org/officeDocument/2006/relationships'
ET.register_namespace('',NS);ET.register_namespace('r',R)
tag=lambda x:f'{{{NS}}}{x}'
with ZipFile(source) as z:
    infos=z.infolist();parts={i.filename:z.read(i.filename) for i in infos}
wx=ET.fromstring(parts['xl/workbook.xml']);rels=ET.fromstring(parts['xl/_rels/workbook.xml.rels'])
targets={r.attrib['Id']:r.attrib['Target'] for r in rels}
paths={s.attrib['name']:targets[s.attrib[f'{{{R}}}id']] for s in wx.find(tag('sheets'))}
raw_styles={}
for name,pp in paths.items():
    pp=pp.lstrip('/');pp=pp if pp.startswith('xl/') else 'xl/'+pp
    raw_styles[name]={c.attrib['r']:int(c.attrib.get('s','0')) for rr in ET.fromstring(parts[pp]).find(tag('sheetData')) for c in rr}
newparts={}
affected=set(p['values'])|set(p['formulas'])|set(p['caches'])
for s in affected:
    part=paths[s].lstrip('/');part=part if part.startswith('xl/') else 'xl/'+part
    tree=ET.fromstring(parts[part]);data=tree.find(tag('sheetData'))
    rowmap={int(r.attrib['r']):r for r in data};cells={c.attrib['r']:c for r in data for c in r}
    e=p['extensions'].get(s)
    def getcell(addr):
        if addr in cells:return cells[addr]
        rn=int(re.search(r'\d+',addr)[0]);cn=ci(re.match(r'[A-Z]+',addr)[0])
        if rn not in rowmap:
            nr=ET.Element(tag('row'),{'r':str(rn)});rowmap[rn]=nr
            pos=next((i for i,r in enumerate(data) if int(r.attrib['r'])>rn),len(data));data.insert(pos,nr)
        rnstyle=min(rn,original[s].max_row)
        template=f'{e["template"]}{rnstyle}' if e and cn>e['old'] else f'{col(cn)}{rnstyle}'
        # Use native style indexes; openpyxl can intern equivalent StyleArrays
        # with new indexes when style_id is requested, without an export.
        style=raw_styles[s].get(template,0)
        cell=ET.Element(tag('c'),{'r':addr,'s':str(style)})
        row=rowmap[rn]
        pos=next((i for i,c in enumerate(row) if ci(re.match(r'[A-Z]+',c.attrib['r'])[0])>cn),len(row))
        row.insert(pos,cell);cells[addr]=cell
        return cell
    def setcache(cell,value):
        for name in ['v','is']:
            for child in list(cell):
                if child.tag==tag(name):cell.remove(child)
        if isinstance(value,(int,float)):
            cell.attrib.pop('t',None);ET.SubElement(cell,tag('v')).text=str(value)
        elif value is None:cell.attrib.pop('t',None)
        else:cell.set('t','str');ET.SubElement(cell,tag('v')).text=str(value)
    for addr,value in p['values'].get(s,{}).items():
        # Exporter can retain an empty <f/> when a source formula is replaced
        # with text. Its stored value is still the authored text; normalize
        # that empty formula away while transferring the authorized value.
        assert candidate[s][addr].value==value or (candidate[s][addr].value=='=' and candidate_values[s][addr].value==value),(s,addr,'authored text mismatch')
        cell=getcell(addr)
        for child in list(cell):cell.remove(child)
        cell.set('t','inlineStr');isnode=ET.SubElement(cell,tag('is'));t=ET.SubElement(isnode,tag('t'))
        t.text=str(value);t.set('{http://www.w3.org/XML/1998/namespace}space','preserve')
    for addr,f in p['formulas'].get(s,{}).items():
        assert candidate[s][addr].value==f,(s,addr,'authored formula mismatch')
        cell=getcell(addr)
        for child in list(cell):cell.remove(child)
        ET.SubElement(cell,tag('f')).text=f[1:]
        setcache(cell,p['caches'][s][addr])
    for addr,value in p['caches'].get(s,{}).items():
        cell=getcell(addr);assert cell.find(tag('f')) is not None,(s,addr,'cache without formula')
        setcache(cell,value)
    edited=set(p['values'].get(s,{}))|set(p['formulas'].get(s,{}))
    for rn in {int(re.search(r'\d+',a)[0]) for a in edited}:
        height=candidate[s].row_dimensions[rn].height
        if height:rowmap[rn].set('ht',str(height));rowmap[rn].set('customHeight','1')
    if s in p['widths']:
        cols=tree.find(tag('cols'));assert cols is not None
        for c,width in p['widths'][s].items():
            index=ci(c)
            assert not any(int(item.attrib['min'])<=index<=int(item.attrib['max']) for item in cols)
            ET.SubElement(cols,tag('col'),{'min':str(index),'max':str(index),'width':str(width),'customWidth':'1'})
    # Expand native filter only where the responsibilities extended the table.
    if s in p['filters']:
        af=tree.find(tag('autoFilter'))
        if af is None:
            af=ET.Element(tag('autoFilter'))
            after={'sheetData','sheetCalcPr','sheetProtection','protectedRanges','scenarios'}
            pos=max(i for i,el in enumerate(tree) if el.tag.split('}')[-1] in after)+1
            tree.insert(pos,af)
        af.set('ref',p['filters'][s])
    # Source dimensions are preserved or expanded, never contracted.
    maxrow=max(rowmap);maxcol=max(ci(re.match(r'[A-Z]+',a)[0]) for a in cells)
    tree.find(tag('dimension')).set('ref',f'A1:{col(maxcol)}{maxrow}')
    newparts[part]=ET.tostring(tree,encoding='utf-8',xml_declaration=True)
with ZipFile(output,'w') as z:
    for info in infos:z.writestr(info,newparts.get(info.filename,parts[info.filename]))

# Verify the exported workbook independently without writing through openpyxl.
b=load_workbook(output,data_only=False);bc=load_workbook(output,data_only=True)
assert b.sheetnames==original.sheetnames
for s in b.sheetnames:
    assert b[s].freeze_panes==original[s].freeze_panes
    assert str(b[s].merged_cells)==str(original[s].merged_cells)
    assert b[s].auto_filter.ref==p['filters'].get(s,original[s].auto_filter.ref)
    for row in original[s]:
        for cell in row:
            a=cell.coordinate
            expected=p['values'].get(s,{}).get(a,p['formulas'].get(s,{}).get(a,cell.value))
            assert b[s][a].value==expected,(s,a,'value')
            assert b[s][a]._style==cell._style,(s,a,'existing style')
            if cell.data_type=='f':
                expectedcache=p['values'].get(s,{}).get(a,p['caches'].get(s,{}).get(a,oc[s][a].value))
                assert bc[s][a].value==expectedcache,(s,a,'formula cache')
    for a,value in p['values'].get(s,{}).items():assert b[s][a].value==value
    for a,value in p['formulas'].get(s,{}).items():assert b[s][a].value==value
    for row in bc[s]:
        for cell in row:assert cell.data_type!='e',(s,cell.coordinate,'formula error')
for r in range(1,137):
    for c in 'ABCDEF':assert b['Cuadro'][f'{c}{r}'].value==original['Cuadro'][f'{c}{r}'].value
for r in [3,13,22,23,25,26]:
    for c in range(1,17 if p.get('navigation_update') else 12):assert b['Menú final'].cell(r,c).fill.fgColor.rgb.endswith('FFC7CE'),('red',r,c)
assert len({bc['Mapa legacy'][f'A{r}'].value for r in range(2,42)})==40
last_menu=48 if p.get('navigation_update') else 27
active={bc['Menú final'][f'B{r}'].value for r in range(2,last_menu+1) if bc['Menú final'][f'I{r}'].value=='Mantener opción'}
assert len(active)==(40 if p.get('navigation_update') else 20)
for r in range(2,42):
    assert bc['Mapa legacy'][f'F{r}'].value in active
    for c in range(11,19):assert bc['Mapa legacy'].cell(r,c).value,('missing owner',r,c)
for r in range(2,137):
    for c in range(14,22):assert bc['Cuadro'].cell(r,c).value,('missing role owner',r,c)
for r in range(2,10):
    role=bc['Resumen por rol'][f'A{r}'].value
    count=len({bc['Cuadro'][f'B{i}'].value for i in range(2,137) if bc['Cuadro'][f'A{i}'].value==role})
    assert bc['Resumen por rol'][f'F{r}'].value==count
    assert sum(bc['Resumen por rol'][f'{c}{r}'].value for c in 'BCDEJ')==count
assert bc['Resumen por rol']['D8'].value==0 and bc['Resumen por rol']['J8'].value==1
for r in range(2,last_menu+1):
    expected=sum(bc['Mapa legacy'][f'F{i}'].value==bc['Menú final'][f'B{r}'].value for i in range(2,42))
    assert bc['Menú final'][f'G{r}'].value==expected
assert bc['Cuadro']['N37'].value=='Administrador'
assert 'Jefe de Tienda' in bc['Cuadro']['N19'].value
assert 'bono' in bc['Cuadro']['Q19'].value and 'primer' in bc['Cuadro']['T19'].value
assert hashlib.sha256(source.read_bytes()).hexdigest()==before
with ZipFile(output) as z:
    assert z.read('xl/styles.xml')==parts['xl/styles.xml']
    assert all(z.read(name)==data for name,data in parts.items() if name not in newparts)
if p.get('navigation_update'):
    assert bc['Menú final']['B28'].value=='Centro de Trabajo'
    assert bc['Menú final']['I19'].value=='Agrupador (sin página)'
    for r in range(2,42):
        dest=bc['Mapa legacy'][f'F{r}'].value
        assert bc['Mapa legacy'][f'T{r}'].value==dest==bc['Mapa legacy'][f'U{r}'].value
    for r in range(2,137):
        assert bc['Cuadro'][f'J{r}'].value==bc['Cuadro'][f'W{r}'].value==bc['Cuadro'][f'X{r}'].value
    assert len({bc['Menú final'][f'B{r}'].value for r in range(2,49)})==47
print(json.dumps({'output':str(output.resolve()),'pdf_rows_preserved':135,'concepts_with_responsibilities':40,'role_concept_rows_with_responsibilities':135,'active_options':len(active),'red_options':6,'source_unchanged':True,'original_styles_and_unrelated_parts_preserved':True,'formula_errors':0,'roles_pdf':8,'additional_management_actor':'Administrador / Gerencia','menu_and_card_same_destination_verified':bool(p.get('navigation_update'))},ensure_ascii=False))
