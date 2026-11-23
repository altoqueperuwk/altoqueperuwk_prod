import collections
import json
import zipfile
import xml.etree.ElementTree as ET

file = 'D:/empresa/altoqueperuwk_prod/outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx'
n = {'s': 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
with zipfile.ZipFile(file) as z:
    workbook = ET.fromstring(z.read('xl/workbook.xml'))
    sheet = ET.fromstring(z.read('xl/worksheets/sheet1.xml'))
    shared = []
    if 'xl/sharedStrings.xml' in z.namelist():
        shared = [''.join(si.itertext()) for si in ET.fromstring(z.read('xl/sharedStrings.xml'))]
    def value(c):
        if c is None: return None
        if c.get('t') == 'inlineStr': return ''.join(c.find('s:is', n).itertext())
        v = c.find('s:v', n)
        if v is None: return None
        return shared[int(v.text)] if c.get('t') == 's' else v.text
    cells = {c.get('r'): c for c in sheet.findall('.//s:c', n)}
    assert len(workbook.find('s:sheets', n)) == 1
    assert [value(cells.get(f'{c}8')) for c in 'ABCDE'] == ['Rol','Concepto','Tipo','Monto','Observación']
    assert all(c[0] in 'ABCDE' and c[1:].isdigit() for c in cells)
    assert not any(c.get('t') == 'e' for c in cells.values())
    counts = collections.Counter()
    for r in range(9,133):
        for c in 'ABCDE': assert value(cells.get(f'{c}{r}')) is not None, (c,r)
        counts[' '.join(value(cells[f'A{r}']).split())] += 1
    assert sum(counts.values()) == 124
    assert value(cells['D9']) == '300'
    assert value(cells['D10']) == '200'
    assert all(cells[f'D{r}'].get('t') not in ('s','inlineStr') for r in [9,10,11])
    table_names = [x for x in z.namelist() if x.startswith('xl/tables/table') and x.endswith('.xml')]
    assert len(table_names) == 1
    table = ET.fromstring(z.read(table_names[0]))
    assert table.get('ref') == 'A8:E132'
    assert len(table.find('s:tableColumns', n)) == 5
    assert table.find('s:autoFilter', n) is not None
    pane = sheet.find('s:sheetViews/s:sheetView/s:pane', n)
    assert pane is not None and pane.get('ySplit') == '8'
    print(json.dumps({'hojas':1,'columnas':5,'registros':124,'filtros':True,'cabecera_fija':True,'errores_excel':0,'conceptos_por_rol':dict(counts)},ensure_ascii=False))
