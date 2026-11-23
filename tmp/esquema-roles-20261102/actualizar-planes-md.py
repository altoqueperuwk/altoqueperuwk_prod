"""Update planning documents from the accepted workbook; no application/SQL edits."""
from pathlib import Path
from collections import defaultdict
from urllib.parse import unquote
import json,re,os
from openpyxl import load_workbook

repo=Path.cwd();base=repo/'refactorizacion_compensaciones/plan-implementacion-20261031'
source=repo/'outputs/esquema-centro-trabajo-20261102/Esquema_Roles_Conceptos_menu_y_cards.xlsx'
w=load_workbook(source,data_only=True)
assert w['Cuadro'].max_row==136 and w['Mapa legacy'].max_row==41
snapshot={p.name:p.read_text(encoding='utf-8') for p in base.glob('*.md')}
changed=[]
def link(target,fromdir=base):
    return os.path.relpath(target,fromdir).replace('\\','/').replace(' ','%20')
def table(headers,rows):
    def clean(x):return str('' if x is None else x).replace('|','/').replace('\n','<br>')
    return '\n'.join(['| '+' | '.join(map(clean,headers))+' |','| '+' | '.join('---' for _ in headers)+' |']+['| '+' | '.join(map(clean,row))+' |' for row in rows])+'\n'
def write(path,text):
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(text.rstrip()+'\n',encoding='utf-8');changed.append(str(path.relative_to(repo)))
def money(c):
    v=c.value
    if not isinstance(v,(int,float)):return str(v)
    if '%' in c.number_format:return f'{v*100:g}%'
    return f'S/ {v:,.2f}'
def doclink(name,directory=base,label=None):return f'[{label or name}]({link(base/name,directory)})'
def preamble(title,directory=base):
    return f'# {title}\n\nActualizado: 02/11/2026. **Plan de implementación pendiente; no acredita despliegue ni cambios ejecutados.**\n\n'+f"[Índice vigente]({link(base/'README.md',directory)}) · [Contrato transversal]({link(base/'00-contrato-transversal.md',directory)}) · [Planes por rol]({link(base/'roles/README.md',directory)})\n\n"
source_link=f'[Excel de trabajo aceptado]({link(source)})'

menus=[]
for r in range(2,49):
    d={k:w['Menú final'].cell(r,c).value for k,c in {'section':1,'name':2,'origin':3,'capture':4,'actor':5,'addition':6,'count':7,'note':8,'decision':9,'integration':10,'review':11,'group':12,'card':13,'destination':14,'visibility':15,'experience':16}.items()};d['row']=r;menus.append(d)
active=[m for m in menus if m['decision']=='Mantener opción']
retired=[m for m in menus if m['decision']=='Sin opción independiente']
assert len(active)==40 and len(retired)==6
rules={}
for r in range(2,42):
    rules[w['Mapa legacy'].cell(r,1).value]={
      'id':f'C{r-1:02d}','row':r,'concept':w['Mapa legacy'].cell(r,1).value,
      **{k:w['Mapa legacy'].cell(r,c).value for k,c in {'option':6,'dom':8,'mode':9,'register':11,'review':12,'evidence':13,'condition':14,'scope':15,'basis':16,'pending':17,'display':18,'group':19,'card':20,'destination':21}.items()}}
assert len(rules)==40
economic=defaultdict(list)
for r in range(2,137):
    s=w['Cuadro'];role=s.cell(r,1).value;concept=s.cell(r,2).value
    economic[role].append({'row':r,'concept':concept,'detail':s.cell(r,3).value,'type':s.cell(r,4).value,'amount':money(s.cell(r,5)),'observation':s.cell(r,6).value,'option':s.cell(r,10).value,'register':s.cell(r,14).value,'review':s.cell(r,15).value,'evidence':s.cell(r,16).value,'condition':s.cell(r,17).value,'scope':s.cell(r,18).value,'basis':s.cell(r,19).value,'pending':s.cell(r,20).value,'display':s.cell(r,21).value,'group':s.cell(r,22).value,'card':s.cell(r,23).value,'destination':s.cell(r,24).value})
assert sum(map(len,economic.values()))==135
assert len({(role,e['concept']) for role,rows in economic.items() for e in rows})==124

# Preserve previous planning evidence, relocate its relative links and mark it
# historical so that it cannot silently override the accepted workbook.
archive=base/'antecedentes-20261031'
if not archive.exists():
    archive.mkdir()
    for name,body in snapshot.items():
        def relocate(m):
            t=m[1]
            if re.match(r'^(?:[a-zA-Z][\w+.-]*:|#)',t):return m.group()
            path,sep,frag=t.partition('#')
            absolute=(base/unquote(path)).resolve()
            return ']('+link(absolute,archive)+(sep+frag if sep else '')+')'
        body=re.sub(r'\]\(([^)]+)\)',relocate,body)
        notice='> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.\n\n'
        write(archive/name,notice+body)

role_files=[
 ('01-atencion-al-cliente.md','Atención al Cliente'),
 ('02-jefe-de-tienda.md','Jefe de Tienda (Norte / Sur / Lince)'),
 ('03-facturacion.md','Facturación'),
 ('04-jefe-superior-de-pagos.md','Jefe Superior de Pagos'),
 ('05-operador-alta-demanda.md','Operador de Alta Demanda (Pagos)'),
 ('06-encargada-cartera-media.md','Encargada de Cartera Media (Pagos)'),
 ('07-asistente-virtual-de-pagos.md','Asistente Virtual de Pagos'),
 ('08-diseno-y-marketing.md','Diseño y Marketing'),
 ('09-administrador.md','Administrador / Gerencia (gestión)')]

