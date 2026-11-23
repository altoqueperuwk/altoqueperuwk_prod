import fs from 'node:fs/promises';
import path from 'node:path';
import assert from 'node:assert/strict';
import {FileBlob,SpreadsheetFile,Workbook} from '@oai/artifact-tool';
import {date,norm,roles,rules,catalogPolicy,decisionFor} from './mapping-policy.mjs';
const root='D:/empresa/altoqueperuwk_prod',dir=path.join(root,'tmp/spreadsheets/roles-esquema-20261031'),out=path.join(root,'outputs/roles-esquema-20261031');
const target=path.join(out,'matriz-roles-compensaciones.xlsx'),backup=path.join(dir,'matriz-antes-de-resolver-pendientes.xlsx');
const flat=x=>String(x??'').replace(/\s+/g,' ').trim();
const pdf=x=>flat(x).split(/\sLegacy:|\sPropuesta:|\sDecisión/)[0].trim();
function wrap(value,width=43){return String(value??'').split('\n').map(p=>{let line='',result=[];for(const word of p.split(/\s+/)){if(line&&(line+' '+word).length>width){result.push(line);line=word;}else line+=(line?' ':'')+word;}if(line)result.push(line);return result.join('\n');}).join('\n');}
function setRow(row,values,widths=[18,26,12,10,43,26,24]){
 const data=values.map((x,i)=>typeof x==='number'?x:wrap(x,widths[i]));
 s.getRange('A'+row+':G'+row).values=[data];
 const lines=Math.max(...data.map(x=>String(x).split('\n').length));
 s.getRange('A'+row+':G'+row).format.rowHeight=Math.max(50,lines*12+14);
}
let s;
try{
 try{await fs.access(backup);}catch{await fs.copyFile(target,backup);}
 const source=await SpreadsheetFile.importXlsx(await FileBlob.load(backup)),ss=source.worksheets.getItemAt(0);
 const w=Workbook.create();s=w.worksheets.add(ss.name);
 s.getRange('A1:G162').copyFrom(ss.getRange('A1:G162'),'all');
 for(const col of 'ABCDEFG')s.getRange(col+':'+col).format.columnWidth=ss.getRange(col+':'+col).format.columnWidth;
 for(let r=1;r<=162;r++){const h=ss.getRange('A'+r+':G'+r).format.rowHeight;if(Number.isFinite(h))s.getRange('A'+r+':G'+r).format.rowHeight=h;}
 s.showGridLines=false;s.tabColor='#163B65';s.freezePanes.freezeRows(8);
 const input=ss.getRange('A9:G132').values,catalog=ss.getRange('A138:G160').values;
 const decisions=input.map((r,i)=>decisionFor(r,i+9));
 const systems=catalog.map(r=>flat(r[6]));
 assert.equal(systems.length,23);assert.equal(new Set(systems).size,23);
 assert.equal(Object.keys(catalogPolicy).length,23);
 const access=roles.map(r=>({...r,menus:r.name==='Administrador'?systems:[...r.menus]}));
 for(const role of access){assert.equal(new Set(role.menus).size,role.menus.length);assert.ok(role.menus.every(x=>systems.includes(x)));if(role.name!=='Administrador')assert.ok(!role.menus.includes('Sueldos')&&!role.menus.includes('Cierre Mensual')&&!role.menus.includes('Administración'));}
 for(let i=0;i<input.length;i++){
  const r=i+9,old=input[i],d=decisions[i];
  const legacy=flat(old[4]).match(/\bLegacy:\s*(.*?)(?=\sPropuesta:|\sDecisión|$)/)?.[1];
  const obs=pdf(old[4])+(legacy?'\nLegacy: '+legacy:'')+'\nDecisión ('+d.basis+'): '+d.text+' ['+d.ref+']';
  s.getRange('E'+r).values=[[wrap(obs)]];
  s.getRange('G'+r).values=[[d.system]];
  const lines=Math.max(...[old[0],old[1],wrap(obs),old[5],wrap(d.system,24)].map(x=>String(x).split('\n').length));
  s.getRange('A'+r+':G'+r).format.rowHeight=Math.max(60,lines*12+14);
 }
 s.getRange('A2').values=[['Mapeo Funcional · Criterios de Diseño Definidos']];
 s.getRange('A3').values=[['Fuentes: ESQUEMA 12.pdf, pp. 2–7; revisión DOM de 20 opciones; acuerdos del usuario e inferencias de negocio · 31/10/2026.']];
 s.getRange('A4').values=[['Rol/Concepto/Tipo/Monto conservan la fuente. Decisión define el sistema objetivo; no acredita funciones o permisos del legacy.']];
 s.getRange('A5').values=[['Sueldos gestiona; Dashboard reúne seguimiento. Accesos por rol y criterios transversales al pie de esta misma hoja.']];
 s.getRange('A6').values=[['P = PDF · A = acuerdo del usuario · I = inferencia adoptada. Mapeo definido; implementación y pruebas son la siguiente fase.']];
 s.getRange('B137').values=[['Acceso Definido']];
 s.getRange('E137').values=[['Diseño del Sistema Objetivo']];
 s.getRange('A135').values=[['Catálogo global: 20 opciones legacy conservadas + 3 ampliaciones. No son 23 opciones para cada usuario.']];
 s.getRange('A136').values=[['La columna Opción Legacy conserva la evidencia; Acceso y Diseño definen la propuesta adoptada por inferencia.']];
 for(let i=0;i<catalog.length;i++){
  const r=138+i,name=flat(catalog[i][6]),[permission,design]=catalogPolicy[name];
  const newRow=[catalog[i][0],permission,catalog[i][2],catalog[i][3],design,catalog[i][5],name];
  setRow(r,newRow);
 }
 for(const [ref,name] of [['A8:G132','ConceptosPorRol'],['A137:G160','CatalogoMenuCompleto']]){const t=s.tables.add(ref,true,name);t.style='TableStyleLight9';t.showFilterButton=true;}
 const header={fill:'#163B65',font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},wrapText:true,verticalAlignment:'center',horizontalAlignment:'center',rowHeight:32};
 function section(row,title,subtitle){s.getRange('A'+row).values=[[title]];s.getRange('A'+row+':G'+row).format={font:{name:'Arial',size:14,bold:true,color:'#163B65'},rowHeight:28};s.getRange('A'+(row+1)).values=[[subtitle]];s.getRange('A'+(row+1)+':G'+(row+1)).format={font:{name:'Arial',size:10,color:'#53657B'},rowHeight:22};}
 section(164,'Accesos Definidos por Rol','Menú de Compensaciones; Operaciones bancarias conserva además su autorización por cartera. Una misma opción mantiene su nombre.');
 s.getRange('A167:G167').values=[['Rol','Menú Visible','Ámbito','Menús','Acciones Permitidas','Revisión / Supervisión','Límites']];s.getRange('A167:G167').format=header;
 s.getRange('A168:G176').format={font:{name:'Arial',size:10,color:'#243247'},verticalAlignment:'center',wrapText:true};
 access.forEach((role,i)=>{
  const r=168+i;setRow(r,[role.name,role.menus.join('; '),role.scope,null,role.capture,role.review,role.extra]);
  s.getRange('D'+r).formulas=[['=IF(B'+r+'="",0,1+LEN(B'+r+')-LEN(SUBSTITUTE(B'+r+',";","")))']];s.getRange('D'+r).setNumberFormat('0');s.getRange('D'+r).format.horizontalAlignment='right';
  if(i%2)s.getRange('A'+r+':G'+r).format.fill='#F2F6FA';
 });
 const ta=s.tables.add('A167:G176',true,'AccesosPorRol');ta.style='TableStyleLight9';ta.showFilterButton=true;
 section(178,'Criterios de Negocio Adoptados','P: PDF · A: acuerdo previo · I: inferencia. Los estados de revisión resuelven falta de evidencia sin inventar importes ni faltas.');
 s.getRange('A181:G181').values=[['Código','Tema','Base','Alcance','Decisión Adoptada','Responsable','Sistema']];s.getRange('A181:G181').format=header;
 s.getRange('A182:G201').format={font:{name:'Arial',size:10,color:'#243247'},verticalAlignment:'center',wrapText:true};
 rules.forEach((rule,i)=>{setRow(182+i,rule);if(i%2)s.getRange('A'+(182+i)+':G'+(182+i)).format.fill='#F2F6FA';});
 const tr=s.tables.add('A181:G201',true,'CriteriosDeNegocio');tr.style='TableStyleLight9';tr.showFilterButton=true;
 const oldNotes=(await source.inspect({select:'$.sheets[*].notes[*]'})).records;
 const seen=new Set();
 for(const n of oldNotes){
  assert.ok(!seen.has(n.range));seen.add(n.range);let text=n.text;
  if(/^F\d+$/.test(n.range)){
   const r=Number(n.range.slice(1));
   if(r>=9&&r<=132){const d=decisions[r-9];text+='\n\nDECISIÓN DE DISEÑO · '+date+' · '+d.basis+'\n'+d.text+'\nReglas: '+d.ref+'. Sistema objetivo: '+d.system+'.\nEsta decisión resuelve el diseño; no convierte una capacidad no verificada del legacy en una función existente.';}
   else if(r>=138&&r<=160){const name=flat(catalog[r-138][6]),[a,d]=catalogPolicy[name];text+='\n\nDISEÑO OBJETIVO ADOPTADO POR INFERENCIA · '+date+'\nAcceso: '+a+'\n'+d+'\nConsultar lista de roles al pie. Son permisos del diseño objetivo, no permisos comprobados mediante el DOM administrativo.';}
  }else if(n.range==='G8')text+='\n\nCierre de decisiones: P=PDF; A=acuerdo explícito; I=inferencia adoptada. Sueldos conserva gestión administrativa y Dashboard el seguimiento del usuario. Los casos sin evidencia siguen un estado de revisión definido, no se clasifican como faltas ni generan importes ficticios.';
  else if(n.range==='G137')text+='\n\nEl catálogo contiene acceso y comportamiento objetivo definidos. Las notas conservan la auditoría legacy como fuente histórica separada. Las listas visibles por rol se fijan en AccesosPorRol y deben aplicarse en servidor.';
  w.notes.add({id:n.id,target:{cell:{sheetName:s.name,sheetId:s.sheetId,address:n.range}},authorId:'',createdAt:'',body:{plainText:text}});
 }
 w.recalculate();
 assert.deepEqual(s.getRange('A9:D132').values,input.map(x=>x.slice(0,4)));
 assert.deepEqual(s.getRange('F9:F132').values,input.map(x=>[x[5]]));
 for(let i=0;i<124;i++)assert.equal(pdf(s.getRange('E'+(i+9)).values[0][0]),pdf(input[i][4]));
 assert.equal(seen.size,149);assert.equal(s.tables.items.length,4);
 for(let i=0;i<access.length;i++)assert.equal(s.getRange('D'+(168+i)).values[0][0],access[i].menus.length,'Conteo de menú '+access[i].name);
 assert.equal(s.getRange('G84').values[0][0],'Reportes de Penalidad');assert.equal(s.getRange('G95').values[0][0],'Reportes de Penalidad');
 const errors=await w.inspect({kind:'match',searchTerm:'#REF!|#DIV/0!|#VALUE!|#NAME\\?|#NUM!|#SPILL!',options:{useRegex:true,maxResults:20},maxChars:1000});
 for(const [name,range] of [['politica-inicio','A1:G12'],['politica-liderazgo','A82:G84'],['politica-accesos','A164:G170'],['politica-criterios','A178:G186'],['politica-porcentajes','A193:G195']]){const p=await w.render({sheetName:s.name,range,scale:1,format:'png'});await fs.writeFile(path.join(dir,name+'.png'),new Uint8Array(await p.arrayBuffer()));}
 const md=buildMarkdown(access);
 await(await SpreadsheetFile.exportXlsx(w)).save(target);
 await fs.writeFile(path.join(out,'decisiones-mapeo-compensaciones.md'),md,'utf8');
 await fs.writeFile(path.join(dir,'cierre-mapeo-verificacion.json'),JSON.stringify({date,sheets:1,tables:4,pdfRows:124,notes:149,legacyOptions:20,extensions:3,decisions:20,roles:access.map(x=>({role:x.name,menus:x.menus.length,options:x.menus})),errors},null,2));
 console.log(JSON.stringify({target,markdown:path.join(out,'decisiones-mapeo-compensaciones.md'),roles:access.map(x=>[x.name,x.menus.length]),decisions:rules.length,concepts:input.length,notes:149}));
}catch(e){console.error(e.message);process.exitCode=1;}
function buildMarkdown(access){
 const parts=[
 '# Decisiones de Mapeo de Compensaciones',
 '31/10/2026. Base: ESQUEMA 12.pdf, páginas 2–7; auditoría DOM de las veinte opciones del legacy; acuerdos explícitos de esta conversación. **P = PDF, A = acuerdo, I = inferencia adoptada.** Son decisiones de diseño para la refactorización, no cambios ejecutados ni permisos comprobados de otros perfiles.',
 '## Menú y acceso',
 'Se conservan las veinte opciones del legacy y tres ampliaciones: Propuesta de Innovación, Cierre Diario de Pagos y Marketing. Los nombres son transversales; cambian alcance y acciones. Dashboard es la vista personal de incentivos, no sustituye Sueldos ni implica acceso a nóminas. No hay menús independientes para puntualidad, liderazgo, cada descuento o Colaborador del Mes.',
 '| Rol | Opciones visibles | Ámbito |',
 '|---|---:|---|',
 ...access.map(r=>'| '+r.name+' | '+r.menus.length+' | '+r.scope+' |'),
 'Las listas exactas están en el Excel, sección Accesos Definidos por Rol. Sueldos, Administración, Grupos por DNI, Historial, Cierre Mensual y Archivo Mensual quedan reservados a Administración. Jefatura y Jefe de Sede son el mismo perfil funcional. Facturación y Superior de Pagos acceden a reportes operativos, nunca a nóminas ajenas. Colaboradores para supervisores es una ficha operativa limitada. Nadie aprueba beneficios propios; sus casos escalan a una persona independiente autorizada. Ocultar el menú no reemplaza el control en servidor.',
 '## Reglas adoptadas',
 '| Regla | Criterio | Base |',
 '|---|---|---|',
 ...rules.slice(0,19).map(r=>'| '+r[0]+' · '+r[1]+' | '+r[4].replaceAll('|','/')+' | '+r[2]+' |'),
 '## Precisiones para implementar sin decisiones abiertas',
 '1. **Vigencia y datos.** PDF es la tarifa por defecto, no una orden de recortar fichas salariales individuales vigentes ni periodos pasados. Bases de referencia: ATC S/1,250; Jefe de Tienda S/1,500; Facturación S/1,500; Superior de Pagos S/3,000; Alta Demanda S/2,500; Cartera Media S/2,000; Virtual S/1,500; Marketing S/1,500. Registrar fecha efectiva y regla usada. Asignar cargo por ficha validada, no por usuario llamado bbva/bcp. No crear DNI o fechas reales a partir de datos de prueba. Un dato imprescindible faltante bloquea solo la liquidación afectada, con motivo visible.',
 '2. **Equipo y liderazgo.** Equipo comercial = ATC asignado al jefe/sede y periodo; Pagos o Facturación de la misma sede no se incorporan automáticamente. Resolverlo desde fichas y vigencias, sin exigir configurar un grupo manual si ya existe una relación válida. Guardar cambios de jefe/sede con fecha; el responsable de cada hecho es el vigente entonces. S/30 corresponde a cada subordinado elegible, no a una condición de todo-o-nada. La ausencia de equipo se informa como dato por resolver, no como una infracción. La pérdida del bono personal del jefe no cancela por sí sola el liderazgo.',
 '3. **SafetyPay.** Mantener el reparto comercial ATC + jefe observado en legacy: bolsa única S/300 al alcanzar 80%, en partes iguales entre participantes con asignación comercial y trabajo efectivo en el periodo, congelados al cierre. No extender automáticamente a otros cargos sin concepto equivalente. El jefe puede recibir su cuota y, separadamente, S/200 personal al 100%. El descuido confirmado afecta este último; no se inventa ese candado para la bolsa del ATC. Reporte pendiente deja el bono del jefe En Revisión. Excluir cuotas, margen y filtrado. Meta usa pagos netos de anulaciones, sede comercial de origen y mes de pago en Lima; no la sede del operador central ni códigos solo registrados.',
 '4. **Puntualidad.** Usar turno/calendario vigente y cinco minutos de tolerancia donde corresponde: 09:05 no pierde por tardanza; 09:06 cuenta seis minutos. Horarios especiales y justificaciones prevalecen. Marketing puede perder su bono por impuntualidad, pero no se inventa una tarifa por minuto ausente del PDF. Virtual no tiene esa penalidad; descanso jueves. Uniforme remoto No Aplica salvo encargo presencial documentado. El primer hecho que quita el bono no genera además multa recurrente por ese mismo hecho; posteriores incidencias distintas confirmadas sí usan la tarifa del rol. Cumplimiento Virtual carece de importe en el PDF: registrar evaluación, no inventar abono; requiere tarifa versionada antes de poder liquidarse.',
 '5. **Colaborador del Mes.** Un premio global de empresa de S/100 por cada criterio, no un premio por cada sede. Criterio 1: atenciones efectivas únicas verificadas en Pancake. No sustituirlas por clientes registrados del ERP. Criterio 2: cantidad de calificaciones validadas 4/5 y, como desempate, atenciones presenciales efectivas. Persistiendo empate se divide la bolsa del criterio a céntimos, sin exceder S/100. Una misma persona puede ganar ambos. Solo ATC que conserva puntualidad/disciplina. Sin fuente Pancake suficiente queda En Revisión; habilitar integración o importación mensual con IDs originales y revisión, no digitación repetida de cada ATC. Ranking provisional diario; adjudicación mensual de Administración.',
 '6. **Registro, operación y pago.** Normalizar tipo/número de documento y validar contra todo el histórico, con unicidad transaccional. Ventana inclusiva: alta <= fecha real de pago <= alta +168 horas. Efectivización, POS, Link Web y Pago Deuda pueden habilitar registro/LIVE; este último solo cuando se cobra comisión, paso 4. La primera operación elegible paga una sola vez por cliente/captación, no cada operación posterior. Editar nombre/documento solo antes del vínculo y del vencimiento, revalidando unicidad. Eventos de pago recalculan; consultas y una tarea de recuperación cubren fallos. Una reversa antes de cierre invalida el beneficio; tras cierre origina ajuste, nunca reescritura.',
 '7. **Calificaciones y QR.** Vincular asesor por ID y token, DNI del cliente y atención real. El S/2 de ATC/Jefe exige 4/5 estrellas y Efectivización a comisión general 1%/2% o Pago Deuda finalizado; no POS/Link ni tarifas preferenciales/comunidades para este concepto. Seleccionar varias operaciones prueba la atención, no multiplica el S/2. S/0.30 al rol que efectivamente registra/valida la atención presencial calificada, sin sumarlo al S/2 del mismo beneficiario por la misma atención. Virtual solo puede documentar apoyo remoto a una atención presencial real de sede. QR y enlace permanecen en Calificaciones; no crear página redundante.',
 '8. **TikTok, referido y atribución.** LIVE es un canal del registro común con evidencia al alta. Identificar captador, coordinador, operador y responsable de campaña efectivos; no acreditar automáticamente a todos los integrantes de un rol. Tarifa por aporte: ATC S/0.70; Jefe S/0.30; Pagos S/1; Marketing S/1. Registro general y LIVE se excluyen para la misma captación y beneficiario; distintos aportes de personas distintas pueden coexistir. Superior de Pagos recibe S/0.30 por auditoría real del registro general; otros Pagos solo reciben S/0.70 si son captadores efectivos. Referido paga 0.40% del monto operado a tarifa 1%, por operaciones vinculadas con atribución previa; no tiene un plazo de siete días impuesto por analogía.',
 '9. **Incidencias.** Jefe/Marketing reportan incidencias comerciales en Reportes de Penalidad; Pagos/Facturación originan hallazgos en Auditoría de Pagos. Un expediente único enlaza premios y cargos. Caza-Errores exige detección propia y corrección antes de escalar. Error de Datos y Error Manual no se acumulan por el mismo dato; el origen/etapa determina el código. Responsabilidad solidaria del jefe requiere la falta y omisión de supervisión confirmadas, no copiar cualquier multa del ATC. El S/0.50 de Marketing se financia del descuento confirmado de la falta, sin añadir otro cargo al asesor por esa misma causa. No automatizar aprobación de una multa por compartir sede, aunque así lo describa legacy.',
 '10. **Porcentajes, recurrencia y topes.** Cuadro de comisiones: 30/60/90% según 1/2/3+ errores distintos confirmados del mes; una sola corrección sobre comisiones elegibles, sin sumar escalones ni sueldo/bonos. Error de Pago Crítico no define base en el PDF: se adopta por inferencia la comisión individual de la operación afectada, 100% con piso S/40, sujeto a Gerencia; nunca capital del cliente ni sueldo base. Si no se conoce esa base, el caso sigue en revisión, no se inventa. Registrar saldo/ajuste sin convertirlo automáticamente en débito bancario o descuento del sueldo base. Fraude confirmado ATC aplica 100% de comisiones del mes y reemplaza porcentajes sobre la misma base. No convertir señales de revisión en fraude.',
 '11. **Innovación y Marketing.** S/50 por propuesta distinta aprobada e implementada, sin trasladar automáticamente el tope de 8 del legacy a roles cuyo PDF no lo define. Jefe: innovación <= max(0, S/400 - meta personal del mes); puede innovar sin ganar meta. Video: >=10,000 vistas, >=500 reacciones, >=5 comentarios reales dentro del mes, por publicación original única; republicaciones/capturas duplicadas no repiten el bono. Recuperación: >60 días desde el último pago, contacto/campaña previo y vínculo al retorno pagado; una recompensa por reactivación. No atribuir a Marketing un retorno solo porque ocurrió durante una campaña.',
 '12. **Cierres y auditoría.** Se infiere cierre diario por jornada/cartera/responsable; publicar SLA configurable inicial de cierre fin de turno +30 min y voucher 30 min tras pago. No aplicarlo retroactivamente ni penalizar por un reloj sin revisar incidencias justificadas. Tarifas de cierre/voucher del PDF son una incidencia por jornada, no por cada voucher; misma causa no duplica multas. Cuadre Perfecto es mensual, condicionado a todos los cierres asignados conformes. Facturación revisa, Superior coordina y Administración valida premios/cargos. Cierre mensual conserva snapshot de reglas, importes y fuentes y genera archivo consultable. No borrar operaciones fuente ni excluir acciones del administrador del historial. CTS queda fuera de la inferencia del esquema; no inventar fórmula ni opción nueva.',
 '## Datos y pruebas de aceptación',
 'Cada resultado conserva beneficiario, rol vigente, periodo, concepto, fuente/caso/operación, importe, versión de regla y revisor. Restricción de unicidad por beneficiario + concepto + evento; grupos excluyentes para captación General/LIVE y S/2/S/0.30 de la misma atención. Separar operación del cliente pagada de comisión del colaborador pagada. Dashboard: Periodo, Tipo, Concepto, Estado, Cantidad, Importe habilitado y Detalle; estados mixtos Parcial abren desglose. No mostrar pendientes como pérdidas definitivas ni saldo de incentivos como sueldo neto.',
 '**Casos a ejecutar al implementar; no se presentan como pruebas ya realizadas:**',
 '- Pago exactamente a las 168 horas habilita; un segundo después no. Tres operaciones posteriores no multiplican la captación.',
 '- Pago Deuda con transferencia/devolución, pero sin comisión cobrada, no habilita; paso 4 válido sí.',
 '- Cuatro subordinados: uno incumple y tres cumplen => liderazgo S/90, no S/0.',
 '- Meta al 85%: solo bolsa compartida; al 100%: bolsa y bono del jefe. Descuido pendiente => revisión, confirmado => no cumple el jefe.',
 '- 09:05 sin cargo; 09:06 con seis minutos a tarifa de rol. Virtual no tiene cargo por minuto ni uniforme en home office.',
 '- Dos ganadores empatados comparten S/100 del criterio; mismo ganador en ambos puede recibir S/200.',
 '- Misma atención con tres operaciones paga una vez; misma captación General/LIVE no paga dos veces al mismo beneficiario.',
 '- Reporte pendiente, propio o duplicado no genera multa/premio; jefe implicado no decide su expediente.',
 '- Reversa después de cerrar genera ajuste trazable; acceder directamente a Sueldos con ATC debe denegarse en servidor.',
 'Con esto queda definido el mapeo objetivo. Lo restante es implementación, carga de fuentes auténticas y ejecución de estas pruebas, no nuevas decisiones de menú por cada concepto.'
 ];
 return parts.join('\n\n').replace(/\|\n\n(?=\|)/g,'|\n')+'\n';
}
