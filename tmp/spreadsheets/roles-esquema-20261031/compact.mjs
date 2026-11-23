import fs from 'node:fs/promises';
import path from 'node:path';
import assert from 'node:assert/strict';
import { Workbook, SpreadsheetFile } from '@oai/artifact-tool';

const dir='D:/empresa/altoqueperuwk_prod/tmp/spreadsheets/roles-esquema-20261031';
const target='D:/empresa/altoqueperuwk_prod/outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx';
const backup=path.join(dir,'matriz-antes-de-cinco-columnas.xlsx');
try{await fs.access(backup);}catch{await fs.copyFile(target,backup);}
const roles=['Atención al Cliente','Jefe de Tienda','Facturación','Jefe Superior de Pagos','Operador de Alta Demanda','Encargada de Cartera Media','Asistente Virtual de Pagos','Diseño y Marketing'];
const pages=[2,3,4,5,6,6,6,7];
const rows=[];
const money='"S/ "#,##0.00',percent='0.00%';
function add(role,group,order,concept,type,amount,rule,proposal,page=pages[role],format=money){
  rows.push({role,group,order,concept,type,amount,rule,proposal,page,format});
}
const B='Bono (+)',C='Comisión (+)',P='Penalidad (-)';

// Familia compartida. Se conserva el concepto exacto de cada sección del PDF.
add(0,0,0,'Meta de Área',B,300,'PDF: 80% de meta; bolsa de S/300 compartida en la sede.','SafetyPay: misma vista; mostrar la parte individual según el reparto definido.');
add(1,0,0,'Bono por Meta de Sede (SafetyPay)',B,200,'PDF: 100% de meta y calidad. Bono de jefatura.','SafetyPay: misma vista, S/200 personales sin reparto; no sumar automáticamente la bolsa ATC.');

