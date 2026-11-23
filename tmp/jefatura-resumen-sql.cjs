const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'..');
const harness=fs.readFileSync(path.join(root,'refactorizacion_compensaciones/scripts/jefatura-development.cjs'),'utf8');
const entries=[...harness.matchAll(/^ '([^']+\.sql)':\[([^\n]+)\],/gm)].map(m=>[m[1],[...m[2].matchAll(/'(f_[^']+)'/g)].map(n=>n[1])]);
entries.push(['63.compensaciones_jefatura.sql',['f_private_compensacion_jefatura_ruta_permitida','f_private_compensacion_jefatura_registro_presencial','f_get_compensacion_jefatura']],['64.compensaciones_jefatura_permisos.sql',[]],['65.compensaciones_jefatura_descuentos.sql',['f_private_compensacion_jefatura_descuento_incidente','f_private_compensacion_jefatura_cuadro']]);
const desc={
20:'Contexto de Jefatura por sede, resumen propio y revisión de asistencia. Excluye administración de sueldos/configuración y tipos ajenos al cargo.',
26:'Listado con capacidad real de resolución y aprobación de correcciones del ATC de su sede; rechaza correcciones propias y solicitudes creadas por el revisor.',
27:'Valida alcance y autoría, incorpora identidad mínima a opciones, reserva bonos personales al propio jefe y evita alta manual del registro presencial automático. La resolución valida operación elegible de calificaciones y tope conjunto meta/innovación.',
29:'Acota catálogo, listado, registro y revisión a la sede/ATC. Reportante propio y responsables autorizados. El resolver conserva descargo y revisión independiente; serializa hechos, calcula uniforme/indisciplina y confirma errores del cuadro para el cálculo mensual.',
30:'Integra registro presencial y escala de errores del cuadro; recalcula cronología de uniforme/indisciplina en preliquidación sin modificar snapshots oficiales. TikTok automático deja de bloquear como evento genérico; una conversión de Jefatura sin revisión de cuota tiene bloqueo específico.',
35:'Permite QR propio a colaboradores activos con cargo Jefe de Tienda, conservando el flujo ATC.',
44:'Habilita clientes nuevos propios para Jefatura con cargo/asignación válida; mantiene consulta administrativa.',
48:'Amplía registro SafetyPay a Jefatura con asignación vigente, dentro de su sede.',
53:'Filas y panel SafetyPay aceptan alcance de sede para Jefatura y conservan el alcance propio ATC.',
55:'El helper de identidad admite Jefatura activa y enlazada al colaborador; conserva validación, edición, creador y plazo de siete días de sus consumidores.',
58:'El cálculo TikTok de Jefatura requiere conversión pagada y cuota de sede confirmada. Las dos RPC nuevas consultan y registran revisión administrativa con evidencia/comentario, actor y fecha; no aprueban dinero ni alteran la tarifa. ATC conserva su conversión.',
59:'Catálogo de 18 conceptos del Jefe mediante sobrecarga privada, fuentes separadas de presencial/estrellas, auditoría y descuentos. Consultas y detalle exclusivamente propios con proyección de datos mínima; ATC conserva su catálogo anterior.',
62:'La consulta permite al jefe guardar operaciones sólo en sus propias respuestas pendientes; las respuestas del equipo son de consulta para este enlace.',
63:'Política de rutas de Jefatura, registro presencial automático sin duplicidad histórica y panel de responsabilidades por sede. Usa la configuración efectiva por fecha del motor existente y avisa cuando sólo existe un borrador sin fuente efectiva/publicada.',
64:'Bloque DO, sin funciones nuevas. Agrega panel, clientes nuevos, auditoría y resumen propio a jefes que ya tenían Compensaciones y retira opciones incompatibles. Usa las funciones de permisos con historial; no modifica permisos ATC.',
65:'Helpers privados: primera falta que retira puntualidad sin multa duplicada, hechos posteriores, uniforme único por día y escala mensual configurada sobre comisiones. Deduplica ajustes manuales identificados expresamente como errores del cuadro.'
};
const body=entries.sort((a,b)=>parseInt(a[0])-parseInt(b[0])).map(([file,names])=>`[${file}](${root.replaceAll('\\','/')}/backend/backend_implementacion/${file})\n${names.map(n=>'- '+n).join('\n')}${names.length?'\n':''}${desc[parseInt(file)]}\n`).join('\n');
fs.writeFileSync(path.join(root,'backend/documentacion_funcional/jefatura-cambios-sql.md'),body+'\nSin ALTER TABLE, DROP COLUMN ni ejecución de DROP FUNCTION en esta entrega. Se incluyen consultas finales de inventario de firmas afectadas. Funciones y permisos aplicados sólo en desarrollo; fixtures revertidos, matrices y registros económicos permanentes conservados.\n');
console.log(JSON.stringify({files:entries.length,functions:entries.reduce((n,x)=>n+x[1].length,0)}));