readme=preamble('Plan Vigente de Compensaciones')+f'''## Fuente y Alcance

Este paquete reemplaza el plan de navegación del 31/10 con el {source_link}. Conserva **40 conceptos, 135 filas económicas y 124 combinaciones distintas de rol/concepto**. Son ocho cargos beneficiarios del PDF y Administración como actor de gestión, sin asignarle sueldo ni beneficio por inferencia.

El menú tiene **47 entradas de referencia: 40 opciones/páginas propuestas, 1 agrupador y 6 opciones en rojo**. Incluye Centro de Trabajo y 20 accesos específicos nuevos. No significa 47 módulos independientes ni funciones ya implementadas. El [catálogo de navegación](28-menu-y-accesos.md) distingue cada estado.

## Lectura y Ejecución

1. Leer el [contrato común](00-contrato-transversal.md) y la [base operativa sin Compensaciones](../../docs/contexto-base-web-sin-compensaciones.md).
2. Elegir el [plan del rol](roles/README.md), diferenciando beneficiario, registrador y revisor.
3. Consultar [menú y cards](28-menu-y-accesos.md), [Centro de Trabajo](25-centro-de-trabajo.md), [páginas específicas y caso compartido](26-opciones-especificas-e-incidencias.md) y [matriz de conceptos](27-matriz-conceptos-y-responsables.md).
4. Ejecutar por dependencias la [secuencia de implementación](24-secuencia-y-validacion.md). No cerrar un rol solo porque tenga cards o menú visibles.

## Planes por Rol

'''+table(['Rol','Plan','Conceptos distintos / filas PDF'],[(role,doclink('roles/'+file,label='Abrir plan'),f"{len({x['concept'] for x in economic.get(role,[])})} / {len(economic.get(role,[]))}" if role in economic else 'Gestión; sin filas económicas PDF') for file,role in role_files])+'''
## Decisiones Vigentes

- Las opciones específicas permanecen en el menú lateral. Centro de Trabajo es un acceso rápido adicional; ambas entradas abren la misma página y exigen el mismo permiso/ámbito.
- Cada incidencia abre un formulario con concepto predefinido y su tabla. No obligar al usuario a escoger entre todos los tipos en un formulario general.
- Incidencias es un agrupador, no otra captura. Auditoría de Pagos revisa casos existentes; no vuelve a registrarlos.
- Asistencia, uniforme e indisciplina: jefe del equipo o administrador. Casos del propio jefe, personal sin jefe y conflictos escalan a Administración. Sede compartida no basta para autorizar.
- Registrar no equivale a aprobar ni descontar. Un hecho puede afectar asesor, jefe y detector; conservar un caso y consecuencias justificadas sin duplicación.
- Uniforme e indisciplina: separar pérdida del bono y descuento condicionado al bono ya perdido. Primer hecho, recurrencia y modalidad remota siguen pendientes donde lo indica la matriz.
- Se mantienen en rojo Estadísticas, Todos los Registros, Archivo Mensual, Alertas, Grupos por DNI e Historial de Cambios como accesos independientes. Integrar sus funciones indicadas sin borrar datos.
- Grupos por DNI se integra en Colaboradores: rol/cargo, sede, jefe responsable y vigencia. La auditoría cruzada no concede jefatura general.
- Pendientes de negocio no se resuelven inventando datos o habilitando pagos. La fuente real de Pancake aún no está disponible.

## Inventario Técnico por Opción

'''+table(['Plan','Destino vigente'],[
 (doclink(name,label=name.split('.',1)[0]), {'02-estadisticas.md':'Integrado en Dashboard; sin ruta nueva propia.','11-todos-los-registros.md':'Registro de Clientes y Reportes; TikTok conserva opción específica.','12-reportes-de-penalidad.md':'Agrupador Incidencias y páginas específicas.','13-auditoria-de-pagos.md':'Revisión de casos existentes, sin captura duplicada.','15-archivo-mensual.md':'Fuera de esta etapa; conservar datos históricos.','16-alertas.md':'Avisos y cards pendientes, sin página propia.','18-grupos-por-dni.md':'Equipo y vigencias dentro de Colaboradores.','19-historial-de-cambios.md':'Historial contextual; auditar también a Administración.','22-cierre-diario-de-pagos.md':'Cierre Diario Incompleto y controles existentes; no crear otra opción no incluida en Excel.','23-marketing.md':'Campañas de Marketing y Alerta Temprana.'}.get(name,'Adaptar al contrato vigente y al menú aceptado.')) for name in sorted(snapshot) if re.match(r'(?:0[1-9]|1\d|2[0-3])-',name)])+'''
Planes adicionales: [Registro de Clientes](29-registro-de-clientes.md), [TikTok Live](30-tiktok-live.md) y [Operación Extra](31-operacion-extra.md).

## Estado y Evidencia

Esta entrega modifica documentación. No cambia aplicación, SQL, permisos, cron, datos, pagos ni producción. Los [avances anteriores](../avances/atc-cierre-desarrollo-20261101.md) conservan su fecha y ámbito; no certifican los accesos nuevos. El DOM del 31/10 fue administrativo y de lectura, con límites documentados. Las versiones anteriores del plan se conservan como [antecedentes](antecedentes-20261031/README.md), sin autoridad sobre el nuevo acuerdo.
'''
write(base/'README.md',readme)