const punctual=[50,70,50,150,100,75,null,50];
const late=[.5,.7,.7,1.5,1,1,null,null];
for(let r=0;r<8;r++){
  if(r===6){
    add(r,1,0,'Bono por Cumplimiento General y Disciplina',B,'Por evaluar','PDF: sujeto a evaluación, sin importe publicado.','Mi Dashboard: equivalente funcional del bono de disciplina; sin fijar S/0.');
    add(r,1,1,'Tardanza',P,'No aplica','PDF: el perfil virtual está exento del descuento por minuto.','Asistencia: misma familia, con excepción por modalidad.');
  }else{
    add(r,1,0,'Bono Puntualidad y disciplina',B,punctual[r],r<3||r===7?'PDF: entrada 9:00, tolerancia de cinco minutos; pérdida por incumplimiento.':'PDF: importe específico del nivel de Pagos.','Mi Dashboard: mismo seguimiento, tarifa y condiciones según rol.');
    if(late[r]!=null)add(r,1,1,'Tardanza',P,late[r],'PDF: descuento por minuto de retraso; aplicar la tolerancia del rol.','Mi Dashboard: cálculo desde Asistencia, sin menú de descuento independiente.');
  }
  add(r,1,2,r===1?'Falta de Uniforme (Jefatura)':'Falta de Uniforme Completo',P,r===1?20:r>=3&&r<=6?30:10,'PDF: descuento diario una vez perdido el bono mensual.',r===6?'Incidencias: aparece en la tabla común de Pagos; validar su aplicación al perfil virtual.':'Incidencias: misma falta, importe por rol; consulta personal en Mi Dashboard.');
  add(r,1,3,'Indisciplina Recurrente Activa',P,r>=3&&r<=6?40:15,'PDF: descuento por incidencia, una vez perdido el bono mensual.','Incidencias: registrar y resolver por el autorizado; afectado consulta en Mi Dashboard.');
}
add(0,2,0,'Bono Colaborador del mes',B,100,'PDF: mayor número de atenciones efectivas en Pancake, sin pérdida de puntualidad/disciplina.','Mi Dashboard: criterio Atenciones; mismo reconocimiento, sin otro menú.');
add(0,2,1,'Bono Colaborador del mes',B,100,'PDF: más calificaciones de 4/5 estrellas y atención presencial, sin pérdida del bono mensual.','Mi Dashboard: criterio Calificaciones; confirmar si ambos premios son acumulables.');
for(let r=0;r<8;r++){
  const concept=r===1?'Bono por Aporte e Innovación Operativa (Extra)':r===0?'Bono por Propuesta de Innovación. (Toda Área)':'Bono por Propuesta de Innovación (Toda Área)';
  const rule=r===1?'PDF: aporte adicional a la meta, con ganancia o ahorro validado; menciona un tope conjunto por aclarar.':r===2?'PDF: idea que mejora el cuadre o la emisión de boletas eFac.':r===7?'PDF: campaña o copy creativo planteado y ejecutado.':'PDF: propuesta creativa validada; aprobación según el área.';
  add(r,3,0,concept,B,50,rule,'Innovación: un solo formulario transversal, con evaluación y resultado según rol.');
}
add(0,4,0,'Registro Nuevo y efectivización',C,.7,'PDF: cliente nuevo que opera dentro de sus primeros siete días.','Clientes Nuevos: registrar; el seguimiento de comisión va a Mi Dashboard.');
add(1,4,0,'Registro Nuevo y efectivización',C,.3,'PDF: cliente nuevo que opera dentro de sus primeros siete días.','Mismo flujo de Clientes Nuevos; cambia la tarifa de jefatura.');
for(const r of [3,4,5,6]){
  add(r,4,0,r===3?'Auditar los nuevos registros y efectivización.':'Registro Nuevo y efectivización',C,r===3?.3:.7,'PDF: siete días. Pág. 5 indica auditar y S/0.30; pág. 6 indica registrar y S/0.70.','Clientes Nuevos: compartir información; confirmar acción y tarifa de cada nivel de Pagos.');
}
for(const r of [0,1])add(r,5,0,'Atención Presencial Calificada',C,2,'PDF: 4/5 estrellas y operación con comisión general o pago de deuda; excluye preferenciales/comunidades.','Calificaciones: misma vista y vinculación de operaciones; comisión en Mi Dashboard.');
for(const r of [1,3,4,5,6])add(r,5,1,'Atención/Registro Presencial',B,.3,'PDF: atención presencial registrada en el sistema y calificada.','Reutilizar Calificaciones/Atención. Es distinto del bono de S/2; validar alcance del perfil virtual.');
for(let r=0;r<8;r++)add(r,6,0,'Referido',C,.004,'PDF: 0.40%, sujeto al 1% de efectivización del referido.','Referidos: misma opción para todos, con datos propios y permisos por rol.',pages[r],percent);
for(const r of [0,1])add(r,7,0,'Llamada / Contacto',C,.2,'PDF: llamada entrante contestada vía Pancake.','Llamadas: misma captura; el resultado económico se consulta en Mi Dashboard.');
for(const r of [0,1,3,4,5,6,7]){
  const task=r===0?'Soporte en registro y guía de efectivización.':r===1?'Cuota de efectivización en sede.':r===7?'Supervisión y conversión de campaña.':'Procesamiento y validación de la operación.';
  add(r,8,0,'TIKTOK LIVE','Comisión LIVE (+)',r===0?.7:r===1?.3:1,'PDF: registro y operación dentro de los primeros siete días. '+task,'TikTok Live: misma referencia; acciones y tarifa según rol, seguimiento en Mi Dashboard.');
}
add(0,9,0,'Seguridad tarjeta',B,10,'PDF: detectar tarjetas de terceros mediante sus cuatro últimos dígitos.','Tarjetas Erróneas: captura propia; revisión y bono en Mi Dashboard.');
add(1,10,0,'Bono Liderazgo',B,30,'PDF: por cada subordinado que gana puntualidad y disciplina en el mes pactado.','Mi Dashboard: automático por integrante elegible; mostrar quién pierde su aporte.');

