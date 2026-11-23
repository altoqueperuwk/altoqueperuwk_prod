import json
import re
import zipfile
import xml.etree.ElementTree as E
from pathlib import Path
root=Path('D:/empresa/altoqueperuwk_prod')
n={'s':'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
def read(file):
 z=zipfile.ZipFile(file)
 shared=[''.join(x.itertext()) for x in E.fromstring(z.read('xl/sharedStrings.xml'))] if 'xl/sharedStrings.xml' in z.namelist() else []
 s=E.fromstring(z.read('xl/worksheets/sheet1.xml'))
 cells={x.get('r'):x for x in s.findall('.//s:c',n)}
 def value(address):
  c=cells.get(address)
  if c is None:return None
  if c.get('t')=='inlineStr':return ''.join(c.find('s:is',n).itertext())
  v=c.find('s:v',n)
  return shared[int(v.text)] if c.get('t')=='s' else v.text if v is not None else None
 notes={}
 totalnotes=0
 for p in z.namelist():
  if 'comments' in p.lower() and p.endswith('.xml'):
   for c in E.fromstring(z.read(p)).findall('.//s:comment',n):
    totalnotes+=1
    notes[c.get('ref')]=''.join(c.find('s:text',n).itertext())
 styles=E.fromstring(z.read('xl/styles.xml'))
 custom={int(x.get('numFmtId')):x.get('formatCode') for x in styles.findall('s:numFmts/s:numFmt',n)}
 xf=styles.find('s:cellXfs',n)
 def nf(address):
  i=int(xf[int(cells[address].get('s',0))].get('numFmtId',0))
  return custom.get(i,i)
 return z,s,cells,value,notes,totalnotes,nf
z,s,c,v,notes,total,nf=read(root/'outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx')
oz,os,oc,ov,onotes,ototal,onf=read(root/'tmp/spreadsheets/roles-esquema-20261031/matriz-antes-de-auditoria-profunda.xlsx')
assert len(E.fromstring(z.read('xl/workbook.xml')).find('s:sheets',n))==1
for r in range(9,133):
 for a in 'ABCDG':assert v(f'{a}{r}')==ov(f'{a}{r}'),(a,r)
 if r not in {43,44,45,*range(75,82)}:assert v(f'F{r}')==ov(f'F{r}')
 assert nf(f'D{r}')==onf(f'D{r}')
 assert 'PDF:' in v(f'E{r}') and 'Propuesta:' in v(f'E{r}')
 assert 'Inferencia de reutilización (directriz corregida)' in notes[f'F{r}']
 assert 'REVISIÓN DETALLADA DOM' in notes[f'F{r}']
 def pdf_prefix(text):return re.split(r'\sLegacy:|\sPropuesta:',re.sub(r'\s+',' ',text))[0].strip()
 assert pdf_prefix(v(f'E{r}'))==pdf_prefix(ov(f'E{r}'))
 assert v(f'G{r}')
assert total==len(notes)==149,(total,len(notes))
for r in range(138,158):
 assert 'ABIERTO Y LEÍDO' in notes[f'F{r}']
 assert 'DESPLAZAMIENTO' in notes[f'F{r}']
 assert 'LÍMITES' in notes[f'F{r}']
for r in range(158,161):assert 'propuesta' in notes[f'F{r}'].lower()
assert 'Sueldos conserva' in notes['G8']
assert 'Grupos por DNI' in '\n'.join(v(f'G{r}') for r in range(138,161))
tables=[E.fromstring(z.read(p)) for p in z.namelist() if re.fullmatch('xl/tables/table[0-9]+.xml',p)]
assert len(tables)==2
assert set(t.get('ref') for t in tables)=={'A8:G132','A137:G160'}
for t in tables:
 assert len(t.find('s:tableColumns',n))==7
 assert t.find('s:autoFilter',n) is not None
assert s.find('s:sheetViews/s:sheetView/s:pane',n).get('ySplit')=='8'
assert [v(f'{a}8') for a in 'ABCDEFG']==['Rol','Concepto','Tipo','Monto','Observación','Opción Legacy','Sistema']
catalog=[v(f'G{r}') for r in range(138,161)]
assert len(set(catalog))==23
assert sum(v(f'C{r}')=='Conservada' for r in range(138,161))==20
assert sum(v(f'C{r}')=='Nueva' for r in range(138,161))==3
assert v('G141')=='Sueldos' and v('G11')=='Sueldos'
assert v('F44').startswith('Parcial') and v('F45').startswith('Parcial')
assert 'CTS solo figura' in re.sub(r'\s+',' ',v('E141'))
assert 'Admin General' in v('E156')
assert 'Sin canal' not in v('E75') or 'TikTok' in v('E75')
assert all(v(f'G{r}') in catalog for r in range(9,133))
assert not any(x.get('t')=='e' for x in c.values())
facts=json.loads((root/'tmp/spreadsheets/roles-esquema-20261031/legacy-dom-facts.json').read_text(encoding='utf-8'))
flat={x for group in facts['menu'].values() for x in group}
assert {v(f'F{r}') for r in range(138,158)}==flat
deep=json.loads((root/'tmp/spreadsheets/roles-esquema-20261031/legacy-deep-audit.json').read_text(encoding='utf-8'))
assert len(deep['audited'])==20
assert {a['legacy'] for a in deep['audited']}==flat
assert all(a['opened'] and a['scroll'] and a['limits'] for a in deep['audited'])
print(json.dumps({'hojas':1,'tablas_filtrables':2,'filas_pdf':124,'montos_formatos_y_fuente_pdf_conservados':True,'catalogo':23,'legacy_conservadas':20,'ampliaciones':3,'notas_actualizadas':149,'sin_menus_legacy_omitidos':True,'errores_excel':0},ensure_ascii=False))