# Retain approved UI and engineering sections, replace outdated economic
# assumptions and the former 23-option navigation with the new contract.
oldcontract=snapshot['00-contrato-transversal.md']
ui=oldcontract[oldcontract.index('## 3. Composición Visual Obligatoria'):oldcontract.index('## 4. Estados y Contrato de Datos')]
engineering=oldcontract[oldcontract.index('## 6. Backend, Seguridad y Rendimiento'):]
contract=preamble('Contrato Transversal de Implementación')+f'''## 1. Fuentes y Precedencia

1. Acuerdos posteriores explícitos del usuario, incluido menú + cards, registro/revisión por concepto y supervisión de asuntos no bancarios.
2. {source_link}: Cuadro A:F conserva el PDF; N:U responsabilidades/condiciones, V:X navegación. Mapa legacy conserva cobertura DOM separada de propuestas.
3. PDF ESQUEMA 12, páginas 2–7, para concepto, tipo, importe y observación por cargo. No sustituir una condición por una coincidencia de importe del legacy.
4. Evidencia DOM documentada del 31/10: sesión administrativa de lectura, no prueba de pagos ni permisos de los otros roles.
5. Código local y [base operativa](../../docs/contexto-base-web-sin-compensaciones.md), como fuentes para reutilizar y verificar contratos, no para cerrar decisiones económicas pendientes.
6. AGENTS.md y skill [compensaciones-ui](C:/Users/Lenovo/.codex/skills/compensaciones-ui/SKILL.md) para diseño e implementación.

Las inferencias antiguas sobre primer hecho sin multa, exención remota automática de uniforme, liderazgo total/por persona, desempates, compatibilidad de premios, plazos de vouchers o base de error crítico NO se consideran acuerdos cerrados. Ver pendientes de cada concepto en [la matriz vigente](27-matriz-conceptos-y-responsables.md). No modificar periodos cerrados para imponer una inferencia nueva.

## 2. Menú, Identidad y Responsabilidad

Usar los nombres del [catálogo vigente](28-menu-y-accesos.md) para todos los roles. Mantener opciones específicas en sidebar y sus cards en Centro de Trabajo; compartir destino, permisos, formulario y registro. Incidencias solo agrupa. Un mismo rol no obtiene permisos por recibir una card o ser beneficiario de un concepto.

Son 47 entradas de referencia: 40 opciones funcionales propuestas, 1 agrupador y 6 entradas rojas fuera del menú independiente. No revivir las antiguas 23 opciones ni tratar esos conteos como funciones ya publicadas. Un acceso específico puede componer componentes y servicios compartidos sin duplicar backend.

Identidad: sesión autenticada → usuario → ficha/cargo/asignación vigentes. Los cuatro cargos de Pagos pueden compartir un rol técnico; no deducir cargo por nombre, correo o banco. Colaboradores concentra sede, jefe responsable y fechas de vigencia. Jefe de Tienda gestiona solo equipo asignado; la auditoría de Facturación/Pagos fuera de ese equipo no los convierte en jefatura laboral.

Administración es actor de gestión; representar a Gerencia requiere autorización. Sin revisor independiente válido, mantener pendiente de asignación. No conceder autoaprobación por falta de otro usuario. Sueldos, parámetros y cierre salarial siguen administrativos; consulta personal no revela nóminas ni cuentas de terceros. Los planes por rol son propuestas de tareas, no permisos ya instalados.

'''+ui+'''## 4. Estados, Caso y Efectos Económicos

Separar estado de operación del cliente, estado de revisión/elegibilidad y pago de Sueldos. Un color verde o una operación pagada no prueban un bono desembolsado.

El caso conserva ID del hecho, concepto predefinido, fecha, registrador, evidencia, afectados, jefe vigente, detector y versión. Sus consecuencias son líneas separadas: pérdida de bono, descuento al responsable, responsabilidad solidaria y premio al detector, únicamente cuando la regla lo permite.

Propuesta de revisión: borrador → presentado → en revisión → observado/confirmado/rechazado; anulación o ajuste con motivo e historial. Propuesta económica: pendiente/en seguimiento → habilitado/no cumple/no aplica → liquidación/pago posterior. Los nombres finales deben adaptarse al contrato existente, sin renombrar estados persistidos de forma destructiva.

Una denuncia pendiente no descuenta ni premia. Aprobar exige actor competente no implicado. Un hecho no origina dos casos al entrar por card, menú o auditoría; clave de idempotencia y unicidad por caso + afectado + concepto/efecto. La versión de regla no habilita cobrar de nuevo el mismo hecho. Rechazo, corrección, anulación y reversa deben reconciliar efectos abiertos; tras cierre, ajuste trazable sin borrar historia.

La consulta es de solo lectura. DTO y servidor limitan propiedad/equipo/cartera/función; los parámetros de usuario o sede no son prueba de permiso. Paginación y agregados en servidor, detalles bajo demanda y fechas America/Lima. Fuente ausente o consulta fallida = dato pendiente/error recuperable, no cero ni incumplimiento.

## 5. Reglas y Límites de Implementación

- Los 40 conceptos y sus 135 filas están definidos en [la matriz](27-matriz-conceptos-y-responsables.md) y en los planes por rol. No hardcodear tarifas salariales en componentes.
- Jefe/administrador gestionan asistencia, uniforme e indisciplina del equipo. Casos del jefe, conflicto, revisor beneficiario o ausencia de jefe escalan a Administración.
- Uniforme e indisciplina requieren evaluar bono ya perdido y efecto por incidencia por separado. No decidir todavía si el primer hecho también descuenta ni declarar uniforme remoto exento/aplicable sin confirmar.
- Tardanza fraccionada no aplica al Asistente Virtual; el bono general Sujeto a evaluación no equivale a cero. Horarios, tolerancia y justificaciones se validan antes de calcular.
- Registro Nuevo y TikTok: fuente propia verificable y primera operación pagada dentro de siete días conforme a la regla acordada. Pago Deuda exige devolución y comisión registrada; no basta una fila técnica Pagado. POS sin envío/Directo Caja no son elegibles solo por su estado. Reusar operaciones, sin duplicar captura ni atribuir al cargador bancario la captación comercial.
- Calificaciones: operación elegible y respuesta original; separar S/2 por atención calificada y S/0.30 presencial/validación. Compatibilidad y varias operaciones requieren regla explícita.
- Referidos: tasa y base del PDF; primera operación frente a adicionales sigue pendiente. No conservar una inferencia anterior como autorización económica.
- SafetyPay: captura de códigos y operación válida; Registrado no demuestra Pagado. Meta del jefe al 100% y ausencia de descuido confirmado; reporte pendiente requiere revisión. No cuotas, margen ni filtrado hasta aclararlos. Bolsa compartida y elegibilidad requieren su propia definición.
- Liderazgo: S/30 por subordinado del PDF, equipo con vigencia y seguimiento provisional. La interpretación de incumplidor que anula una unidad o todo el bono sigue pendiente; no consolidar una política no acordada.
- Colaborador del Mes: dos criterios PDF, sin datos Pancake ficticios. Fuente, adjudicación/desempate y compatibilidad de premios permanecen pendientes.
- Operación Extra exige omisión real y regularización trazable, no seleccionar una operación ya registrada para cobrarla de nuevo. Innovación exige aprobación e implementación; tope de jefatura pendiente.
- Hallazgos de auditoría y contrapartidas usan un solo caso. No multiplicar sanciones/premios de varios detectores sin regla. Error crítico: no fijar base de pérdida/deuda/cuotas no confirmada. Error en comisiones: no aplicar porcentajes al sueldo base.
- Cuadre perfecto, checklist/plazo diario y vencimiento de vouchers están por definir. La conciliación y cierre bancario existentes no demuestran automáticamente incumplimiento o derecho al bono.

'''+engineering
contract=contract.replace('No autoaprobación; mutaciones simultáneas/reintentos','Menú y card comparten destino/permiso; no autoaprobación; mutaciones simultáneas/reintentos')
write(base/'00-contrato-transversal.md',contract)

center=preamble('25. Centro de Trabajo')+'''## Objetivo

Entrada adicional de accesos rápidos. Cada opción específica permanece en el menú lateral; no son formularios o casos duplicados. Card y menú usan el mismo identificador de destino y el mismo guard de ruta/servidor.

## Experiencia

- Grupos: Registrar Actividad, Registrar Incidencia/Hallazgo, Revisar Pendientes, Consultar Resultados y Gestión/Configuración cuando el perfil lo permita. Asistencia puede mantener su grupo propio.
- Card con nombre transversal, descripción de una tarea, icono Untitled UI y contador pertinente. No presentar 40 cards a todos; incluir únicamente destinos autorizados y del alcance funcional real del usuario.
- Layout responsive con anchos legibles. Activar con teclado, foco visible, etiqueta accesible y estados de carga/error/vacío. El contador pendiente nunca equivale a sanción confirmada.
- No mostrar otra card que navegue al propio Centro de Trabajo. Acceso desde el menú y, si se decide al implementar, desde inicio, sin asumir cambio automático de home.
- No selector global de tipos para registrar uniforme, chat o descuadre: la card abre su página con concepto predefinido y campos pertinentes.

## Implementación Propuesta

1. Un catálogo compartido describe destino, concepto/familia, grupo, etiqueta, icono y permiso. Sidebar y cards consumen ese catálogo sin duplicar nombres por rol.
2. Resolver autorización real en servidor y aplicar el mismo ámbito al destino, contador, detalle, exportación y mutación. Ocultar card no sustituye control de acceso por URL/RPC.
3. Agregar contadores en una consulta agrupada/autorizada o reutilizar un contrato equivalente; evitar una RPC por card, cargas de todas las tablas y consultas que escriban para calcular.
4. Si un conteo falla, mostrar dato no disponible con reintento. No devolver ceros inventados ni información de casos ajenos.
5. Mantener rutas existentes mediante alias controlados. Las nuevas rutas exactas se definirán con el catálogo, no se presentan aquí como implementadas.

## Aceptación

- [ ] Mismo usuario: card y menú llegan a idéntica ruta, estado y contexto.
- [ ] Mismo destino negado por URL/RPC tampoco aparece en cards ni expone su conteo.
- [ ] El regreso al centro no registra ni reenvía casos; filtros/selección se conservan cuando corresponda.
- [ ] Escritorio/móvil, teclado y temas claro/oscuro funcionan con Untitled UI y tokens semánticos.
- [ ] Verificar carga agrupada con volumen representativo; no pedir permisos adicionales por conveniencia visual.
'''
write(base/'25-centro-de-trabajo.md',center)