add(1,11,0,'Comisión de Auditoría Activa (Caza-Errores)',C,1,'PDF: el jefe detecta, reporta y hace corregir errores antes de escalar a Pagos/Facturación.','Auditoría e Incidencias: una opción común para registrar hallazgos.');
add(2,11,1,'Detección Error Pago',B,20,'PDF: hallar un error de monto o cuenta antes o después de ejecutarse el pago.','Auditoría e Incidencias: mismo flujo de hallazgos; tipo y premio propios de Facturación.');
add(2,11,2,'Operación Extra',B,.2,'PDF: hallar operaciones reales no registradas por tienda o Pagos.','Auditoría e Incidencias: otro tipo de hallazgo dentro de la misma opción.');
for(const r of [3,4,5,6]){
  add(r,11,3,'Bono por Reporte de Abandono Comercial',B,1,'PDF: Pagos detecta chat abandonado por más de veinte minutos y reporta la falta.','Auditoría e Incidencias: bono al detector, separado del descuento al responsable.');
  add(r,11,4,'Detección de Error en Datos Manuales / Códigos',B,1,'PDF: detectar y corregir datos mal ingresados antes de transferir.','Auditoría e Incidencias: mismo reporte, con tipo Error de Datos.');
}
add(7,11,5,'Bono Co-Fiscalización / Alerta Temprana',C,.5,'PDF: alerta al jefe sobre error de datos o chat abandonado; importe a cargo del asesor responsable.','Auditoría e Incidencias: misma opción, alcance de Marketing.');

for(const r of [3,4,5,6]){
  add(r,12,0,'Cuadre perfecto',B,r===3?100:r===4?75:50,'PDF: incentivo por cuadre perfecto; importe según nivel de Pagos.','Cierre Bancario: registrar el cierre existente; bono automático en Mi Dashboard.');
  add(r,12,1,'Penalidad por Cierre Diario Incompleto',P,r===3?150:r===4?100:75,'PDF: descuento por no completar el cierre diario.','Cierre Bancario: mismo control, tarifa por nivel; afectado lo consulta en Mi Dashboard.');
  add(r,12,2,'Retraso Vouchers',P,r===3?50:r===4?35:25,'PDF: penalidad por retraso de vouchers, según nivel de Pagos.','Cierre Bancario: un solo seguimiento con tarifa según rol.');
  add(r,12,3,'Descuadre',P,5,'PDF: discrepancia no justificada entre Excel y banco.','Cierre Bancario: mostrar la diferencia y el descuento validado.');
}
add(7,13,0,'Bono por Video Viral',B,50,'PDF: 10 000 vistas, 500 reacciones y cinco comentarios reales dentro del mes.','Marketing: registrar evidencia; resultado económico en Mi Dashboard.');
add(7,13,1,'Recuperación',B,5,'PDF: cliente inactivo por más de sesenta días que vuelve a operar por una campaña.','Marketing: atribuir campaña y operación; seguimiento automático en Mi Dashboard.');

