import collections
import json
import re
import zipfile
import xml.etree.ElementTree as E
from pathlib import Path

root = Path('D:/empresa/altoqueperuwk_prod')
current = root / 'outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx'
backup = root / 'tmp/spreadsheets/roles-esquema-20261031/matriz-antes-de-legacy.xlsx'
ns = {'s': 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
def read(file):
    z = zipfile.ZipFile(file)
    shared = []
    if 'xl/sharedStrings.xml' in z.namelist():
        shared = [''.join(x.itertext()) for x in E.fromstring(z.read('xl/sharedStrings.xml'))]
    sheet = E.fromstring(z.read('xl/worksheets/sheet1.xml'))
    cells = {x.get('r'): x for x in sheet.findall('.//s:c',ns)}
    def value(address):
        x = cells[address]
        if x.get('t') == 'inlineStr': return ''.join(x.find('s:is',ns).itertext())
        v = x.find('s:v',ns)
        if v is None: return None
        if x.get('t') == 's': return shared[int(v.text)]
        return v.text
    styles=E.fromstring(z.read('xl/styles.xml'))
    custom={int(x.get('numFmtId')):x.get('formatCode') for x in styles.findall('s:numFmts/s:numFmt',ns)}
    xf=styles.find('s:cellXfs',ns)
    def numfmt(address):
        id=int(xf[int(cells[address].get('s',0))].get('numFmtId',0))
        return custom.get(id,id)
    return z,sheet,cells,value,numfmt

z,s,c,v,nf=read(current)
oz,os,oc,ov,onf=read(backup)
assert len(E.fromstring(z.read('xl/workbook.xml')).find('s:sheets',ns)) == 1
assert [v(f'{a}8') for a in 'ABCDEF'] == ['Rol','Concepto','Tipo','Monto','Observación','Opción Legacy']
assert all(re.fullmatch('[A-F][0-9]+',address) for address in c)
assert not any(x.get('t')=='e' for x in c.values())
norm=lambda x:' '.join(x.split())
statuses=collections.Counter()
roles=collections.Counter()
for r in range(9,133):
    for a in 'ABC': assert norm(v(f'{a}{r}')) == norm(ov(f'{a}{r}'))
    assert v(f'D{r}') == ov(f'D{r}')
    assert nf(f'D{r}') == onf(f'D{r}'),('number_format_changed',r,nf(f'D{r}'),onf(f'D{r}'))
    for a in 'ABCDEF': assert v(f'{a}{r}') is not None
    assert 'PDF:' in v(f'E{r}') and 'Propuesta:' in v(f'E{r}') and '(p.' in v(f'E{r}')
    statuses[v(f'F{r}').split('\n')[0]] += 1
    roles[norm(v(f'A{r}'))] += 1
assert statuses == {'Directa':37,'Parcial':45,'Sin específica visible':42},statuses
tables=[n for n in z.namelist() if re.fullmatch(r'xl/tables/table[0-9]+.xml',n)]
assert len(tables)==1
t=E.fromstring(z.read(tables[0]))
assert t.get('ref')=='A8:F132'
assert len(t.find('s:tableColumns',ns))==6
assert t.find('s:autoFilter',ns) is not None
pane=s.find('s:sheetViews/s:sheetView/s:pane',ns)
assert pane.get('ySplit')=='8'
comments=[]
for name in z.namelist():
    if 'comments' in name.lower() and name.endswith('.xml'):
        comments.extend(E.fromstring(z.read(name)).findall('.//s:comment',ns))
assert len(comments)==124, len(comments)
assert all(x.get('ref','').startswith('F') for x in comments)
assert all('https://registros-atk.vercel.app/' in ''.join(x.itertext()) for x in comments)
assert 'S/200' in v('E10') and 'compartida' in v('E10')
facts=json.loads((root/'tmp/spreadsheets/roles-esquema-20261031/legacy-dom-facts.json').read_text(encoding='utf-8'))
assert sum(map(len,facts['menu'].values()))==20
print(json.dumps({'hojas':1,'columnas':6,'conceptos':124,'roles':len(roles),'montos_y_formatos_pdf_conservados':True,'notas_dom':len(comments),'clasificacion':dict(statuses),'opciones_revisadas':20,'filtros_y_cabecera_fija':True,'errores_excel':0},ensure_ascii=False))