inc=preamble('26. Páginas Específicas y Registro Compartido de Incidencias')+'''## Diseño de Navegación

Incidencias es el agrupador del menú; no otra página genérica de alta. Las páginas específicas se mantienen como opciones de menú y cards. Que compartan backend no obliga al usuario a elegir un tipo entre todos los conceptos.

'''+table(['Página específica','Conceptos relacionados'],[(m['name'],', '.join(r['concept'] for r in rules.values() if r['option']==m['name'])) for m in active if m['row']>=29])+'''
## Formulario y Tabla

Reutilizar un shell de página, componentes de campos, evidencia privada y tabla compacta. El destino fija el concepto o familia autorizada en servidor. En errores de pago, el hallazgo puede ser una detección sin ser crítico: revisión clasifica la consecuencia; no imponer automáticamente la penalidad crítica.

'''+table(['Página','Captura específica mínima'],[
 ('Falta de Uniforme Completo / Indisciplina','Colaborador del equipo, fecha, descripción y evidencia. Estado previo del bono se consulta; no se manipula desde el formulario.'),
 ('Error de Datos / Error Manual o Código','Cliente/operación cuando exista, dato erróneo, responsable, corrección y momento del hallazgo.'),
 ('Abandono de Chat / Proceso al Aire','Conversación/caso, tiempo, omisión, responsable y evidencia; no presumir integración Pancake.'),
 ('Descuadre','Conciliación, operación/cartera, diferencia, documento bancario, justificación y responsable.'),
 ('Errores de Pago','Operación, monto/cuenta afectados, ejecución, corrección/pérdida y evidencia; separar detector y ejecutor.'),
 ('Cierre Diario Incompleto / Retraso de Vouchers','Responsable/cartera/día, obligación y plazo vigentes, documento faltante/entregado y justificación.'),
 ('Auditoría Antifraude','Hechos, fuentes, evidencia, afectados, descargo y decisión autorizada; datos mínimos y acceso restringido.')])+'''
## Caso Único y Consecuencias

1. Captura crea/presenta un caso; card, menú y auditoría no son tres canales de creación del mismo hecho.
2. Resolver afectados, detector y jefe vigente. Un supervisor laboral no adquiere por ello facultad de auditoría financiera global, ni un detector facultad para descontar.
3. Asignar revisión conforme a Cuadro N:U y sus excepciones. Caso del jefe o beneficio/conflicto del revisor → Administración; sin revisor válido, pendiente de asignación.
4. Registrar decisión motivada por efecto. Separar pérdida del bono, descuento y eventual premio; no descontar por reporte pendiente ni propagar responsabilidad solidaria sin evidencia.
5. Guardar líneas económicas idempotentes por caso/afectado/concepto; prueba de dos envíos simultáneos. Cambios de versión no habilitan doble pago.
6. Corrección, rechazo, anulación y reversa actualizan resultados abiertos; periodos cerrados requieren ajuste trazable. No borrar fuentes o evidencia para simplificar menú.

## Backend y Seguridad a Contrastar

Revisar servicios actuales de Incidencias y Auditoría antes de extender RPC. Mantener origen autenticado, control de versión, transacción de decisión y storage privado. Toda consulta es de lectura; no generar sanciones al abrir cards, tablas o detalles. El ID estable permite abrir el mismo caso desde la captura, Auditoría de Pagos, Dashboard o Sueldos según permiso.

## Aceptación

- [ ] Formulario ya identificado: no selector global de 40 conceptos.
- [ ] Dos accesos al mismo caso no duplican evidencia, sanción o premio.
- [ ] ATC no registra su propia multa; jefe solo su equipo; Facturación/Pagos solo hechos autorizados por función.
- [ ] Uniforme del jefe escala a Administración. Virtual no recibe multa de uniforme ni bono de cumplimiento por inferencia no confirmada.
- [ ] Primer hecho, recurrencia y base económica pendientes impiden consolidar solo el efecto dependiente, no registrar evidencia del hecho.
'''
write(base/'26-opciones-especificas-e-incidencias.md',inc)

catalog=preamble('27. Matriz Vigente de Conceptos y Responsables')+f'''Fuente: {source_link}, Cuadro y Mapa legacy. Las responsabilidades son propuestas/acuerdos identificados, no permisos ya instalados. Cada sección tiene un identificador estable C01–C40. Filas repetidas de un concepto conservan criterios o escalones, sin convertirse automáticamente en premios distintos.

'''+table(['ID','Concepto','Opción específica','Modo'],[(f"[{r['id']}](#{r['id'].lower()})",r['concept'],r['option'],r['mode']) for r in rules.values()])
for r in rules.values():
    catalog+=f"\n## {r['id']}\n\n**{r['concept']}**\n\n"
    for label,k in [('Gestión','option'),('Grupo de card','group'),('Card y destino compartido','destination'),('Registro','register'),('Revisión','review'),('Fuente/evidencia','evidence'),('Condición','condition'),('Alcance','scope'),('Base de la definición','basis'),('Pendiente','pending'),('Visualización','display')]:catalog+=f"- **{label}:** {r[k]}\n"
    tarif=[]
    for role,items in economic.items():
        for item in items:
            if item['concept']==r['concept']:tarif.append((role,item['detail'],item['type'],item['amount'],item['observation']))
    catalog+='\n'+table(['Rol','Variante del rol','Tipo PDF','Monto PDF','Observación fuente'],tarif)
    catalog+='\nImplementación: reutilizar fuentes y componentes; comprobar condición/actor en servidor; decisión idempotente si hay revisión; consulta propia sin exponer equipo ajeno. Las observaciones fuente no resuelven los pendientes señalados arriba.\n'
write(base/'27-matriz-conceptos-y-responsables.md',catalog)

nav=preamble('28. Menú y Accesos Rápidos')+f'''Fuente: {source_link}, hoja Menú final. **47 entradas: 40 opciones/páginas, 1 agrupador y 6 opciones rojas sin acceso independiente.** Los 20 accesos específicos nuevos no son 20 motores de datos: pueden componer páginas y servicios compartidos. Centro de Trabajo agrega una entrada, no reemplaza sidebar.

Las rutas técnicas finales están por definir o adaptar; los destinos siguientes son identificadores/nombres funcionales, no endpoints desplegados. Una card nunca concede acceso adicional ni duplica el formulario de destino.

'''+table(['Opción','Decisión','Grupo de Card','Destino / Integración'],[(m['name'],m['decision'],m['group'],m['destination'] if m['decision']=='Mantener opción' else m['integration']) for m in menus])+'''
## Conservación de Funciones

- Estadísticas → Dashboard; adjudicación del premio mensual solo con fuente y decisión válidas.
- Todos los Registros → Registro de Clientes y Reportes. TikTok mantiene su opción específica y evidencia; no se absorbe como un simple filtro obligatorio de otro formulario.
- Archivo Mensual → fuera de esta etapa; datos y cierres históricos se conservan. No confundir con eliminar exportaciones o snapshots.
- Alertas → avisos/contadores dentro de módulos y Centro de Trabajo. Alerta Temprana de Marketing es una captura específica diferente de esa página genérica retirada.
- Grupos por DNI → Colaboradores, con jefe y vigencia; no otro catálogo paralelo por DNI.
- Historial de Cambios → historial contextual y trazabilidad del caso; incluir a Administración. Sin página independiente en esta etapa.

Las operaciones bancarias, POS, Link Pago y Pago Deuda de la base actual conservan su menú/permisos operativos. No se duplican como formularios de bonos.
'''
write(base/'28-menu-y-accesos.md',nav)

