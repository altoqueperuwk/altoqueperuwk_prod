"""Navigation mapping only: keep compensation rules, roles and PDF inputs."""
from pathlib import Path
from collections import Counter
import json
from openpyxl import load_workbook
from openpyxl.utils import get_column_letter as col
root=Path('tmp/esquema-roles-20261102')
source='outputs/esquema-responsabilidades-20261102/Esquema_Roles_Conceptos_responsabilidades.xlsx'
w=load_workbook(source,data_only=False);old=load_workbook(source,data_only=True)
values={};formulas={};caches={}
def put(s,a,v):
    if w[s][a].value!=v:values.setdefault(s,{})[a]=v
def cache(s,a,v):caches.setdefault(s,{})[a]=v
def formula(s,a,f,v):
    if w[s][a].value!=f:formulas.setdefault(s,{})[a]=f
    cache(s,a,v)

# One concept-specific page per incident family. Detector rewards link to the
# same incident when they concern the same fact; they are not a second capture.
incident={20:'Falta de Uniforme Completo',21:'Indisciplina Recurrente Activa',22:'Error de Datos',23:'Abandono de Chat',24:'Mal Flujo CMR / Safety',25:'Dejar Conversación / Proceso al Aire',26:'Error en Registro Manual o Código',27:'Error de Supervisión',28:'Queja Tardía / Omisión de Reporte',34:'Descuadre',35:'Cierre Diario Incompleto',36:'Retraso de Vouchers',37:'Errores de Pago',38:'Error con Solución',39:'Error sin Solución',40:'Error en Cuadro de Comisiones',41:'Auditoría Antifraude'}
newtargets={**incident,19:'Cuadre Perfecto',29:incident[23],30:incident[26],31:incident[37],32:'Auditoría del Equipo',33:'Alerta Temprana'}
for r,name in newtargets.items():put('Mapa legacy',f'F{r}',name)
put('Menú final','B19','Incidencias')
put('Menú final','D19','No (agrupador)')
put('Menú final','E19','Según opción específica y responsable del concepto')
put('Menú final','F19','Agrupa páginas específicas por concepto. Sin formulario general que obligue a elegir el tipo de incidencia.')
put('Menú final','H19','Legacy: Reportes de penalidad. Propuesta acordada: opciones específicas en el menú y cards de acceso; una sola incidencia para todas sus consecuencias.')
put('Menú final','I19','Agrupador (sin página)')
put('Menú final','J19','Subopciones específicas de incidencias')
put('Menú final','K19','Cada subopción conserva responsables y revisión de Cuadro N:U; no da permisos generales.')
put('Menú final','D20','Revisión de casos existentes')
put('Menú final','F20','Bandeja de revisión operativa. Abre el caso originado en la opción específica; no vuelve a registrar el hallazgo ni duplica bono/descuento.')
put('Menú final','H20','Página transversal de revisión autorizada; las capturas se abren desde la opción del concepto y comparten el mismo ID de incidencia.')

# Keep prior rows stable, including six red rows. Append the new access points.
newnames=['Centro de Trabajo']+list(incident.values())+['Cuadre Perfecto','Auditoría del Equipo','Alerta Temprana']
assert len(newnames)==len(set(newnames))==21
byname={old['Menú final'][f'B{r}'].value:r for r in range(2,28)}
byname.pop('Reportes de penalidad');byname['Incidencias']=19
for r,name in enumerate(newnames,28):byname[name]=r
lastrow=48
for r,name in enumerate(newnames,28):
    center=name=='Centro de Trabajo'
    related=[mr for mr,dest in newtargets.items() if dest==name]
    actors=list(dict.fromkeys(old['Mapa legacy'][f'K{mr}'].value for mr in related))
    row={
     'A':'GENERAL' if center else 'CONTROL', 'B':name,'C':'Nueva (acceso rápido)' if center else 'Nueva (acceso específico)',
     'D':'No (redirige)' if center else ('Control y revisión' if name=='Cuadre Perfecto' else 'Sí (caso específico)'),
     'E':'Usuarios con permisos; mismas restricciones que el menú' if center else ' / '.join(actors),
     'F':'Cards agrupadas de Registrar, Revisar y Consultar; cada una abre la misma página del menú lateral.' if center else 'Página específica: formulario y tabla del concepto, sin selector de tipo genérico. Reutiliza el registro compartido de incidencias.',
     'H':'Acceso adicional, no reemplaza menú ni registra datos. No cambia permisos y no duplica páginas.' if center else 'Acceso propuesto, no funcionalidad acreditada en legacy. Compartir ID del hecho, afectados, evidencia y decisiones; no crear una segunda incidencia desde auditoría.',
     'I':'Mantener opción','J':'Página propia; misma página desde menú y card',
     'K':'Mismos permisos, alcance de equipo y revisión del destino; nadie se autoaprueba.' if center else 'Ver Cuadro N:U y Mapa legacy K:R; conservar excepciones del jefe y conflictos.'}
    if name=='Errores de Pago':
        row['F']='Hallazgo de monto/cuenta y su clasificación revisada. Detección por Facturación y responsabilidad de Pagos comparten caso; no todo error es automáticamente crítico.'
    if name=='Auditoría Antifraude':row['F']='Registro de hallazgo, investigación, descargo y decisión; anulación de comisiones solo tras resolución autorizada.'
    for c,v in row.items():put('Menú final',f'{c}{r}',v)
    formula('Menú final',f'G{r}',f'=COUNTIF(\'Mapa legacy\'!$F$2:$F$41,B{r})',len(related))