add(0,14,0,'Error de Datos',P,2,'PDF: dato errado en formulario detectado por Facturación o el jefe.','Incidencias: mismo catálogo de errores; descuento propio en Mi Dashboard.');
add(0,14,1,'Abandono Chat',P,2,'PDF: chat sin respuesta por más de veinte minutos, o dejar en visto/ignorar comprobantes.','Incidencias: falta propia; no confundir con el bono que recibe el detector.');
add(1,14,1,'Abandono Chat (Solidario)',P,2,'PDF: su personal deja chats sin responder por más de veinte minutos en Pancake.','Misma incidencia que ATC, con responsabilidad solidaria del jefe.');
add(0,14,2,'Mal Flujo CMR / Safety',P,2,'PDF: omitir protocolo obligatorio o responder con textos rápidos genéricos.','Incidencias: un tipo de falta, no una opción de menú.');
add(0,14,3,'Dejar Conversación / Proceso al Aire',P,2,'PDF: abandonar el proceso sin registrar datos obligatorios; detectado por Pagos.','Incidencias: mismo flujo de revisión; resultado en Mi Dashboard.');
add(0,14,4,'Error en Registro Manual o Código',P,2,'PDF: DNI, nombre, celular, correo o comunidad incorrectos antes de transferir.','Incidencias: unificar catálogo de errores, sin duplicar descuentos por el mismo hecho.');
add(1,14,5,'Error Supervisión',P,2,'PDF: error del personal que pasa su filtro y detecta Facturación.','Incidencias: mismo reporte de origen, con responsabilidad del jefe.');
add(1,14,6,'Queja Tardía / Omisión de Reporte',P,50,'PDF: queja antigua que el jefe no resolvió ni reportó oportunamente.','Incidencias: revisión autorizada; el jefe consulta el resultado en Mi Dashboard.');
for(const r of [1,3,4,5,6])add(r,14,7,'Error en cuadro de comisiones',P,'30% / 60% / 90%','PDF: descuento escalonado sobre sus comisiones por errores en reportes.','Incidencias: mismo concepto con niveles, sin tres menús ni descuentos duplicados.');
add(2,14,8,'Error con solución',P,100,'PDF: Gerencia detecta un error operativo que Facturación no vio en su filtro.','Incidencias: variante del error de control; revisión y descuento en Mi Dashboard.');
add(2,14,9,'Error sin solución',P,200,'PDF: Gerencia detecta un error crítico que Facturación no vio en su filtro.','Mismo flujo de Incidencias; cambia la gravedad y el importe.');
for(const r of [3,4,5,6])add(r,14,10,'Error de Pago Crítico',P,1,'PDF: 100%, con descuento mínimo de S/40. Base exacta del porcentaje por confirmar.','Incidencias: revisión de Facturación; mismo control para todos los niveles de Pagos.',pages[r],'0%');