# Each role owns a task plan; benefiting from a deduction concept never grants
# its registration or review permission.
tasks={
 'Atención al Cliente':('Propio','Captura su actividad comercial y evidencia; consulta sus resultados, incidencias y descargos permitidos.','No registra uniforme/indisciplina ni sanciona a terceros. No aprueba sus beneficios ni accede a Sueldos global.','Registro de Clientes, TikTok Live, Calificaciones/QR, SafetyPay, Referidos, Llamadas, Tarjetas Erróneas e Innovación.','Centro y consulta propia → capturas/vínculos operativos → revisiones autorizadas → resultados y reversas.'),
 'Jefe de Tienda (Norte / Sur / Lince)':('Propio y equipo asignado con vigencia','Registra/revisa asistencia, uniforme e indisciplina del equipo; detecta errores y hace auditoría del equipo.','No gestiona a toda la sede por coincidencia geográfica ni decide su caso o bono de liderazgo. Escala conflictos a Administración.','Colaboradores operativo, Asistencia, incidencias específicas del equipo y Auditoría del Equipo; mantiene capturas propias elegibles.','Equipo/vigencia → supervisión no bancaria → hallazgos/revisión → metas/liderazgo provisionales → resultados.'),
 'Facturación':('Propio y auditoría funcional autorizada','Registra errores de datos/supervisión/pagos y Operación Extra; documenta descuadres y controles autorizados.','Auditoría no otorga jefatura laboral ni ejecución bancaria. Administración revisa sus premios y casos graves.','Error de Datos, Error de Supervisión, Errores de Pago, Descuadre, Cuadre Perfecto y controles diarios según permiso; Operación Extra.','Fuentes operativas → detección/regularización → revisión independiente → consecuencias vinculadas.'),
 'Jefe Superior de Pagos':('Propio, equipo de Pagos y cartera asignada','Coordina carteras y documenta controles; reporta abandono y errores previos a transferencia.','No obtiene permisos disciplinarios de Jefe de Tienda por su cargo; no aprueba premios propios. Sus incidencias escalan.','Abandono de Chat, Error en Registro Manual o Código, Cuadre Perfecto, Cierre Diario Incompleto y Retraso de Vouchers según función.','Cargo/carteras → fuentes y capturas propias → hallazgos/controles → revisión administrativa.'),
 'Operador de Alta Demanda (Pagos)':('Propio y cartera autorizada','Ejecuta su operación autorizada y reporta/corrige errores y abandono antes de transferir.','No sanciona a Tienda ni aprueba su premio; el flujo bancario mantiene permisos independientes.','Capturas propias elegibles, Abandono de Chat y Error en Registro Manual o Código; consulta/justificación de sus controles.','Asignación operativa → capturas/errores documentados → revisión → resultados y reversas.'),
 'Encargada de Cartera Media (Pagos)':('Propio y carteras vigentes','Opera multibanco conforme a asignación y registra hallazgos de su intervención.','La equivalencia de funciones no mezcla identidades ni atribuye operaciones de otra compañera. Sin autoaprobación.','Capturas propias elegibles y hallazgos de abandono/datos; consulta de cuadre/cierre/vouchers propios.','Cartera/vigencia → actividad/hallazgos → decisión independiente → resultado propio.'),
 'Asistente Virtual de Pagos':('Propio y cartera remota autorizada','Registra actividad y hallazgos con evidencia; solicita correcciones autorizadas.','Sin tardanza por minuto. Bono general Sujeto a evaluación no es cero; uniforme remoto pendiente, sin aplicar ni eximir por una inferencia antigua.','Capturas propias elegibles y hallazgos; consulta de controles/descargos. No simular marcaciones o asistencia presencial.','Modalidad y fuentes → actividad remota → revisión → controles y resultado condicionado.'),
 'Diseño y Marketing':('Propio y campaña atribuida','Registra campañas, métricas, recuperación y Alerta Temprana al jefe, además de capturas propias elegibles.','Co-fiscalizar no permite descontar al asesor ni validar pagos bancarios. Revisor confirma premio y contrapartida.','Campañas de Marketing, Alerta Temprana, TikTok Live, Referidos e Innovación.','Evidencia/campaña → vínculo de retorno/alerta → revisión → premio y efectos relacionados.'),
 'Administrador / Gerencia (gestión)':('Global autorizado, con separación de funciones','Mantiene identidades/equipos, reglas y permisos; decide casos escalados, adjudicación, ajustes y procesos salariales.','No recibe tarifas PDF por ser administrador. No se autoaprueba ni omite evidencia; Gerencia es responsabilidad delegada explícita.','Todas las páginas pertinentes al permiso administrativo; Centro de Trabajo no evita los controles de destino.','Identidad/permisos → fuentes y responsables → revisión independiente → parámetros/conciliación → liquidación y validación de cierre.')}

