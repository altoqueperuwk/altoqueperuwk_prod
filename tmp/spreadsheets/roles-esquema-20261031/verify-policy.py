import json,re,zipfile,xml.etree.ElementTree as E
from pathlib import Path
root=Path('D:/empresa/altoqueperuwk_prod')
base=root/'tmp/spreadsheets/roles-esquema-20261031'
ns={'s':'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
def read(p):
 z=zipfile.ZipFile(p)
 strings=[''.join(n.itertext()) for n in E.fromstring(z.read('xl/sharedStrings.xml'))] if 'xl/sharedStrings.xml' in z.namelist() else []
 sh=E.fromstring(z.read('xl/worksheets/sheet1.xml'))
 cells={c.get('r'):c for c in sh.findall('.//s:c',ns)}
 def value(a):
  c=cells.get(a)
  if c is None:return None
  if c.get('t')=='inlineStr':return ''.join(c.find('s:is',ns).itertext())
  v=c.find('s:v',ns)
  return strings[int(v.text)] if c.get('t')=='s' else v.text if v is not None else None
 styles=E.fromstring(z.read('xl/styles.xml'))
 custom={int(x.get('numFmtId')):x.get('formatCode') for x in styles.findall('s:numFmts/s:numFmt',ns)}
 xfs=styles.find('s:cellXfs',ns)
 def fmt(a):
  n=int(xfs[int(cells[a].get('s',0))].get('numFmtId',0));return custom.get(n,n)
 comments=[]
 for f in z.namelist():
  if 'comments' in f.lower() and f.endswith('.xml'):
   comments.extend(E.fromstring(z.read(f)).findall('.//s:comment',ns))
 return z,sh,cells,value,fmt,comments
z,s,c,v,fmt,notes=read(root/'outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx')
oz,os,oc,ov,ofmt,onotes=read(base/'matriz-antes-de-resolver-pendientes.xlsx')
assert len(E.fromstring(z.read('xl/workbook.xml')).find('s:sheets',ns))==1
def prefix(text):return re.split(r'\sLegacy:|\sPropuesta:|\sDecisión',re.sub(r'\s+',' ',text))[0].strip()
for r in range(9,133):
 for col in 'ABCDF':assert v(f'{col}{r}')==ov(f'{col}{r}'),(col,r)
 assert fmt(f'D{r}')==ofmt(f'D{r}'),r
 assert prefix(v(f'E{r}'))==prefix(ov(f'E{r}')),r
 assert 'Decisión (' in v(f'E{r}') and '[R' in v(f'E{r}'),r
 if r not in [84,95]:assert v(f'G{r}')==ov(f'G{r}')
assert v('G84')==v('G95')=='Reportes de Penalidad'
tables=[E.fromstring(z.read(p)) for p in z.namelist() if re.fullmatch(r'xl/tables/table[0-9]+.xml',p)]
assert len(tables)==4
assert {t.get('ref') for t in tables}=={'A8:G132','A137:G160','A167:G176','A181:G201'}
assert all(t.find('s:autoFilter',ns) is not None for t in tables)
assert len(notes)==len({n.get('ref') for n in notes})==149
assert s.find('s:sheetViews/s:sheetView/s:pane',ns).get('ySplit')=='8'
assert not [x for x in c.values() if x.get('t')=='e']
systems={v(f'G{r}') for r in range(138,161)}
assert len(systems)==23 and all(v(f'G{r}') in systems for r in range(9,133))
assert sum(v(f'C{r}')=='Conservada' for r in range(138,161))==20
assert sum(v(f'C{r}')=='Nueva' for r in range(138,161))==3
expected=[9,14,8,10,8,8,8,7,23]
for i,r in enumerate(range(168,177)):
 menu=re.sub(r'\s+',' ',v(f'B{r}')).split('; ')
 assert len(menu)==len(set(menu))==int(float(v(f'D{r}')))==expected[i],r
 assert set(menu)<=systems
 assert c[f'D{r}'].find('s:f',ns) is not None
 if r<176:assert not {'Sueldos','Administración','Cierre Mensual','Archivo Mensual','Grupos por DNI','Historial de Cambios'}&set(menu),r
assert {v(f'A{r}') for r in range(182,202)}=={f'R{i:02}' for i in range(1,21)}
md=(root/'outputs/roles-esquema-20261031/decisiones-mapeo-compensaciones.md').read_text(encoding='utf-8')
assert not re.search(r'\|\n\n\|',md)
assert 'no se presentan como pruebas ya realizadas' in md
assert 'sin modificar' not in md or 'inferencia' in md
print(json.dumps({'hojas':1,'tablas_filtrables':4,'conceptos_pdf':124,'importes_formatos_y_fuente_original_preservados':True,'catalogo_global':23,'roles':9,'decisiones':20,'menus_por_rol':expected,'notas_sin_duplicados':149,'errores_excel':0,'archivo_md':True},ensure_ascii=False))
