import collections
import json
import zipfile
import xml.etree.ElementTree as E
from pathlib import Path

root=Path('D:/empresa/altoqueperuwk_prod')
n={'s':'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
def read(path):
    z=zipfile.ZipFile(path)
    shared=[]
    if 'xl/sharedStrings.xml' in z.namelist():
        shared=[''.join(x.itertext()) for x in E.fromstring(z.read('xl/sharedStrings.xml'))]
    s=E.fromstring(z.read('xl/worksheets/sheet1.xml'))
    cells={x.get('r'):x for x in s.findall('.//s:c',n)}
    def value(address):
        x=cells.get(address)
        if x is None:return None
        if x.get('t')=='inlineStr':return ''.join(x.find('s:is',n).itertext())
        v=x.find('s:v',n)
        return shared[int(v.text)] if x.get('t')=='s' else v.text if v is not None else None
    comments={}
    for p in z.namelist():
        if 'comments' in p.lower() and p.endswith('.xml'):
            for c in E.fromstring(z.read(p)).findall('.//s:comment',n):
                comments[c.get('ref')]=''.join(c.find('s:text',n).itertext())
    return z,s,cells,value,comments

z,s,c,v,notes=read(root/'outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx')
oz,os,oc,ov,onotes=read(root/'tmp/spreadsheets/roles-esquema-20261031/matriz-antes-de-sistema.xlsx')
for r in range(1,133):
    for a in 'ABCDEF':assert v(f'{a}{r}')==ov(f'{a}{r}'),(a,r)
for address,note in onotes.items():assert notes[address]==note
assert len(notes)==125,len(notes)
assert 'G8' in notes
assert len(E.fromstring(z.read('xl/workbook.xml')).find('s:sheets',n))==1
assert [v(f'{a}8') for a in 'ABCDEFG']==['Rol','Concepto','Tipo','Monto','Observación','Opción Legacy','Sistema']
assert all(v(f'G{r}') for r in range(9,133))
assert not any(x.get('t')=='e' for x in c.values())
options=collections.Counter(v(f'G{r}') for r in range(9,133))
assert len(options)==11 and sum(options.values())==124
table=E.fromstring(z.read('xl/tables/table1.xml'))
assert table.get('ref')=='A8:G132'
assert len(table.find('s:tableColumns',n))==7
assert table.find('s:autoFilter',n).get('ref')=='A8:G132'
assert s.find('s:sheetViews/s:sheetView/s:pane',n).get('ySplit')=='8'
assert v('G9')==v('G10')=='SafetyPay'
for r in range(9,133):
    if 'TIKTOK' in v(f'B{r}'):assert v(f'G{r}')=='Registro de Clientes'
print(json.dumps({'hojas':1,'columnas':7,'filas':124,'opciones_filtrables':len(options),'columnas_previas_conservadas':True,'notas_previas_conservadas':len(onotes),'filtro_sistema':True,'errores_excel':0},ensure_ascii=False))