rolesdir=base/'roles'
role_index=preamble('Planes de Trabajo por Rol',rolesdir)+'''Los planes separan beneficiario, capturador, revisor y ámbito. Contienen 135 filas PDF para ocho cargos; Administración es actor de gestión. Son propuestas de implementación; no reemplazan la comprobación de los permisos reales.

'''+table(['Rol','Plan'],[(role,f'[{file}]({file})') for file,role in role_files])+'''
Orden: contrato y datos comunes → ATC como piloto → supervisión de Jefatura → auditoría de Facturación → cargos de Pagos → Marketing → aceptación administrativa integrada. La infraestructura administrativa se implementa desde el inicio; no se espera al final para asegurar permisos o equipos.
'''
write(rolesdir/'README.md',role_index)
for file,role in role_files:
    scope,work,limits,access,sequence=tasks[role]
    rows=economic.get(role,[])
    own=''
    sr=next((r for r in range(2,10) if w['Resumen por rol'][f'A{r}'].value==role),None)
    if sr:own=str(w['Resumen por rol'][f'G{sr}'].value)
    body=preamble('Plan por Rol: '+role,rolesdir)+f'''## Alcance y Tareas

- **Ámbito:** {scope}.
- **Trabajo:** {work}
- **Límites:** {limits}
- **Accesos de trabajo propuestos:** {access}
- **Secuencia del rol:** {sequence}

{'Capturas propias identificadas en el Excel: '+own+'.' if own else 'Administración no tiene filas económicas propias en el PDF; sus tareas son de gestión y decisión.'}

## Menú y Centro de Trabajo

Las opciones específicas siguen en el sidebar. Las cards del centro conducen a las mismas páginas, con el mismo permiso y ámbito. Filtrar tareas de registrar/revisar/consultar según función; ser beneficiario de un concepto no habilita a registrar o aprobar su incidencia. Un afectado consulta su caso/descargo autorizado sin abrir una bandeja global.

Ver [navegación completa](../28-menu-y-accesos.md) y [caso único](../26-opciones-especificas-e-incidencias.md). Alias de rutas anteriores preservan vínculos y datos, sin duplicar formularios ni permisos de bancos.

## Conceptos y Responsables del Rol

'''
    if rows:
        body+='Las filas conservan criterios/escalones de la fuente. El registrador/revisor indicado puede ser otra persona; esta tabla no es una lista de botones autorizados al beneficiario.\n\n'
        body+=table(['Concepto / Tipo','Monto PDF','Opción específica','Quién registra','Quién revisa'],[(f"[{x['concept']}](../27-matriz-conceptos-y-responsables.md#{rules[x['concept']]['id'].lower()})<br>{x['type']}",x['amount'],x['option'],x['register'],x['review']) for x in rows])
        body+='\n<details>\n<summary>Variantes y observaciones fuente por fila del rol</summary>\n\n'+table(['Fila Cuadro','Concepto','Variante del rol','Observación PDF'],[(x['row'],x['concept'],x['detail'],x['observation']) for x in rows])+'\n</details>\n'
    else:
        body+='Gestiona el catálogo completo según [la matriz de conceptos](../27-matriz-conceptos-y-responsables.md). Registra/revisa casos de jefes o sin responsable asignado, adjudicaciones y excepciones; conserva autoridad suplente cuando exista conflicto. Mantiene equipo/cargo/sede/vigencia y no inventa beneficiarios, DNI o sueldos.\n'
    pending=list(dict.fromkeys(x['pending'] for x in rows))
    body+='\n## Pendientes de Negocio del Rol\n\n'
    body+='\n'.join('- '+p for p in pending) if pending else '- Asignar revisor suplente autorizado; resolver pendientes económicos de la matriz antes de habilitar cada cálculo dependiente.'
    body+='''

Un pendiente permite registrar evidencia y consultar su estado; no habilita por inferencia el efecto económico dependiente. Las políticas antiguas de primer hecho, uniforme remoto, desempate o base de pérdida no se consideran confirmaciones nuevas.

## Trabajo Frontend y Backend

1. Contrastar identidad, cargo, permisos y fuentes de este rol con contratos instalados; no deducirlos por username o banco.
2. Reutilizar componentes/servicios de las opciones existentes. El destino específico fija concepto/familia y carga campos pertinentes; no crear una tabla económica por página.
3. Validar estado, ámbito, evidencia y decisión en servidor. Consultas y cards no escriben ni generan sanciones; paginación y agregados del mismo alcance.
4. Una incidencia enlaza consecuencias y beneficiarios. Reintentos y concurrencia no duplican registros, multas, premios o pagos.
5. Homologar Untitled UI conforme al contrato: título → KPI → captura inline → filtros → tabla compacta, acciones con tooltip y formularios acordes a datos.

## Criterios de Aceptación

- [ ] Menú/card del mismo destino equivalentes; acceso negado por URL, RPC, exportación y evidencia ajenos.
- [ ] Registrar, revisar, consultar y liquidar son permisos distintos; sin autoaprobación ni ampliación de ámbito por filtro.
- [ ] Fuentes auténticas y condiciones por cargo; datos faltantes son revisión/no aplica, no ceros inventados.
- [ ] Pago Deuda final validado cuando corresponda; reversa, vencimiento, duplicados y cambio de documento probados en entorno de pruebas.
- [ ] El resultado propio no expone salarios o cuentas de terceros. Evidencia y decisiones conservan trazabilidad.
- [ ] UI en ancho reducido/amplio, teclado y ambos temas; no validar dominio con pruebas que solo repitan clases CSS.
- [ ] Documentar por separado SQL preparado, instalado en pruebas, validación ejecutada y producción. No marcar terminado por tener menú visible.
'''
    write(rolesdir/file,body)