rows.sort((a,b)=>a.group-b.group||a.order-b.order||a.role-b.role);
assert.deepEqual(new Set(rows.map(x=>x.role)),new Set([0,1,2,3,4,5,6,7]));
const counts=roles.map((_,r)=>rows.filter(x=>x.role===r).length);
assert.deepEqual(counts,[19,18,10,17,17,17,17,9]);
const wb=Workbook.create(),s=wb.worksheets.add('Matriz por Rol');
s.showGridLines=false;s.tabColor='#163B65';
const first=9,last=first+rows.length-1;
s.getRange(`A1:E${last}`).format.font={name:'Arial',size:10,color:'#243247'};
s.getRange(`A1:E${last}`).format.verticalAlignment='center';
s.getRange('A:A').format.columnWidth=21;
s.getRange('B:B').format.columnWidth=30;
s.getRange('C:C').format.columnWidth=12;
s.getRange('D:D').format.columnWidth=12;
s.getRange('E:E').format.columnWidth=53;
s.getRange('A1:E1').format.rowHeight=9;
s.getRange('A2').values=[['Conceptos y Menús Compartidos por Rol']];
s.getRange('A2').format.font={name:'Arial',size:15,bold:true,color:'#163B65'};
s.getRange('A2:E2').format.rowHeight=28;
s.getRange('A3').values=[['Fuente: ESQUEMA 12.pdf, pp. 2–7. Revisión: 31/10/2026.']];
s.getRange('A4').values=[['Agrupado por familia de menú. Observación distingue regla del PDF y propuesta de reutilización.']];
s.getRange('A5').values=[['SafetyPay: S/300 compartidos en sede para ATC; S/200 personales para jefatura. Son reglas diferentes.']];
s.getRange('A6').values=[['Seguimientos en Mi Dashboard; capturas en su módulo. Incluye ocho perfiles, sin agregar Administrador.']];
s.getRange('A3:E6').format.rowHeight=20;
s.getRange('A3:E6').format.font={name:'Arial',size:10,color:'#53657B'};
s.getRange('A7:E7').format.rowHeight=10;
s.getRange('A8:E8').values=[['Rol','Concepto','Tipo','Monto','Observación']];
s.getRange('A8:E8').format={fill:'#163B65',font:{name:'Arial',size:10,bold:true,color:'#FFFFFF'},rowHeight:30,wrapText:true,horizontalAlignment:'center',verticalAlignment:'center',borders:{insideVertical:{style:'thin',color:'#FFFFFF'}}};
function wrapped(text,width){
  const lines=[];let line='';
  for(const word of text.split(/\s+/)){if(line&&(line+' '+word).length>width){lines.push(line);line=word;}else line+=(line?' ':'')+word;}
  if(line)lines.push(line);return lines.join('\n');
}
const matrix=rows.map(x=>[wrapped(roles[x.role],21),wrapped(x.concept,30),wrapped(x.type,12),x.amount,`${x.rule}\nPropuesta: ${x.proposal} (p. ${x.page}).`]);
s.getRange(`A${first}:E${last}`).values=matrix;
s.getRange(`A${first}:E${last}`).format.wrapText=true;
s.getRange(`B${first}:B${last}`).format.font.bold=true;
s.getRange(`D${first}:D${last}`).format.horizontalAlignment='right';
s.getRange(`C${first}:C${last}`).format.font.color='#53657B';
let previous=-1;
for(let i=0;i<rows.length;i++){
  const row=rows[i],r=first+i;
  const lines=Math.max(...matrix[i][4].split('\n').map(x=>Math.ceil(x.length/58)))+Math.ceil(matrix[i][4].split('\n')[0].length/58);
  const nameLines=Math.max(matrix[i][0].split('\n').length,matrix[i][1].split('\n').length,matrix[i][2].split('\n').length);
  s.getRange(`A${r}:E${r}`).format.rowHeight=Math.max(48,Math.max(lines,nameLines)*12+12);
  if(row.group%2===1)s.getRange(`A${r}:E${r}`).format.fill='#F2F6FA';
  if(row.group!==previous)s.getRange(`A${r}:E${r}`).format.borders={top:{style:'medium',color:'#BACBDD'}};
  if(typeof row.amount==='number')s.getRange(`D${r}`).setNumberFormat(row.format);
  if(row.group===0){
    s.getRange(`B${r}:D${r}`).format.fill='#E3F2EB';
    s.getRange(`D${r}`).format.font={name:'Arial',size:10,bold:true,color:'#17634A'};
  }
  if(typeof row.amount==='string'&&row.amount==='Por evaluar')s.getRange(`D${r}`).format.fill='#FFF1D9';
  previous=row.group;
}
const table=s.tables.add(`A8:E${last}`,true,'ConceptosPorRol');
table.style='TableStyleLight9';table.showFilterButton=true;
s.freezePanes.freezeRows(8);
wb.recalculate();
assert.equal(s.getRange(`A8:E${last}`).values[0].length,5);
assert.equal(rows[0].amount,300);assert.equal(rows[1].amount,200);
assert.ok(matrix[0][4].includes('parte individual'));
assert.ok(matrix[1][4].includes('sin reparto'));
await fs.writeFile(path.join(dir,'cinco-columnas-verificacion.json'),JSON.stringify({rows:rows.length,roles:roles.map((role,i)=>({role,conceptos:counts[i]})),layout:{columns:5,first,last},source:'ESQUEMA 12.pdf'},null,2));
for(const [name,range] of [['cinco-columnas-inicio','A1:E16'],['cinco-columnas-pagos',`A${rows.findIndex(x=>x.group===12)+first}:E${rows.findIndex(x=>x.group===12)+first+7}`],['cinco-columnas-final',`A${last-7}:E${last}`]]){
  const p=await wb.render({sheetName:s.name,range,scale:1.2,format:'png'});
  await fs.writeFile(path.join(dir,name+'.png'),new Uint8Array(await p.arrayBuffer()));
}
await (await SpreadsheetFile.exportXlsx(wb)).save(target);
console.log(JSON.stringify({target,hojas:1,columnas:5,registros:rows.length,porRol:counts}));