navheaders=['Grupo en Centro de Trabajo','Card / Acceso Rápido','Destino Compartido (Menú y Card)','Visibilidad Propuesta','Experiencia del Acceso']
for i,h in enumerate(navheaders,12):put('Menú final',f'{col(i)}1',h)
red={3,13,22,23,25,26}
groups={2:'Consultar Resultados',4:'Gestionar Asistencia',5:'Consultar Resultados',6:'Gestionar y Configurar',7:'Registrar Actividad',8:'Registrar Actividad',9:'Registrar Actividad',10:'Registrar Actividad',11:'Registrar Actividad',12:'Registrar Actividad',14:'Registrar Actividad',15:'Registrar Actividad',16:'Registrar Actividad',17:'Registrar Actividad',18:'Registrar Actividad',20:'Revisar Pendientes',21:'Revisar Pendientes',24:'Gestionar y Configurar',27:'Consultar Resultados'}
for r in range(2,lastrow+1):
    name=values.get('Menú final',{}).get(f'B{r}',old['Menú final'][f'B{r}'].value if r<=27 else None)
    if r in red:
        data=['Sin card propia','Sin card propia','Integración indicada en columna J','No se expone como opción independiente','Conservar la función donde se integre; no crear otra página.']
    elif r==19:
        data=['Agrupador','Cards de las subopciones','No hay página genérica de captura','Según cada subopción','Agrupa las opciones específicas del menú; sin formulario adicional.']
    elif r==28:
        data=['Entrada de Accesos Rápidos','Centro de Trabajo','Centro de Trabajo','Solo destinos autorizados para el usuario','Cards de acceso y contadores; no sustituye sidebar ni concede acceso.']
    else:
        group=groups.get(r,'Revisar Pendientes' if name=='Cuadre Perfecto' else 'Registrar Incidencia / Hallazgo')
        data=[group,name,name,'Permiso del destino + equipo/vigencia; según Cuadro N:U','Misma página, formulario y caso desde menú o card. Sin selector genérico de incidencia.']
    for c,v in zip('LMNOP',data):put('Menú final',f'{c}{r}',v)

# Exact lookup links make the equivalence filterable from each concept/role.
for c,h in zip('STU',['Grupo de Acceso Rápido','Card / Acceso Rápido','Destino Compartido']):put('Mapa legacy',f'{c}1',h)
for c,h in zip('VWX',['Grupo de Acceso Rápido','Card / Acceso Rápido','Destino Compartido']):put('Cuadro',f'{c}1',h)
for mr in range(2,42):
    dest=newtargets.get(mr,old['Mapa legacy'][f'F{mr}'].value);nr=byname[dest]
    for mc,nc in zip('STU','LMN'):
        result=values['Menú final'][f'{nc}{nr}']
        f=f'=INDEX(\'Menú final\'!${nc}$2:${nc}${lastrow},MATCH($F{mr},\'Menú final\'!$B$2:$B${lastrow},0))'
        formula('Mapa legacy',f'{mc}{mr}',f,result)
for r in range(2,137):
    concept=old['Cuadro'][f'B{r}'].value
    mr=next(i for i in range(2,42) if old['Mapa legacy'][f'A{i}'].value==concept)
    dest=newtargets.get(mr,old['Mapa legacy'][f'F{mr}'].value)
    cache('Cuadro',f'J{r}',dest)
    for cc,mc in zip('VWX','STU'):
        f=f'=INDEX(\'Mapa legacy\'!${mc}$2:${mc}$41,MATCH($B{r},\'Mapa legacy\'!$A$2:$A$41,0))'
        formula('Cuadro',f'{cc}{r}',f,caches['Mapa legacy'][f'{mc}{mr}'])

