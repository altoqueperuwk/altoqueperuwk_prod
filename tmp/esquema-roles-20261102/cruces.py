import json, collections, numbers
from pathlib import Path
from openpyxl import load_workbook
source=Path('C:/Users/Lenovo/Downloads/Esquema_Roles_Conceptos.xlsx')
w=load_workbook(source,data_only=True)
raw=load_workbook(source,data_only=False)
data=[dict(zip([c.value for c in w['Cuadro'][1]],r))|{'row':i} for i,r in enumerate(w['Cuadro'].iter_rows(min_row=2,values_only=True),2)]
menus=[{'row':i,'section':r[0],'option':r[1],'origin':r[2],'capture':r[3],'actor':r[4],'concepts_cached':r[6]} for i,r in enumerate(w['Menú final'].iter_rows(min_row=2,values_only=True),2)]
maps=[{'row':i,'concept':r[0],'type':r[1],'roles':r[2],'nature':r[3],'section':r[4],'option':r[5],'legacy':r[6],'status':r[7],'arrival':r[8],'note':r[9]} for i,r in enumerate(w['Mapa legacy'].iter_rows(min_row=2,values_only=True),2)]
byconcept={r['concept']:r for r in maps}
roles=list(dict.fromkeys(r['Rol'] for r in data))
counts=collections.Counter(r['Concepto'] for r in data)
issues=[]
for r in data:
    if r['Concepto'] not in byconcept:issues.append(('unmapped',r['row']))
    else:
        m=byconcept[r['Concepto']]
        for a,b in [('Sección (menú)','section'),('Opción','option'),('Naturaleza','nature'),('Cómo llega el dato','arrival'),('Estado vs legacy','status')]:
            if r[a]!=m[b]:issues.append(('cached_lookup',r['row'],a,r[a],m[b]))
for m in menus:
    actual=sum(x['option']==m['option'] for x in maps)
    if m['concepts_cached']!=actual:issues.append(('menu_count',m['row'],m['concepts_cached'],actual))
for r in w['Conceptos únicos'].iter_rows(min_row=2):
    concept=r[0].value
    actualroles={x['Rol'] for x in data if x['Concepto']==concept}
    for j in range(2,10):
        expect=int(w['Conceptos únicos'].cell(1,j+1).value in actualroles)
        if r[j].value!=expect:issues.append(('roleflag',r[j].coordinate,r[j].value,expect))
    if r[10].value!=len(actualroles):issues.append(('roles_count',concept))
    nums=[x['Monto'] for x in data if x['Concepto']==concept and isinstance(x['Monto'],numbers.Number)]
    if (r[12].value,r[13].value)!=(min(nums,default=0),max(nums,default=0)):issues.append(('minmax',concept,r[12].value,r[13].value))
    if byconcept[concept]['roles']!=len(actualroles):issues.append(('map_roles',concept))
role_summary=[]
for role in roles:
    rows=[r for r in data if r['Rol']==role]
    unique={r['Concepto']:r for r in rows}
    expected=[sum(r['Naturaleza']=='Gana' and r['Cómo llega el dato']=='Se registra' for r in unique.values()),sum(r['Naturaleza']=='Gana' and r['Cómo llega el dato']!='Se registra' for r in unique.values()),sum(r['Naturaleza']=='Descuenta' and r['Cómo llega el dato']=='Automático' for r in unique.values()),sum(r['Naturaleza']=='Descuenta' and r['Cómo llega el dato']=='Automático (confirmar)' for r in unique.values())]
    sr=next(r for r in w['Resumen por rol'].iter_rows(min_row=2,values_only=True) if r[0]==role)
    if any(abs(a-b)>1e-8 for a,b in zip(expected,sr[1:5])) or sum(expected)!=round(sr[5]):issues.append(('role_summary',role,expected,sr[1:6]))
    capture=sorted({r['Opción'] for r in rows if r['Cómo llega el dato']=='Se registra' and r['Naturaleza']=='Gana'})
    listed=sorted(sr[6].split(', '))
    if listed!=capture:issues.append(('capture_list',role,listed,capture))
    role_summary.append({'role':role,'detail_rows':len(rows),'concepts':len(unique),'capture_options':len(capture),'options':capture,'counts':expected})
duplicates=[{'role':a,'concept':b,'rows':[r['row'] for r in data if r['Rol']==a and r['Concepto']==b]} for (a,b),n in collections.Counter((r['Rol'],r['Concepto']) for r in data).items() if n>1]
out={'sheets':len(w.worksheets),'data_rows':len(data),'role_concepts':len(set((r['Rol'],r['Concepto']) for r in data)),'concepts':len(counts),'roles':len(roles),'menus':menus,'origins':dict(collections.Counter(m['origin'] for m in menus)),'sections':dict(collections.Counter(m['section'] for m in menus)),'arrival':dict(collections.Counter(m['arrival'] for m in maps)),'nature':dict(collections.Counter(m['nature'] for m in maps)),'unmatched_menus':[m for m in maps if m['option'] not in {x['option'] for x in menus}],'unmatched_concepts':sorted(set(byconcept)-set(counts)),'formula_errors':issues,'role_summary':role_summary,'duplicates':duplicates,'amount_formats':[{'row':r['row'],'concept':r['Concepto'],'amount':r['Monto'],'format':raw['Cuadro'].cell(r['row'],5).number_format} for r in data if not isinstance(r['Monto'],numbers.Number) or '%' in raw['Cuadro'].cell(r['row'],5).number_format]}
Path('tmp/esquema-roles-20261102/cruces.json').write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(out,ensure_ascii=False,indent=2))