# Replace old option plans with a concise current brief. Old full inventories
# and their economic assumptions remain accessible only as explicit history.
options={
'01-dashboard.md':('Dashboard','Consulta personal y supervisión autorizada; no captura genérica de incidencias.','Integrar estadísticas básicas, avisos y resultados; cada detalle abre el caso/fuente autorizado. No sustituir Sueldos ni inventar métricas Pancake.'),
'02-estadisticas.md':('Estadísticas: Integración en Dashboard','Sin opción independiente; permanece en rojo.','Integrar indicadores y análisis útiles en Dashboard. No crear ruta/permiso propio de Estadísticas ni adjudicar premio sin fuente/regla válida.'),
'03-asistencia.md':('Asistencia','Marcaciones, correcciones y consulta; jefe del equipo y administrador gestionan excepciones.','Sistema calcula desde fuente válida; casos del jefe y conflictos a Administración. Sin descuento fraccionado para Virtual; no marcar ausente por falta de una integración.'),
'04-sueldos.md':('Sueldos','Gestión administrativa, separada de la consulta personal.','Consumir efectos confirmados y versionados; snapshot, pago y ajuste trazables. No incluir un reporte pendiente como descuento ni abrir nómina a ATC por necesitar ver su bono.'),
'05-colaboradores.md':('Colaboradores','Usuario/cargo, sede, jefe responsable y vigencia; ficha operativa limitada para supervisores.','Integrar Grupos por DNI. Separar rol técnico, cargo, cartera y jefatura laboral; ámbito no se deduce por compartir sede. Historial de equipo no reescribe periodos cerrados.'),
'06-calificaciones.md':('Calificaciones','Respuesta original, QR/enlace y operaciones elegibles.','Reutilizar panel QR y vínculo de operaciones; cliente califica, actor autorizado revisa. Separar atención propia y comisión por aprobar. Preservar tokens; no renovarlos por consultar.'),
'07-safetypay.md':('SafetyPay','Captura de códigos, operación vinculada y meta de sede; no duplicar Operaciones.','Mantener formulario y registro operativo según contrato validado. Registrado no es Pagado. Jefe al 100% sin descuido confirmado; no cuotas/margen/filtrado. Registro y tabla respetan flujo pendiente/editable y autorización real.'),
'08-referidos.md':('Referidos','Captura del referido y operaciones atribuibles.','Conservar fuente y decisiones; primera operación frente a adicionales sigue pendiente. No aplicar automáticamente una política del legacy ni la inferencia antigua como regla cerrada.'),
'09-llamadas.md':('Llamadas','Captura propia de llamada entrante contestada y revisión independiente.','Conservar registro simple y evidencia. Pancake no disponible: no simular fuente o aprobación automática. Comisión pendiente en fila hasta validación.'),
'10-tarjetas-erroneas.md':('Tarjetas Erróneas','Detección documentada de tarjeta de tercero.','DNI, cliente, fecha, últimos 4 dígitos/evidencia y operación según regla. El DOM no acreditó captura de últimos 4 ni selector bancario: contrastar contratos, no asumir que ya existen.'),
'11-todos-los-registros.md':('Todos los Registros: Integración','Sin opción independiente; integrar en Registro de Clientes y Reportes.','No renombrar Registro de Clientes a Todos los Registros. Conservar consulta/edición autorizada e historial; TikTok conserva su página y evidencia. No duplicar clientes.'),
'12-reportes-de-penalidad.md':('Incidencias: Agrupador y Páginas Específicas','Agrupador del menú, sin página genérica de captura.','Cada concepto abre formulario/tabla predefinidos. Uniforme, indisciplina y asistencia por jefe/administrador del equipo; propios casos y conflictos escalan. Separar bono perdido y descuento.'),
'13-auditoria-de-pagos.md':('Auditoría de Pagos','Bandeja transversal de revisión de casos existentes.','No repetir captura del hecho. Abandono, error manual y error de pago vinculan consecuencias del detector/afectado. Auditoría funcional no otorga jefatura ni aprobación del premio propio.'),
'14-cierre-mensual.md':('Cierre Mensual','Proceso salarial administrativo; distinto del cierre bancario diario.','Cerrar solo con datos y decisiones válidos; snapshot y reapertura/ajuste con motivo. No asumir job instalado ni ejecutar un cierre durante consultas. Archivo independiente queda fuera de esta etapa.'),
'15-archivo-mensual.md':('Archivo Mensual: Fuera de esta Etapa','Sin opción independiente, en rojo.','No implementar una página nueva ahora. Conservar cierres, datos históricos y exportaciones existentes; no borrar fuentes por retirar menú.'),
'16-alertas.md':('Alertas: Integración Contextual','Sin opción independiente, en rojo.','Avisos/contadores en módulos y Centro de Trabajo, sin consultas N+1 o escrituras al consultar. No confundir con Alerta Temprana de Marketing, que sí es captura específica.'),
'17-administracion.md':('Administración','Reglas, permisos, parámetros y decisiones autorizadas.','8 cargos PDF más actor de gestión. Sin autoaprobación; Gerencia solo por delegación. No cerrar pendientes de negocio por conveniencia técnica. No hardcodear importes en frontend.'),
'18-grupos-por-dni.md':('Grupos por DNI: Integración en Colaboradores','Sin opción independiente, en rojo.','Equipo con jefe y vigencia dentro de Colaboradores; no catálogo paralelo que duplique roles. Mantener historia y asignaciones sin inventarlas por sede.'),
'19-historial-de-cambios.md':('Historial de Cambios: Trazabilidad Contextual','Sin opción independiente, en rojo.','Auditar mutaciones, decisiones y fuentes, incluyendo Administración. Mostrar historial en caso/ficha/detalle autorizado; no borrar evidencia al retirar la página.'),
'20-reportes.md':('Reportes','Consulta/exportación autorizada de operaciones y consecuencias confirmadas.','Consumir las mismas fuentes del ámbito/periodo que la tabla. Separar reporte operativo, consulta propia y datos salariales. Exportar todas las filas filtradas, no solo la página visible.'),
'21-propuesta-de-innovacion.md':('Propuesta de Innovación','Usuario, título, descripción y fecha; borrador/revisión.','Sin enlace de evidencia obligatorio. Título/descripción requeridos; usuario propio preseleccionado con nombre sin DNI. Ancho aproximado 35ch y ellipsis; botones cortos y misma fila cuando quepa. Aprobada e implementada antes del bono; tope pendiente.'),
'22-cierre-diario-de-pagos.md':('Cierre Diario Incompleto y Controles de Pagos','Reemplaza propuesta antigua de otra página Cierre Diario de Pagos.','El Excel conserva Cierre Diario Incompleto, Retraso de Vouchers, Descuadre y Cuadre Perfecto como accesos específicos. No crear un nuevo cierre bancario paralelo. Checklist/plazos/criterio de cuadre siguen pendientes.'),
'23-marketing.md':('Campañas de Marketing y Alerta Temprana','Campañas de Marketing es la opción aceptada; Alerta Temprana conserva acceso propio.','Métricas verificables, retorno +60 días atribuible y evidencia de alerta al jefe. No conceder validación bancaria ni descuentos directos. TikTok es opción propia y premio propio requiere revisión.')}
for name,(title,status,work) in options.items():
    body=preamble(title)+f'''## Destino Vigente

**{status}**

{work}

## Trabajo de Implementación

1. Leer el [catálogo de menú y cards](28-menu-y-accesos.md) y el [plan de cada rol](roles/README.md) afectado; no reutilizar su lista de menú anterior como permiso vigente.
2. Contrastar componentes, servicios, firmas RPC y estado instalado antes de cambiar. Reutilizar fuentes operativas; crear solo la información que falta.
3. Implementar nombre transversal, permiso/ámbito y destino compartido entre menú y card. Las rutas técnicas exactas o alias se decidirán sin romper enlaces ni evidencias.
4. Aplicar [contrato común](00-contrato-transversal.md), [caso compartido](26-opciones-especificas-e-incidencias.md) y [responsabilidades por concepto](27-matriz-conceptos-y-responsables.md).
5. Comprobar consultas de lectura, paginación, evidencia privada, idempotencia de mutaciones y revisión competente. Homologar Untitled UI conservando datos y reglas.

## Criterios de Salida

- [ ] Cumple la decisión de mantener/integrar/retirar del menú, sin eliminar datos históricos.
- [ ] Permisos negativos por URL, RPC, exportación y evidencia; sin autoaprobación ni ampliación por card.
- [ ] Misma fuente y caso desde tabla, card, menú y revisión; sin doble premio/descuento.
- [ ] Condiciones económicas pendientes identificadas; ningún resultado inventado para declarar cierre.
- [ ] UI compacta, accesible, responsive y con estados de error/carga/vacío; pruebas de dominio proporcionales.
- [ ] Registrar alcance de lo preparado, instalado y verificado por ambiente. Este plan no acredita ejecución.

## Antecedente Técnico

El [plan anterior]({link(archive/name)}) conserva inventario de componentes/RPC y evidencias con su fecha. Es un antecedente para localizar código, **no autoridad para recuperar reglas o navegación sustituidas**. Si su inferencia difiere del Excel y del contrato actual, no aplicarla sin confirmación.
'''
    write(base/name,body)

for name,title,ruleid,desc in [
 ('29-registro-de-clientes.md','Registro de Clientes','C08','Captura cliente nuevo y sigue operación pagada dentro del plazo; sin duplicar maestro ni atribuir al gestor bancario el captador. Pago Deuda solo al completar comisión.'),
 ('30-tiktok-live.md','TikTok Live','C09','Página específica con cliente y evidencia al alta; seguimiento automático del pago en plazo. No absorberlo en un formulario genérico de Todos los Registros.'),
 ('31-operacion-extra.md','Operación Extra','C17','Facturación documenta operación real omitida, regularización y revisión administrativa independiente. No basta seleccionar una operación ya registrada.')]:
    # IDs derive from the authoritative concept keys instead of assumed positions.
    concept={'29-registro-de-clientes.md':'Registro Nuevo y Efectivización','30-tiktok-live.md':'TikTok Live','31-operacion-extra.md':'Operación Extra'}[name]
    rr=rules[concept]
    body=preamble(title)+f'''## Flujo Objetivo

{desc}

Definición completa: [{rr['id']} — {concept}](27-matriz-conceptos-y-responsables.md#{rr['id'].lower()}). Registro: {rr['register']}. Revisión: {rr['review']}.

Conservar operación, cliente y evidencia como fuentes. La [card](25-centro-de-trabajo.md) y el menú abren la misma página. Aplicar tarifas por cargo y reversas sin duplicar pagos; consultas no escriben ni consolidan un beneficio sin condiciones válidas.

## Verificación

- [ ] Identidad/atribución y novedad real; permisos de sesión/ámbito.
- [ ] Operación válida, límite temporal, pago final, reversa, edición y duplicados cuando correspondan.
- [ ] Evidencia requerida y decisión independiente; pendiente no equivale a pago.
- [ ] Datos originales e historial preservados; no reconstrucción de eventos con datos ficticios.
- [ ] Pendiente específico resuelto o efecto dependiente mantenido en revisión: {rr['pending']}
'''
    write(base/name,body)