count=Counter(newtargets.get(i,old['Mapa legacy'][f'F{i}'].value) for i in range(2,42))
for name,r in byname.items():cache('Menú final',f'G{r}',count[name])
for r in range(2,10):
    role=old['Resumen por rol'][f'A{r}'].value
    unique={old['Cuadro'][f'B{i}'].value for i in range(2,137) if old['Cuadro'][f'A{i}'].value==role}
    own=set()
    for concept in unique:
        mr=next(i for i in range(2,42) if old['Mapa legacy'][f'A{i}'].value==concept)
        if old['Mapa legacy'][f'D{mr}'].value=='Gana' and old['Mapa legacy'][f'I{mr}'].value=='Registro y validación':own.add(newtargets.get(mr,old['Mapa legacy'][f'F{mr}'].value))
    if role.startswith('Atención') or role.startswith('Jefe de Tienda'):own.add('Safetypay')
    put('Resumen por rol',f'G{r}',', '.join(sorted(own)))
put('Resumen por rol','A11','Conceptos y responsabilidades sin cambio. Capturas actualizadas a opciones específicas; Centro de Trabajo ofrece cards a esas mismas páginas, con los mismos permisos. Revisiones de terceros no equivalen a capturas propias. No aplica Virtual separado en J.')

put('Notas','A11','Menú final: 47 entradas de referencia = 40 páginas/opciones propuestas, 1 agrupador Incidencias sin página y 6 opciones en rojo sin acceso independiente. Incluye Centro de Trabajo y 20 accesos específicos añadidos; no equivale a 47 módulos implementados.')
put('Notas','A14','Cuadro V:X y Mapa legacy S:U enlazan cada concepto con el grupo/card/destino definido en Menú final L:P. Roles, condiciones y evidencia conservan su definición en Cuadro N:U. Filtros de menú incluyen filas nuevas.')
put('Notas','A21','Acuerdo: opciones específicas permanecen en el menú lateral. Centro de Trabajo es un acceso rápido adicional por cards, no reemplazo del menú. La card y el menú abren exactamente la misma página.')
put('Notas','A22','Incidencias agrupa subopciones específicas: uniforme, indisciplina, datos, chat, descuadre, etc. Cada página predefine el concepto. La implementación puede compartir componentes y registro de casos sin exigir selector genérico al usuario.')
put('Notas','A23','Un hecho puede generar bono del detector y descuento de uno o varios responsables. Abandono, error manual y error de pago comparten destino entre detector/afectado; Auditoría de pagos revisa el caso existente, sin volver a registrarlo.')
put('Notas','A24','Visibilidad: mostrar cards y menú según permiso del destino, equipo y vigencia. Si el usuario no tiene permiso de la página, tampoco ve/abre su card. No se infieren permisos generales de un rol por estar en Centro de Trabajo.')
put('Notas','A25','Los nombres y destinos del nuevo menú son propuestas. Rutas técnicas, endpoints y diseño de cards se definirán al implementar; no se modifica la web ni se declara verificación DOM para los accesos nuevos. Se preservan importes/observaciones PDF y pendientes de negocio.')

preview={s:{c.coordinate:c.value for row in old[s] for c in row if w[s][c.coordinate].data_type=='f'} for s in w.sheetnames}
for s,cells in caches.items():preview[s].update(cells)
plan={'source':source,'output':'outputs/esquema-centro-trabajo-20261102/Esquema_Roles_Conceptos_menu_y_cards.xlsx','values':values,'formulas':formulas,'caches':caches,'preview':preview,
 'extensions':{'Cuadro':{'old':21,'last':24,'lastrow':136,'template':'U'},'Mapa legacy':{'old':18,'last':21,'lastrow':41,'template':'R'},'Menú final':{'old':11,'last':16,'lastrow':48,'template':'K'}},
 'filters':{'Cuadro':'A1:X136','Mapa legacy':'A1:U41','Menú final':'A1:P48'},
 'widths':{'Cuadro':{'V':30,'W':42,'X':42},'Mapa legacy':{'S':30,'T':42,'U':42},'Menú final':{'L':30,'M':42,'N':42,'O':48,'P':56}},
 'navigation_update':True,'new_menu_rows':list(range(28,49))}
root.joinpath('plan-centro-trabajo.json').write_text(json.dumps(plan,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps({'filas_menu':47,'paginas_propuestas':40,'agrupador':1,'opciones_rojo':6,'nuevos_accesos_especificos':20,'conceptos':40,'ediciones':sum(map(len,values.values())),'formulas':sum(map(len,formulas.values()))},ensure_ascii=False))
