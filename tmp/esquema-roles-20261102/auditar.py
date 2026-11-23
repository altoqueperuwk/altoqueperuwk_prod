import json, hashlib
from pathlib import Path
from collections import Counter
from openpyxl import load_workbook

source = Path('C:/Users/Lenovo/Downloads/Esquema_Roles_Conceptos.xlsx')
wb = load_workbook(source, data_only=False)
cached = load_workbook(source, data_only=True)
result = {'source':str(source),'sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'sheets':[]}
for ws in wb.worksheets:
    rows=[]; formulas=[]; comments=[]; errors=[]; links=[]
    for cells in ws:
        nonempty={c.column_letter:c.value for c in cells if c.value is not None}
        if nonempty: rows.append({'row':cells[0].row,'cells':nonempty})
        for c in cells:
            if c.data_type=='f': formulas.append({'cell':c.coordinate,'formula':c.value,'cached':cached[ws.title][c.coordinate].value})
            if c.data_type=='e': errors.append({'cell':c.coordinate,'error':c.value})
            if c.comment: comments.append({'cell':c.coordinate,'text':c.comment.text})
            if c.hyperlink: links.append({'cell':c.coordinate,'target':c.hyperlink.target})
    sheet={'name':ws.title,'state':ws.sheet_state,'dimensions':ws.calculate_dimension(),'rows':rows,'formulas':formulas,'errors':errors,'comments':comments,'links':links,'merges':[str(r) for r in ws.merged_cells.ranges],'tables':[{'name':t.name,'ref':t.ref} for t in ws.tables.values()],'validations':[{'range':str(v.sqref),'type':v.type,'formula1':v.formula1} for v in ws.data_validations.dataValidation]}
    result['sheets'].append(sheet)
out=Path('tmp/esquema-roles-20261102/contenido.json')
out.write_text(json.dumps(result,ensure_ascii=False,indent=2,default=str),encoding='utf-8')
print(json.dumps({'sha256':result['sha256'],'sheets':[{k:s[k] for k in ['name','state','dimensions','tables','merges']} | {'nonempty_rows':len(s['rows']),'formulas':len(s['formulas']),'errors':s['errors'],'comments':len(s['comments']),'preview':s['rows'][:5]} for s in result['sheets']]},ensure_ascii=False,indent=2,default=str))
