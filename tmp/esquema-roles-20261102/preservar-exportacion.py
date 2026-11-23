"""Preserve original OOXML outside the six cells authored by Artifact Tool.

The exporter cannot retain this book's autofilters/MINIFS cached results.
Transfer only its authorized text edits and fitted row heights into the original
package, keeping all unaffected formulas, caches, styles and native parts intact.
No openpyxl authoring and no editing of the original file.
"""
from pathlib import Path
from zipfile import ZipFile
from xml.etree import ElementTree as ET
from xml.sax.saxutils import escape
import re, json, hashlib
from openpyxl import load_workbook

source=Path('C:/Users/Lenovo/Downloads/Esquema_Roles_Conceptos.xlsx')
output=Path('outputs/esquema-roles-safetypay-20261102/Esquema_Roles_Conceptos_corregido.xlsx')
before_hash=hashlib.sha256(source.read_bytes()).hexdigest()
candidate=load_workbook(output,data_only=False)
edits={'Menú final':(['D8','E8','F8','H8'],[8]),'Resumen por rol':(['G2','G3'],[2,3])}
original=load_workbook(source,data_only=False)
ns={'m':'http://schemas.openxmlformats.org/spreadsheetml/2006/main','r':'http://schemas.openxmlformats.org/officeDocument/2006/relationships'}
with ZipFile(source) as z:
    workbook=ET.fromstring(z.read('xl/workbook.xml'))
    rels=ET.fromstring(z.read('xl/_rels/workbook.xml.rels'))
    targets={r.attrib['Id']:r.attrib['Target'] for r in rels}
    paths={s.attrib['name']:targets[s.attrib['{'+ns['r']+'}id']] for s in workbook.find('m:sheets',ns)}
    replacements={}
    for sheet,(cells,rows) in edits.items():
        part=paths[sheet].lstrip('/')
        if not part.startswith('xl/'):part='xl/'+part
        text=z.read(part).decode('utf-8')
        for addr in cells:
            value=candidate[sheet][addr].value
            assert isinstance(value,str)
            pattern=rf'<c\b(?=[^>]*\br="{addr}")[^>]*?(?:/>|>.*?</c>)'
            match=re.search(pattern,text)
            assert match, (sheet,addr)
            style=re.search(r'\bs="([^"]+)"',match.group())
            attrs=f' s="{style[1]}"' if style else ''
            cell=f'<c r="{addr}"{attrs} t="inlineStr"><is><t xml:space="preserve">{escape(value)}</t></is></c>'
            text=text[:match.start()]+cell+text[match.end():]
        for row in rows:
            pattern=rf'<row\b(?=[^>]*\br="{row}")[^>]*>'
            match=re.search(pattern,text);assert match
            opening=re.sub(r'\s(?:ht|customHeight)="[^"]*"','',match.group())
            height=candidate[sheet].row_dimensions[row].height
            assert height and height>0
            opening=opening[:-1]+f' ht="{height}" customHeight="1">'
            text=text[:match.start()]+opening+text[match.end():]
        replacements[part]=text.encode('utf-8')
    source_parts={i.filename:z.read(i.filename) for i in z.infolist()}
    infos=z.infolist()
with ZipFile(output,'w') as z:
    for info in infos:z.writestr(info,replacements.get(info.filename,source_parts[info.filename]))

saved=load_workbook(output,data_only=False)
cached=load_workbook(output,data_only=True)
assert original.sheetnames==saved.sheetnames
changed=[]
for s in original.sheetnames:
    assert original[s].auto_filter.ref==saved[s].auto_filter.ref
    assert original[s].freeze_panes==saved[s].freeze_panes
    for row in original[s]:
        for c in row:
            actual=saved[s][c.coordinate]
            if c.value!=actual.value:
                assert s in edits and c.coordinate in edits[s][0],(s,c.coordinate)
                changed.append((s,c.coordinate,c.value,actual.value))
            assert c._style==actual._style,(s,c.coordinate,'style')
            assert cached[s][c.coordinate].data_type!='e',(s,c.coordinate,'error')
assert len(changed)==6
assert hashlib.sha256(source.read_bytes()).hexdigest()==before_hash
with ZipFile(output) as z:
    changed_parts=[p for p,content in source_parts.items() if z.read(p)!=content]
assert sorted(changed_parts)==sorted(replacements)
report={'changed_cells':changed,'changed_package_parts':changed_parts,'original_unchanged':True,'all_original_styles_filters_formulas_and_unaffected_caches_preserved':True,'formula_errors':0,'sheets':len(saved.sheetnames),'options':26,'output':str(output.resolve())}
Path('tmp/esquema-roles-20261102/verificacion-correccion.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(report,ensure_ascii=False,indent=2))