sequence=preamble('24. Secuencia, Entregas y Validación')+'''## Orden por Dependencias

'''+table(['Bloque','Trabajo','Salida verificable'],[
 ('F0','Identidades, permisos, equipo/vigencia y catálogo compartido de destinos.','Sin fallback de cargo/admin. Roles y permisos bancarios independientes; autoridad suplente definida.'),
 ('F1','Centro de Trabajo + un destino piloto ATC; menú y card comparten página.','Mismo permiso/ámbito/ruta, contadores agrupados, estados accesibles y cero mutaciones por consultar.'),
 ('F2','Registro de Clientes, TikTok, Calificaciones/QR, SafetyPay, Referidos, Llamadas, Tarjetas e Innovación.','Fuentes reales, revisión según concepto, pago final y reversas; sin duplicar maestro ni operaciones.'),
 ('F3','Jefatura: equipo, asistencia, uniforme/indisciplina, errores y auditoría del equipo.','Páginas específicas, alcance por vigencia y casos del jefe/conflictos escalados; primer descuento pendiente respetado.'),
 ('F4','Facturación: errores, operación extra, descuadres y controles; luego cargos de Pagos.','Caso único, detector/afectados, validación independiente y consecuencias idempotentes.'),
 ('F5','Marketing: campañas, recuperación y alerta; adjudicaciones con fuentes disponibles.','Métricas y atribución auditables; Pancake ausente no se simula ni concede premios.'),
 ('F6','Dashboard/Sueldos/reportes/cierre y migración de seis opciones retiradas.','Efectos confirmados conciliados; históricos/alias conservados; corte/ajustes sin reescribir periodos cerrados.')])+'''
La infraestructura administrativa y la revisión no se dejan para el final. El orden de roles es piloto ATC → Jefatura → Facturación → Pagos por cargo → Marketing, con Administración transversal. No bloquear una captura de evidencia por un pendiente económico, pero tampoco habilitar el cálculo dependiente.

## Ciclo de Cada Entrega

1. Confirmar fuente/permiso/condición de los conceptos del bloque; registrar qué pendiente sigue abierto.
2. Inventariar contratos reales y migración mínima. SQL: tabla en su archivo → funciones afectadas → consulta DROP generadora al final, según AGENTS.md.
3. Implementar backend y probar autorización/duplicados/revisión/reversa; después conectar formulario específico, tabla y card.
4. Validar escritorio/móvil, teclado, ambos temas, filtros y errores; pruebas apropiadas al cambio, sin espejos de CSS.
5. Actualizar evidencia del bloque indicando local/preparado/instalado en pruebas/verificado/producción. No publicar ni modificar producción desde un plan documental.

## Matriz de Aceptación Integrada

- [ ] 40 conceptos enlazados; 135 filas PDF y 124 combinaciones rol/concepto preservadas, incluidos escalones/criterios.
- [ ] 47 entradas de menú clasificadas: 40 opciones, 1 agrupador y 6 retiradas como independientes. No revivir menús de antecedentes.
- [ ] Nueve actores probados: ocho cargos PDF y Administración. Un cargo de Pagos no se deduce por username/banco.
- [ ] Menú/card/destino/contador comparten autorización de servidor y ámbito. Una URL directa no evita el control.
- [ ] Registro, aprobación, pérdida del bono, descuento y desembolso separados; un hecho con consecuencias enlazadas sin duplicación.
- [ ] Jefe solo equipo vigente; caso propio/beneficio/conflicto a Administración. Revisor inexistente deja pendiente, no autoaprobación.
- [ ] Plazo y pago final de cada servicio; Pago Deuda solicitud/transferencia/retorno no son tres beneficios. Casos especiales no califican solo por Pagado.
- [ ] Concurrencia, reintentos, reversas abiertas y ajuste después de cierre; sin eliminación de evidencia ni cambio retroactivo de tarifa.
- [ ] Primer hecho, modalidad remota, liderazgo, desempates, acumulación, cuadre, plazos y base de pérdida no resueltos por inferencia antigua.
- [ ] No integración Pancake ficticia. Datos faltantes, vacío y error son estados diferentes.
- [ ] Consultas paginadas, resumen del mismo ámbito, detalles lazy y exportación completa filtrada; no N+1 al abrir centro/popup.
- [ ] Sueldos no expuesto a usuarios ordinarios; datos operativos/personales/financieros segregados en DTO y storage.

## Estado de Esta Actualización

Solo documentación y comprobaciones de coherencia/enlaces. Sin cambios de frontend, SQL, datos, permisos o producción; las pruebas funcionales de estos bloques se ejecutarán al implementar. Ver planes por rol y pendientes de cada concepto.
'''
write(base/'24-secuencia-y-validacion.md',sequence)

# Link older role-specific implementation records to the current plan without
# rewriting historical tests, deployment statements or SQL execution evidence.
legacy_roles={
 'backend/documentacion_funcional/alcance-personal-atc.md':'roles/01-atencion-al-cliente.md',
 'backend/documentacion_funcional/jefatura-tienda-implementacion.md':'roles/02-jefe-de-tienda.md',
 'backend/documentacion_funcional/facturacion-perfil.md':'roles/03-facturacion.md',
 'backend/documentacion_funcional/pagos-levantamiento-y-decisiones.md':'roles/04-jefe-superior-de-pagos.md'}
for relative,target in legacy_roles.items():
    path=repo/relative;body=path.read_text(encoding='utf-8')
    notice=f'> Plan de trabajo actualizado el 02/11/2026: [{target.split("/")[-1]}]({link(base/target,path.parent)}). El cuerpo siguiente conserva su contexto y evidencia histórica; las inferencias o menús anteriores no sustituyen el nuevo contrato, las páginas específicas ni las responsabilidades acordadas. Esta nota no declara nuevos cambios desplegados.\n\n'
    write(path,notice+body)
rootreadme=repo/'refactorizacion_compensaciones/README.md'
body=rootreadme.read_text(encoding='utf-8')
notice='> **Plan vigente de trabajo (02/11/2026):** [índice actualizado](plan-implementacion-20261031/README.md), [planes por rol](plan-implementacion-20261031/roles/README.md) y [menú + Centro de Trabajo](plan-implementacion-20261031/28-menu-y-accesos.md). Los bloques que siguen son antecedentes de evolución; no son el menú objetivo actual ni autorizan inferencias económicas sustituidas.\n\n'
write(rootreadme,notice+body)

report={'source':str(source.relative_to(repo)),'concepts':40,'pdf_rows':135,'role_concept_pairs':124,'menu_entries':47,'functional_options':40,'groupers':1,'retired':6,'role_plans':9,'changed':changed}
(repo/'tmp/esquema-roles-20261102/planes-md-verificacion.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps({k:v for k,v in report.items() if k!='changed'},ensure_ascii=False));print('Archivos escritos:',len(changed))
