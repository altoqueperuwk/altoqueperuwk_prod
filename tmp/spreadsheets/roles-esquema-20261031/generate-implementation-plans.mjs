import fs from 'node:fs';
import path from 'node:path';
import {roles, rules, catalogPolicy, decisionFor, norm} from './mapping-policy.mjs';

const root=path.resolve('.');
const work=path.join(root,'tmp/spreadsheets/roles-esquema-20261031');
const out=path.join(root,'refactorizacion_compensaciones/plan-implementacion-20261031');
const modules=JSON.parse(fs.readFileSync(path.join(work,'implementation-modules.json'),'utf8'));
const source=JSON.parse(fs.readFileSync(path.join(work,'policy-input.json'),'utf8'));
const audit=JSON.parse(fs.readFileSync(path.join(work,'legacy-deep-audit.json'),'utf8'));
const files=new Map(modules.map(m=>[m.id,`${String(m.id).padStart(2,'0')}-${m.slug}.md`]));
const clean=x=>String(x??'').replace(/\s+/g,' ').trim();
const cell=x=>clean(x).replaceAll('|','\\|').replaceAll('<','&lt;').replaceAll('>','&gt;');
const table=(headers,rows)=>'| '+headers.map(cell).join(' | ')+' |\n| '+headers.map(()=>'---').join(' | ')+' |\n'+rows.map(row=>'| '+row.map(cell).join(' | ')+' |').join('\n')+'\n';
const bullets=xs=>xs.map(x=>`- ${x}`).join('\n');
const checks=xs=>xs.map(x=>`- [ ] ${x}`).join('\n');
const numbered=xs=>xs.map((x,i)=>`${i+1}. ${x}`).join('\n');
const docLink=id=>`[${modules.find(m=>m.id===id).name}](${files.get(id)})`;
const rel=p=>path.relative(out,path.join(root,p)).replaceAll('\\','/');
const link=p=>`[${p}](${rel(p)})`;
const fullMenus=r=>r.name==='Administrador'?modules.map(m=>m.name):r.menus;
const allowed=(r,m)=>fullMenus(r).includes(m.name);
const conceptRows=source.map((r,i)=>({id:`C${String(i+1).padStart(3,'0')}`,row:i+9,role:clean(r[0]),concept:clean(r[1]),type:clean(r[2]),amount:r[3],observation:clean(r[4]).split(/Legacy:|Propuesta:/)[0].trim(),legacy:clean(r[5]),...decisionFor(r,i+9)}));
const money=(r)=> typeof r.amount==='number' ? (norm(r.concept)==='referido' ? `${(r.amount*100).toFixed(2)}%` : norm(r.concept)==='error de pago critico' ? `${(r.amount*100).toFixed(0)}%` : `S/ ${r.amount.toLocaleString('en-US',{minimumFractionDigits:2,maximumFractionDigits:2})}`) : clean(r.amount);
const unique=xs=>[...new Set(xs)];
const existing=unique(modules.flatMap(m=>[...m.reuse,...m.services,...m.sql.map(s=>'backend/backend_implementacion/'+s)]));
for(const f of existing) if(!fs.existsSync(path.join(root,f))) throw Error('Referencia inexistente: '+f);
for(const c of conceptRows) if(!modules.some(m=>m.name===c.system)) throw Error('Concepto sin destino: '+c.id+' '+c.system);
fs.mkdirSync(out,{recursive:true});
const write=(f,s)=>fs.writeFileSync(path.join(out,f),s.trim()+'\n','utf8');

const common=`# Contrato Transversal de Implementación

Fecha de corte: 31/10/2026. Estado: plan objetivo, pendiente de ejecución. Aplica a las 23 opciones y a todos los perfiles. El diseño no altera por sí mismo reglas económicas o permisos.

## 1. Fuentes y Precedencia

1. Acuerdos explícitos del usuario, incluida la consolidación de opciones y el tratamiento de SafetyPay.
2. ESQUEMA 12.pdf, páginas 2–7: conceptos, tipos, importes y condiciones por rol. La matriz conserva 124 filas del levantamiento; algunas representan criterios separados de un mismo concepto.
3. ${link('outputs/roles-esquema-20261031/decisiones-mapeo-compensaciones.md')}: decisiones de negocio ya adoptadas. P = PDF, A = acuerdo, I = inferencia; no presentar I como cita literal del PDF.
4. ${link('tmp/spreadsheets/roles-esquema-20261031/legacy-deep-audit.json')}: evidencia de DOM/scroll/apertura de veinte opciones, solo sesión administrativa. Las mutaciones y los permisos de otros perfiles no se comprobaron.
5. AGENTS.md y skill [compensaciones-ui](C:/Users/Lenovo/.codex/skills/compensaciones-ui/SKILL.md): interfaz objetivo. Reutilizar fuentes reales del repositorio antes de construir componentes nuevos.

PDF local: [ESQUEMA 12.pdf](C:/Users/Lenovo/Downloads/ESQUEMA%2012.pdf). Matriz de trabajo: ${link('outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx')}. No se debe importar al sistema un importe de una observación antigua si contradice la decisión final. Los textos PDF que acompañan cada concepto en estos planes son extractos del levantamiento, no una nueva transcripción pericial.

No se ejecutaron cambios de aplicación, funciones SQL, datos, pagos ni producción para redactar este paquete. Los archivos citados prueban que existe código local, no que esté desplegado o aprobado por pruebas.

## 2. Catálogo, Roles y Navegación

El catálogo objetivo tiene 23 nombres: veinte del legacy y tres ampliaciones (Propuesta de Innovación, Cierre Diario de Pagos y Marketing). El mismo destino conserva el mismo nombre en todos los roles; nunca usar un if por rol para rebautizarlo. El rol sí modifica alcance, campos y acciones.

Navegación agrupada para orientación: General (Dashboard, Estadísticas); Personal (Asistencia, Sueldos, Colaboradores, Calificaciones); Registros (SafetyPay, Referidos, Llamadas, Tarjetas Erróneas, Todos los Registros); Control (Reportes de Penalidad, Auditoría de Pagos, Cierre Mensual, Archivo Mensual, Alertas); Sistema (Administración, Grupos por DNI, Historial de Cambios, Reportes); Bonos y Actividad (Propuesta de Innovación, Cierre Diario de Pagos, Marketing). Las tres ampliaciones pueden agruparse con su función cuando mejora el flujo, sin renombrar destinos. No duplicar el módulo bancario global Operaciones: queda fuera de este catálogo de Compensaciones y conserva sus permisos propios.

Sidebar de 280px fijo, sin colapso; usuario, logout y tema en footer. Header solo breadcrumb. Iconos Untitled UI coherentes por grupo, reutilizados por rol. No cambiar de grupo una misma opción para simular que es una función distinta. El detalle de rutas existentes/propuestas se encuentra en cada plan.

Ocho perfiles económicos del PDF más Administración. Los cuatro perfiles de Pagos se resuelven por cargo/asignación vigente aunque compartan rol técnico de autenticación. No inferir función por username, correo, nombre o banco; no inventar IDs de rol. Identidad = usuario autenticado → colaborador válido → cargo y asignación vigentes. Un usuario sin perfil completo recibe error de configuración, no acceso administrativo por defecto.

Sueldos, Administración, Grupos por DNI, Historial de Cambios, Cierre Mensual y Archivo Mensual son administrativos. Jefatura/Superior ven ficha operativa del equipo, sin salarios, cuentas, credenciales o permisos del personal. Facturación/Superior ven Reportes operativos, no nóminas. Admin no se vuelve beneficiario económico automáticamente y no se autoaprueba. Si no existe revisor independiente autorizado, el caso queda pendiente de asignación; no inventar una excepción de autoaprobación.

## 3. Composición Visual Obligatoria

Referencia piloto: ${link('src/features/compensaciones/atenciones/clientes-nuevos-page.tsx')} y ${link('src/features/compensaciones/atenciones/cliente-nuevo-form.tsx')}. El orden habitual es título → KPI → registro frecuente inline → Filtros de Búsqueda → datatable. Un seguimiento sin captura no necesita formulario. Asistencia coloca solicitudes debajo de KPI; SafetyPay coloca gráficos arriba y registro inmediatamente antes de filtros/tabla.

### Jerarquía y Paneles

- Títulos de KPI, registro y filtros: \`text-xs font-medium text-tertiary\`. Título principal usa CompensacionHeading; diálogos conservan jerarquía \`text-lg font-semibold text-primary\`.
- Iniciales principales en mayúscula: En Seguimiento, Bono Habilitado, Registrar Cliente Nuevo, Filtros de Búsqueda; conectores de/y en minúscula. Nombres de conceptos fuente se conservan en la definición económica, aunque se normalice su presentación.
- Reutilizar CompensacionPanel: cabecera bg-secondary y contenido frontal bg-primary con borde y esquinas superpuestas. Una sola separación de cabecera; no añadir un footer vacío ni un tercer cuadro decorativo.
- KPI: valores tabulares, \`text-display-xs font-semibold\`, iconos contextuales Clock/Check/Alert y colores semánticos warning/success/error. Importe agregado sin devengo puede ser S/ 0.00; fila aún no habilitada muestra Pendiente, no una pérdida definitiva.
- No añadir gráficos por homologación. Los tres de SafetyPay sí tienen diseño acordado: anillos concéntricos tipo Untitled UI, tamaño 30% menor respecto a la composición anterior, leyenda al costado, altura uniforme y total legible. Distribución de Estrellas conserva su gráfico y comparte fila con QR.

Patrón estructural de referencia; preferir el componente compartido existente:

\`\`\`tsx
<section className="min-w-0 rounded-2xl border border-secondary bg-secondary">
  <h2 className="px-4 pt-3 pb-5 text-xs font-medium text-tertiary">Filtros de Búsqueda</h2>
  <div className="relative -mx-px -mt-2 -mb-px rounded-xl border border-secondary bg-primary p-4 shadow-xs">
    {/* Controles Untitled UI del módulo */}
  </div>
</section>
\`\`\`

### Formularios y Anchos

- Capturas frecuentes inline; popup para editar, consultar evidencia, resolver o informar validación. No abrir otro popup solo para registrar el cliente si existe formulario principal.
- Labels breves de una línea: Tipo Doc., Nro. Documento, Nombre, Whatsapp, Comunidad, Fecha, Tipo, Notas. Mantener campo obligatorio y aria-required coherentes en frontend y servidor.
- Anchos según información: documento DNI 8 dígitos, CE 9 en el contrato actual, Whatsapp 9, tarjeta solo últimos 4; comunidad aproximadamente 15 caracteres visibles. No convertir un ancho visual en máximo de datos sin verificar el dominio.
- Nombres de usuario: ancho objetivo 35ch, ellipsis y nombre completo accesible/tooltip; no crecer flex-1 ilimitadamente. Título/Descripción toman el espacio útil restante. Código de operación permite el código real de ejemplo de 16 dígitos; validar sus reglas reales, no rechazar códigos históricos solo por la muestra.
- Formularios adaptables por grupos y filas; evitar columnas iguales o campos de fecha de medio viewport. Si no cabe, mover control completo a otra fila, sin partir etiqueta ni dígitos. Whatsapp y Comunidad comparten fila en editor de cliente.
- Texto largo: CompensacionNoteField compacto con expansión que conserva valor/cursor y botón de retorno. No abrir un popup en cada pulsación ni perder texto al cerrar; expansión por desbordamiento real o acción explícita accesible. No imponer límite de 40 caracteres para hacer caber un párrafo.
- Usar date picker/month picker existentes de Untitled UI; no input nativo distinto. Hora del registro automática; campo de fecha cuando corresponde. Nunca extraer un dato de otro formulario como regla global (ATK1, siete días, S/0.70 son específicos).

### Botones, Tablas y Avisos

- Guardar: Save01 y primary; Cancelar: XClose y secondary; Limpiar: XClose y primary; Actualizar: RefreshCw01 y primary. Todos con igual altura visual. Colores de tema del proyecto, no azul/púrpura hardcodeado.
- Acciones de fila: ButtonUtility, size=xs, color=tertiary, tooltip descriptivo y compensationTableActionClass, con fondo de hover definido. No usar glyphs Unicode en reemplazo de iconos Untitled UI. Agregar/Visualizar de operaciones en Calificaciones puede mantener texto, en tamaño compacto.
- DataTable existente, density=compact, celdas text-xs, filtros en toolbar y cabecera Filtros de Búsqueda separada. Ocultar PK internas. Clientes: **DNI | Cliente**, columnas separadas; documento nowrap/tabular, sin pill y sin salto de dígitos. Si se agrupa persona/documento por otro motivo, documento en segunda línea secundaria, no en pill.
- Código/comunidad puede tener badge semántico; estado usa pills pequeños consistentes con Asistencia. Monto y comisión habilitados tienen color semántico. No confundir estilo verde con pago del bono.
- Fecha/hora con CompensacionFechaCell: dd/mm/yyyy y hora debajo, sin coma. No truncar un número de operación, documento o importe a mitad de dígitos por falta de ancho.
- Paginación centrada: Página X de Y, 20/50/100; filtros y tamaño resetean página 1. Scroll horizontal de tabla en laptop pequeña; el documento completo no desborda horizontalmente.
- Confirmar registro/edición con useToast().addToast(success, mensaje) como Bancos; no dejar una franja verde permanente. InlineAlert para errores/contexto accionable; popup de documento apto/existente con mensaje, cierre y foco correctos.
- Diferenciar carga inicial, actualización, vacío, sin permiso, dato incompleto y error con Reintentar. Un spinner no queda indefinido por fallo silencioso; conservar datos previos identificados mientras se actualiza.

### Filtros, Accesibilidad y Componentes

- Mes de Lima: Desde inicio de mes, Hasta fin; cambiar Periodo sincroniza ambos. Limpiar vuelve al mes vigente y a página 1. Si el usuario modifica fechas manualmente, rotular Periodo como referencia y el rango efectivo explícito para no prometer dos intervalos contradictorios; consulta efectiva usa Desde/Hasta. KPI mensual y tabla de rango se distinguen visualmente.
- Atenciones: Buscar | Estado | Desde | Hasta | Periodo | Limpiar | Actualizar; sin Tipo Doc. en filtros. Buscar incluye nombre completo y documento. SafetyPay respeta orden Buscar | Banco | Código | Desde | Hasta | Riesgo | Limpiar | Descargar Excel; un filtro de estado adicional debe ser compacto y explícito si se necesita.
- React Aria imports con prefijo Aria*. Labels, errores y tooltips accesibles; teclado/Escape/focus trap/restauración de foco; no ocultar acciones solo tras hover. Diálogo scrollable y protección de cierre durante mutación.
- Tema inline en head con key ui-theme y useLayoutEffect; semantic tokens solamente. Motion con motion/react y transition duration 0.2, sin ease strings; respetar reduced motion.
- Reutilizar componentes de Compensaciones y DataTable. No reescribir el DataTable global por una mejora local ni construir otro framework visual. Archivos kebab-case. Los módulos administrativos conservan page/popup/history-drawer cuando aplica.

Referencias concretas:

${bullets(['src/features/compensaciones/shared/compensacion-panel.tsx','src/features/compensaciones/shared/compensacion-surface.tsx','src/features/compensaciones/shared/compensacion-heading.tsx','src/features/compensaciones/shared/compensacion-note-field.tsx','src/features/compensaciones/shared/compensacion-date-picker.tsx','src/features/compensaciones/shared/compensacion-fecha-cell.tsx','src/features/compensaciones/shared/compensacion-table-styles.ts','src/components/shared/data-table.tsx','src/components/shared/inline-alert.tsx','src/providers/toast-provider.tsx','src/components/application/date-picker/month-picker.tsx'].map(link))}

## 4. Estados y Contrato de Datos

Tres planos separados:

${table(['Plano','Ejemplos','Efecto'],[['Operación del Cliente','Pendiente / Pagado / Anulado','Pago real elegible y fecha final según tipo; Pago Deuda exige cobro de comisión/paso 4.'],['Elegibilidad del Incentivo','En Seguimiento / En Revisión / Habilitado / No Cumple / No Aplica','Indica cumplimiento; Parcial solo como agregado de varias líneas. No significa desembolso.'],['Nómina y Pago del Colaborador','Borrador / Validada / Liquidada / Pagada / Ajustada','Proceso administrativo posterior, con referencia e importe de pago.']])}

Toda línea económica conserva beneficiario, identidad/cargo vigentes, empresa/ámbito, periodo, concepto, origen/caso/operación, base, cantidad, tarifa, importe, versión de regla, decisión/revisor y fecha de cálculo. Guardar valores monetarios con precisión decimal/centavos, no floats acumulados. Descuentos se almacenan como cargos positivos con tipo Descuento; presentación con signo si ayuda, sin restarlos dos veces.

Unicidad del movimiento por beneficiario + concepto + evento económico estable. La versión de regla se almacena como evidencia, **no se añade a la clave de unicidad para permitir cobrar otra vez el mismo hecho**. Grupos excluyentes General/LIVE y S/2/S/0.30 por misma atención/beneficiario; aportes reales de otras personas requieren atribución y regla propia. Reintentos y concurrencia no duplican comisiones, sanciones, registros o cierres.

Contrato de consulta propuesto (adaptar nombres al servicio existente, no crear RPC duplicada por comodidad):

\`\`\`ts
type ConsultaCompensacion<T, R> = {
  items: T[];
  page: number;
  pageSize: 20 | 50 | 100;
  total: number;
  summary: R;
  scope: { kind: string; label: string };
  asOf: string;
  dataState: "complete" | "partial" | "error";
};
\`\`\`

Los filtros de identidad/empresa no son autoridad: servidor deriva el ámbito de sesión y valida cualquier filtro adicional. No enviar campos privados para ocultarlos luego con CSS. Diferenciar null/no evaluable, Pendiente y cero real. Errores de fuente mantienen En Revisión o dataState parcial, con motivo y reintento; nunca simular resultado cero.

Fechas de periodo y presentación en America/Lima. Para rango diario, consulta desde inicio inclusive hasta inicio del día siguiente exclusivo; para mes, hasta inicio del siguiente mes exclusivo. La ventana económica de registro es distinta: pago real entre alta y alta+168 horas **inclusive**. Conservar timestamps UTC y convertir para presentar; no comparar solo fecha calendario.

## 5. Reglas Económicas Comunes

${table(['Regla','Base','Definición Adoptada','Responsable'],rules.map(r=>[r[0]+' · '+r[1],r[2],r[4],r[5]]))}

Precisiones obligatorias además del detalle por opción:

- Salarios base referenciales PDF: ATC S/1250; Jefatura S/1500; Facturación S/1500; Superior de Pagos S/3000; Alta Demanda S/2500; Cartera Media S/2000; Virtual S/1500; Marketing S/1500. La ficha validada con vigencia prevalece para el periodo; no recortar importes individuales históricos automáticamente.
- Minuto de tardanza: ATC S/0.50; Jefe y Facturación S/0.70; Superior S/1.50; Alta y Media S/1.00; Virtual no aplica; Marketing no tiene tarifa por minuto inferida. Con tolerancia aplicable, 09:05 no cobra y 09:06 cuenta seis minutos desde el inicio, no uno. Justificación/turno válido prevalecen.
- Primera incidencia de uniforme/indisciplina que hace perder bono no añade una multa recurrente por el mismo hecho; hechos posteriores distintos requieren revisión. Uniforme una multa por día; home office Virtual No Aplica salvo encargo presencial documentado. Cumplimiento Virtual Por Evaluar no tiene abono inventado.
- SafetyPay: bolsa única S/300 al 80%, partes iguales entre participantes comerciales ATC+jefe elegibles con asignación y trabajo en el periodo; congelar participantes al cierre. Jefe recibe además S/200 personal al 100% sin descuido confirmado; pendiente retiene revisión. No cuotas, margen ni filtrado; no extender el candado del jefe a la bolsa ATC por analogía.
- Liderazgo S/30 por subordinado comercial elegible. Un incumplimiento confirmado excluye solo su aporte. Equipo automático por cargo/sede/vigencia; ausencia de configuración válida genera dato por resolver, no sanción. El bono propio del jefe es independiente.
- Colaborador del Mes: dos bolsas globales S/100, Pancake efectivo único y calificaciones válidas 4/5; solo ATC que conserva puntualidad/disciplina. Desempate de estrellas por atención presencial efectiva, persistiendo empate dividir la bolsa a céntimos sin excederla. Empate de criterio Pancake también divide su bolsa. No sustituir Pancake por altas ERP; falta de fuente mantiene revisión.
- Registro y LIVE: primera operación pagada dentro de 168 horas; Efectivización/POS/Link Web/Pago Deuda final. Una captación por cliente y beneficiario; edición solo sin vínculo, dentro de plazo, con nueva validación de documento. Pago genera evaluación automática y tarea de recuperación; no depender de que el usuario pulse Actualizar.
- Calificación S/2 ATC/Jefe: 4/5, presencialidad y Efectivización general 1%/2% o Pago Deuda finalizado; no POS/Link/preferenciales para este concepto. Varias operaciones no multiplican la atención. S/0.30 a registro/validación presencial real del participante, sin acumular al mismo beneficiario con S/2; Virtual solo soporte remoto documentado a presencia real.
- Referido: 0.40% de principal pagado a tarifa 1%, vinculado y atribuido antes del pago; no comisión perpetua sobre todo el historial ni siete días por analogía. Llamada: entrante contestada con evidencia única, no exige operación. Tarjeta: S/10 por detección acreditada; permitir referencia de intento bloqueado sin consumar pago inseguro; almacenar solo últimos cuatro dígitos.
- Reportes: primer hallazgo válido, evidencia, corrección y decisión independiente. Jefe caza-errores S/1 antes de escalar; Pagos reporta abandono/datos S/1; Facturación error pago S/20 u operación omitida real S/0.20; Marketing alerta S/0.50 financiado del descuento confirmado, sin nueva multa duplicada. Responsabilidad solidaria del jefe exige omisión confirmada, no copiar automáticamente la sanción del ATC.
- Cuadro: 30/60/90% por 1/2/3+ errores del mes, un ajuste sobre comisiones elegibles, no suma de porcentajes ni sueldo/bonos. Error crítico: base inferida comisión individual de la operación, 100% mínimo S/40 con Gerencia; si base desconocida, revisión. Fraude ATC confirmado reemplaza porcentajes sobre la misma base, no agrega otro 100%.
- Innovación S/50 por idea distinta aprobada e implementada; no tope universal de ocho. Jefe meta personal+innovación <=S/400/mes; liderazgo y cuota de bolsa fuera del tope. Video S/50 original con 10000 vistas/500 reacciones/5 comentarios reales en el mes; recuperación S/5 tras >60 días sin pago, campaña previa y retorno pagado, una vez por reactivación.
- Cierre diario y voucher: SLA inicial inferido configurable, sin retroactividad; diferencias se revisan, no se sanciona por cronómetro. Cuadre Perfecto mensual único Superior100/Alta75/Media50/Virtual50. Cierre Mensual administrativo congela datos y genera Archivo; reversas posteriores se ajustan en periodo abierto.

Las 124 filas económicas del levantamiento se distribuyen en los planes de su opción primaria. Que puntualidad/liderazgo figuren en Sueldos significa que allí se liquidan; el usuario consulta su seguimiento en Dashboard y el origen en Asistencia/Reportes de Penalidad. No se concede Sueldos a un rol por tener un concepto en ese plan.

## 6. Backend, Seguridad y Rendimiento

1. Separar consulta de mutación; ningún GET/consulta de pantalla genera nómina, aprueba casos o prepara parámetros con POST implícito. Evaluación asíncrona idempotente por eventos confirmados, más tarea de recuperación de eventos perdidos.
2. Autenticación y autorización en cada RPC/endpoint/exportación/storage; predicado común de empresa, identidad, sede/cartera y vigencia. Aplicar RLS o RPC segura con mínimo privilegio y search_path controlado; revisar SECURITY DEFINER y grants. Casos propios requieren otro decisor competente.
3. No exponer nóminas/cuentas en DTO operativo. Endpoints públicos de QR tienen contrato mínimo propio, token, caducidad/renovación, límites de uso y validación antiabuso, sin reutilizar RPC privada global.
4. Mutación valida nuevamente estado, versión, propiedad y reglas en transacción; bloqueo/constraint para pago vs edición, duplicados documentales y decisiones simultáneas. Frontend deshabilitado es ayuda, no seguridad.
5. Evidencia en storage privado, validación servidor de tipo/tamaño, URLs firmadas de vigencia limitada y trazabilidad. No PAN, credenciales ni tokens en logs. Limpiar huérfanos sin borrar evidencia de caso confirmado o archivado.
6. Listados paginados en servidor, resumen en consulta agregada y detalles lazy. Evitar N+1 y cargas de todas las fuentes al abrir un popup. Caché separada por usuario/ámbito/periodo/filtros, cancelación de respuesta tardía y recarga por evento. Definir presupuesto verificable con medición real: objetivo inicial tabla/detalle p95 <=2s con volumen representativo; si no se alcanza, mostrar progreso/error recuperable y corregir consulta, no ocultarlo.
7. Índices a partir de filtros y EXPLAIN medido, no añadir índices especulativos a todas las columnas. Exportación grande controlada; impedir fórmulas maliciosas en CSV/XLSX y validar filtros también en servidor.
8. Histórico y periodos cerrados inmutables: cambios de tarifa/equipo/cargo no reescriben; reversión tras cierre crea ajuste con referencia, causa y decisión. No hard delete económico ni limpieza destructiva de datos del legacy.

## 7. Evolución de Código y SQL

Reutilizar React 19, Vite 8, Tailwind v4, React Router v7, Supabase, Untitled UI, motion/react y Recharts existentes. Rutas actuales en ${link('src/main.tsx')}; catálogo/nav en ${link('src/features/compensaciones/shared/compensaciones-navigation.ts')}. Separar nombres de menú de rutas técnicas; alias conservan enlaces previos sin duplicar opción. Mantener servicios/features por módulo y extraer componentes solo ante repetición real.

Los RPC citados en cada plan se extrajeron de servicios locales. Primero contrastar firma/retorno/dependencias y versión instalada en entorno de pruebas, luego decidir extensión o migración; no crear una función casi igual por no leer la existente. Los contratos descritos como propuestos todavía no son endpoints implementados.

AGENTS.md exige para cambios SQL futuros:

1. ALTER TABLE/DROP COLUMN debajo del CREATE TABLE de esa misma tabla, en el mismo archivo; no dispersar evolución estructural.
2. Orden tabla → funciones actualizadas → consulta generadora DROP al final; incluir solo las funciones afectadas reales.
3. Una eliminación de input/menú no exige eliminar columna/histórico. Migración en ambiente de pruebas, respaldo y comparación previa a publicación.
4. Al entregar SQL modificado, resumen exacto por archivo con lista de funciones y mención explícita de cambios estructurales. La redacción de estos planes no modifica SQL.

\`\`\`sql
SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_xxx', 'f_yyy')
ORDER BY n.nspname, p.proname;
\`\`\`

Esta consulta **genera texto**, no ejecuta DROP automáticamente. Sustituir ejemplos por funciones realmente modificadas; inspeccionar dependencias y no ejecutar borrados indiscriminados ni instalar scripts completos ajenos al cambio.

## 8. Calidad Común y Definición de Terminado

${checks(['Acceso negativo por los nueve perfiles mediante URL, RPC, filtro manipulado, exportación y storage; sin fuga de campos en respuesta.','No autoaprobación; mutaciones simultáneas/reintentos no duplican ni sobrescriben estado más reciente.','Periodo Lima, inicio/fin y límite exacto de 168h verificados; limpiar/filtros/paginación coherentes.','Sin consulta global por cada fila ni spinner silencioso; cargar/error/reintentar/vacío/dato incompleto diferenciados.','Comparación visual 1920/1440, laptops 1207/1013/862 y móviles 390/360, temas claro/oscuro, teclado y reduced motion.','Misma cabecera/cuerpo de panel, tamaños, pills, iconos y títulos que Atenciones; DNI sin color, nombre legible y fechas sin coma.','Datos existentes preservados; alias probados; diferencias de reglas migradas prospectivamente con trazabilidad.','Pruebas de dominio proporcionales al cambio; no tests que solo comprueban una clase CSS. npm test y npm run build cuando se implemente código, además de pruebas SQL e integración en ambiente de prueba.','Resultado funcional validado con datos ficticios identificados y fuentes auténticas anonimizadas cuando corresponda; ningún dummy se convierte en dato laboral real.','Evidencia de lo ejecutado separada de supuestos y pruebas aún pendientes; publicación en producción requiere su propio alcance/autorización.'])}

Volver al [índice](README.md) y a la [secuencia](24-secuencia-y-validacion.md).
`;
write('00-contrato-transversal.md',common);

for(const m of modules){
 const a=audit.audited.find(a=>a.system===m.name);
 const concepts=conceptRows.filter(c=>c.system===m.name);
 const rpc=unique(m.services.flatMap(f=>[...fs.readFileSync(path.join(root,f),'utf8').matchAll(/["'\x60](f_[a-zA-Z0-9_]+)["'\x60]/g)].map(x=>x[1]))).sort();
 const src=unique([...m.reuse,...m.services]);
 const ruleRows=rules.filter(r=>m.rules.includes(r[0]));
 const tasks=[
  `Contrastar ruta y permisos actuales con este plan. Inventariar ${m.routeState.startsWith('Ruta propuesta')?'los componentes reutilizables y crear la ruta propuesta':'los componentes y contratos existentes'}; no dar por desplegado el SQL citado.`,
  `Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.`,
  `Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.`,
  `Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.`,
  `Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.`,
  `Aplicar catálogo de nombre transversal «${m.name}», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.`,
  `Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.`
 ];
 const txt=`# ${String(m.id).padStart(2,'0')}. ${m.name}

Plan de implementación · 31/10/2026 · Fase ${m.phase}. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](README.md) · [Contrato transversal obligatorio](00-contrato-transversal.md) · [Secuencia y validación](24-secuencia-y-validacion.md)

## Objetivo y Ubicación

${m.goal}

- Nombre transversal de menú: **${m.name}**; igual para todos los roles autorizados.
- Ruta objetivo: \`${m.route}\`.
- Situación: ${m.routeState}.
- Criterio de acceso: ${catalogPolicy[m.name][0]}.
- Alcance funcional: ${catalogPolicy[m.name][1]}

## Estructura Legacy y Diferencias del Destino

${a?`Origen legacy: **${a.legacy}**. ${a.description}

Elementos abiertos durante el levantamiento: ${a.opened.join('; ')}. Scroll/pie: ${a.scroll}

Límite de evidencia: ${a.limits} Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.`:`**Ampliación respecto a las veinte opciones legacy.** No se presenta como una opción independiente verificada en aquella sesión. Se conserva orientación y flujo de registro/seguimiento del legacy donde aplica; la necesidad funcional procede del PDF y del mapeo adoptado. Reutilizar datos y componentes existentes, sin duplicar el catálogo de clientes u operaciones.`}

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

${table(['Rol','Acceso al Menú','Ámbito y Acciones'],roles.map((r,i)=>[r.name,allowed(r,m)?'Sí':'No',allowed(r,m)?(m.actions?.[i]??r.capture+' '+r.review):'Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard.']))}

La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

${table(['Regla','Base','Criterio Aplicable'],ruleRows.map(r=>[r[0]+' · '+r[1],r[2],r[4]]))}

${concepts.length?`Estas son las **${concepts.length} filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

${table(['Ref.','Rol','Concepto del PDF','Tipo','Monto / Tarifa Fuente','Observación Fuente','Definición Adoptada'],concepts.map(c=>[c.id,c.role,c.concept,c.type,money(c),c.observation,`${c.text} [${c.basis}; ${c.ref}]`]))}`:`Esta opción no es origen primario de una nueva tarifa del PDF. Consume o gestiona resultados de otras fuentes; no crear un bono adicional por el hecho de incorporar esta pantalla.`}

Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

${table(['Elemento','Definición'],[['KPI',m.kpis],['Filtros',m.filters],['Datatable',m.columns],['Registro / Editor',m.form],['Detalle / Acciones',m.details]])}

Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

${numbered(m.workflow)}

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

${bullets(m.backend)}

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](00-contrato-transversal.md#4-estados-y-contrato-de-datos).

${rpc.length?`RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

${bullets(rpc.map(r=>'\`'+r+'\`'))}`:`No se identificó un servicio dedicado en los archivos seleccionados. Proponer las capacidades descritas sobre fuentes existentes; el nombre/firma definitivo se fija después de contrastar tablas y permisos, sin presentar un endpoint ficticio como implementado.`}

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

${bullets(src.map(link))}

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

${bullets(m.sql.map(f=>link('backend/backend_implementacion/'+f)))}

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

${numbered(tasks)}

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

${checks(m.accept)}
${checks(['Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.','Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.','Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.'])}

## Dependencias y Entrega

${m.depends.length?'Antes de cerrar esta opción: '+m.depends.map(docLink).join(', ')+'.':'Fundación transversal: puede iniciarse antes que los módulos funcionales; su cobertura se amplía con cada mutación implementada.'}

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
`;
 write(files.get(m.id),txt);
}

const groups=[['General',[1,2]],['Personal',[3,4,5,6]],['Registros',[7,8,9,10,11]],['Control',[12,13,14,15,16]],['Sistema',[17,18,19,20]],['Bonos y Actividad',[21,22,23]]];
const index=`# Plan de Implementación de Compensaciones

31/10/2026 · Al Toque Peru · **23 planes por opción, ocho roles del PDF y Administración**. Este paquete define el destino de la refactorización; no declara implementados los cambios.

Se mantiene el catálogo conocido del legacy: veinte opciones y tres ampliaciones del esquema. Los nombres son transversales y cada rol recibe solo las opciones, acciones y datos permitidos. Dashboard concentra seguimientos automáticos; Sueldos permanece administrativo. No se crea un menú por cada descuento o bono.

## Cómo Ejecutarlo

1. Leer [Contrato Transversal](00-contrato-transversal.md): reglas, diseño Untitled UI, identidad/permisos, estados, datos y evolución SQL.
2. Seguir [Secuencia y Validación](24-secuencia-y-validacion.md): dependencias, migración y pruebas de salida.
3. Implementar el archivo de la opción elegida; reutilizar el código citado y contrastar RPC desplegadas antes de modificar. Cada archivo incluye los nueve roles, conceptos, estructura legacy, frontend, backend y criterios verificables.

## Plan por Opción

${table(['N.º','Opción / Plan','Rol Autorizado','Fase','Situación de Ruta'],modules.map(m=>[String(m.id).padStart(2,'0'),docLink(m.id),roles.filter(r=>allowed(r,m)).map(r=>r.name).join('; '),m.phase,m.routeState]))}

## Menú Exacto por Rol

El número entre paréntesis cuenta destinos, no grupos ni permisos adicionales:

${roles.map(r=>`### ${r.name} (${fullMenus(r).length})

${fullMenus(r).map(n=>docLink(modules.find(m=>m.name===n).id)).join(' · ')}

Ámbito: **${r.scope}**. ${r.extra}`).join('\n\n')}

## Organización y Alias

Grupos propuestos de orientación, conservando los nombres de opción. La navegación de un perfil omite grupos vacíos:

${table(['Grupo','Opciones'],groups.map(([g,ids])=>[g,ids.map(docLink).join('; ')]))}

Las rutas técnicas no se renombran de forma masiva para parecerse a las etiquetas. Mantener compatibilidad:

${table(['Acceso Anterior','Destino','Condición'],[['Mis Bonos y Descuentos; /compensaciones/mis-bonos-descuentos','Dashboard personal','Consulta propia, sin RPC de Sueldos.'],['/compensaciones/liquidaciones?vista=bonos-descuentos','Dashboard personal','Resolver alias antes de cargar página administrativa; no abrir Sueldos a ATC.'],['Puntualidad; Liderazgo; seguimiento personal Colaborador del Mes','Dashboard filtrado por concepto','Conservar motor/fuentes; no borrar datos. Administración adjudica premios en Estadísticas.'],['/compensaciones/otros-bonos/tiktok_live','Todos los Registros, canal LIVE','Preservar evidencia y atribución, no duplicar registro.'],['/atencion/mi-enlace-qr','Calificaciones, panel Mi Enlace y QR','Token y enlaces públicos válidos se conservan; renovar solo por acción autorizada.'],['Incidencias / Auditoría Activa / Configuración','Reportes de Penalidad / Auditoría de Pagos / Administración','Etiqueta transversal con ruta técnica compatible y guard propio.'],['Videos / Clientes Recuperados / Alertas Tempranas','Marketing / Marketing / Reportes de Penalidad o Alertas según función','Conversión conserva fuente; denuncia no es una penalidad confirmada.']])}

## Cobertura y Fuentes

- 23 documentos funcionales + contrato común + secuencia + este índice: **26 archivos .md**, sin modificar aplicación ni datos.
- 124 filas económicas del levantamiento conservan Concepto, Rol, Tipo, Monto y Observación fuente, con definición adoptada, repartidas una sola vez por destino primario. Los seguimientos pueden consumirse en Dashboard sin crear nuevas tarifas.
- Referencias locales: ${link('outputs/roles-esquema-20261031/decisiones-mapeo-compensaciones.md')}, ${link('outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx')}, ${link('levantamiento_web_legacy/07_inspeccion_dom_scroll_y_modales.md')} y [PDF](C:/Users/Lenovo/Downloads/ESQUEMA%2012.pdf).
- La auditoría DOM previa fue de administrador, sin mutaciones; los planes no afirman validar las demás cuentas ni procesos económicos del legacy. Código local ≠ despliegue confirmado.

No hay preguntas de negocio nuevas dejadas como bloqueo: las inferencias adoptadas están marcadas. Datos auténticos faltantes, importes Por Evaluar y revisión independiente pendiente se manejan como estados explícitos, no se inventan para habilitar un pago.
`;
write('README.md',index);

const sequence=`# Secuencia, Migración y Validación

Plan de ejecución · 31/10/2026. Leer primero el [Contrato Transversal](00-contrato-transversal.md). Estos son trabajos futuros, no un reporte de cambios desplegados.

## Dependencias y Fases

${table(['Fase','Trabajo','Salida Verificable'],[['F0','Contrato común, Historial de Cambios y Administración','Identidad, perfiles funcionales, permisos, auditoría, versiones y catálogo de reglas. Sin fallback de rol ni escrituras al consultar.'],['F1','Colaboradores → Grupos por DNI → Asistencia','Identidades/asignaciones/jornadas válidas y equipos resueltos; solicitudes y justificaciones auditadas.'],['F2','Todos los Registros y capturas: Calificaciones, SafetyPay, Referidos, Llamadas, Tarjetas, Innovación, Cierre Diario, Marketing','Fuentes confiables, estados, vínculos, evidencias privadas e idempotencia; Marketing después del registro común.'],['F3','Reportes de Penalidad, Auditoría de Pagos y Estadísticas','Revisión independiente, responsabilidad por caso y rankings con fuentes verificables. Sin sanción por denuncia pendiente.'],['F4','Dashboard, Sueldos, Reportes y Alertas','Resumen coherente, detalle lazy, pagos administrativos segregados y exportaciones del ámbito. Sueldos incorpora adjudicación de Estadísticas.'],['F5','Cierre Mensual → Archivo Mensual','Snapshot íntegro, inmutable y recuperable; ajustes posteriores trazables.']])}

Dentro de una fase respetar dependencias explícitas:

${table(['Opción','Depende de'],modules.map(m=>[docLink(m.id),m.depends.length?m.depends.map(docLink).join('; '):'Contrato común / base transversal']))}

Historial es fundamento y continúa con cada módulo; la fase F0 no implica terminar de registrar eventos de funciones que aún no existen. Autorización y diseño común se fijan antes de migrar el menú; cada módulo se habilita solo con servidor seguro. Se permite implementar componentes visuales en paralelo a contratos estables, sin publicar rutas parcialmente autorizadas.

## Migración Controlada

1. Tomar inventario de contratos reales, firmas SQL instaladas, permisos y volumen de datos en ambiente de pruebas. El código de referencia no demuestra versión en servidor. Conservar cambios locales ajenos a este plan.
2. Respaldar y comparar identidades, cargos, asignaciones, periodos y referencias. Cuentas genéricas/dummy no son fichas laborales; marcar discrepancias sin fabricar DNI o fechas.
3. Crear evolución compatible y versionada: campos/tables nuevos con valores desconocidos explícitos; transformación idempotente; restricciones tras validar anomalías. Cambios estructurales solo junto al CREATE de su tabla.
4. Comparar resultados actuales/objetivo en lectura paralela con misma fuente y periodo. Explicar variaciones por regla/vigencia; no corregir silenciosamente importes ya cerrados ni convertir Pendiente en cero.
5. Migrar menú/aliases sin borrar fuentes: comprobar cada acceso antiguo del índice y que nunca atraviese un módulo administrativo desde perfil personal.
6. Habilitar por capacidad funcional/perfil con feature flag si la arquitectura lo permite. Ante fallo, deshabilitar nueva entrada/consulta y conservar esquema compatible; no revertir eliminando movimientos confirmados. Evidencias de almacenamiento conservan referencia y permisos.
7. Publicación posterior con revisión de resultados, respaldo, auditoría y pruebas. Este paquete no autoriza pagos ni mutaciones del legacy en producción.

## Matriz Mínima de Pruebas

${table(['Área','Casos Obligatorios','Resultado'],[['Roles','Nueve perfiles, URL directa/RPC/IDs manipulados/exportación/storage; perfil sin cargo y ficha ajena','Denegación segura sin fuga de campos; menús del índice exactos.'],['Segregación','Decisor es beneficiario, autor o implicado; misma sede; Admin propio','Escala a revisor autorizado independiente; nunca autoaprobación.'],['Clientes/LIVE','DNI existente; doble alta simultánea; editar documento tras validación; respuesta antigua','Unicidad atómica; validación actual y guardado coherentes; evidencia LIVE preservada.'],['Siete días','Pago en alta, exactamente +168h, +168h+1s; varias operaciones','Dos primeros límites elegibles, último no; una captación, no N comisiones.'],['Pago Deuda','Pasos previos vs paso4 cobro de comisión; pendientes/cancelados','Solo final real habilita; estado operativo separado del bono.'],['Calificaciones','Varias operaciones; general/preferencial/POS/Link; estrellas3/4/5','S/2 una vez solo en elegibles, no multiplicar; QR seguro y privado segregado.'],['SafetyPay','79.99/80/99.99/100%; sede origen vs operador; caso chats pendiente/confirmado','Bolsa comercial al80%; jefe200 al100% con condición propia; sin cuotas ni doble bolsa.'],['Liderazgo','Cuatro subordinados, uno incumple; equipo válido sin grupo manual; pagos en misma sede','S/90 y explicación individual; equipo automático comercial; Pagos excluido.'],['Puntualidad','09:05/09:06, turno especial, justificación pendiente, Virtual remoto','Tolerancia/6min correctos por tarifa; sin minuto Virtual o uniforme remoto.'],['Premios del Mes','Pancake ausente; empate; dos criterios mismo ganador','Revisión por fuente faltante; bolsa100 por criterio, reparto exacto y hasta200 al mismo ganador.'],['Incidencias','Duplicado por dos reporteros; mismo dato en ErrorManual/Datos; uniforme primer/recurrente','Un caso/mismo hecho sin doble cargo; revisión independiente y recurrencia acreditada.'],['Porcentajes','1/2/3errores; fraude confirmado; error crítico sin base','30/60/90 único; reemplazo sobre misma base; dato faltante no inventa descuento.'],['Innovación/Marketing','Aprobación sin implementación; jefe tope; umbrales incompletos; recuperación60d','Sin pago prematuro; topes correctos; >60 estricto y atribución previa.'],['Cierre Diario','Dos envíos; multa por varios vouchers; caída justificada; cuota mensual','Sin duplicado; una jornada/causa; caso revisado; CuadrePerfecto mensual único.'],['Cierre Mensual','Dos cierres simultáneos; cambio tarifa; reversa posterior; JSONalterado','Snapshot íntegro e idempotente; ajuste en periodo abierto; importación inválida rechazada.'],['Rendimiento','Tabla/detalle con volumen representativo y cambios rápidos de filtros/usuario','Sin N+1 ni respuestas obsoletas; medir p95 objetivo inicial<=2s, corregir consultas si falla.'],['UI','1920/1440/1207/1013/862/390/360, claro/oscuro, teclado/reducedmotion','Panels/labels/iconos/tablas consistentes; no overflow de página ni dígitos partidos.']])}

Para SafetyPay añadir prueba de reparto: S/300 entre tres participantes comerciales válidos = S/100 cada uno; al100% el jefe conserva esa cuota y suma su S/200 personal cuando no hay descuido confirmado. Un pendiente no anula definitivamente y no transfiere ese candado a los ATC.

## Automatización y Revisión

- Pruebas de dominio y contratos para cálculos, deduplicación, transiciones, permisos y concurrencia. Pruebas SQL sobre datos de prueba dentro de transacciones/entorno aislado; nunca comprobar un pago haciendo un pago real.
- Pruebas de integración de evento de operación pagada → evaluación → Dashboard → Sueldos → Cierre/Archivo; reversa y evento repetido incluidos.
- En frontend ejecutar npm test y npm run build al implementar; añadir pruebas útiles para comportamiento nuevo, no snapshots de clases CSS que repiten la implementación.
- Revisar por DOM y visualmente cada composición con datos representativos, vacíos, errores y nombres largos. Separar evidencia visual de verificación económica.
- Guardar resultados por módulo: entorno/versión, datos de prueba, esperado/obtenido y limitaciones. Un build correcto no prueba permisos SQL; una tabla verde no prueba desembolso.

## Cierre del Trabajo de Implementación

${checks(['Los 23 destinos tienen acceso y nombre coherentes; ningún rol obtiene opciones solo por compartir nombre de banco o sede.','Las 124 filas económicas tienen tarifa/condición y fuente; Por Evaluar y datos faltantes quedan explícitos, no abonados automáticamente.','Se retiraron menús redundantes preservando alias, histórico y fuentes; Dashboard responde a seguimientos sin exponer Sueldos.','Backend protege todas las consultas/mutaciones/exportaciones/storage y no hay autoaprobación.','Cálculos de frontera, concurrencia, reversas, vigencia y cierre aprobados con evidencia.','Diseño Untitled UI revisado por perfil y tamaño; formulario inline y acciones compactas según plan.','Migración probada, comparación de importes explicada y reversión compatible documentada.','Archivos SQL modificados cumplen AGENTS.md y entrega por archivo/función; despliegue identificado por separado.'])}

## Alcance de la Entrega Documental Actual

Se generaron y verificaron estructura, referencias locales, vínculos Markdown, cobertura de catálogo/roles y distribución de las 124 filas. No se ejecutaron pruebas funcionales, build, mutaciones SQL o inspección nueva del legacy como parte de esta redacción. Queda trabajo de implementación y validación real descrito arriba, no una promesa de resultados ya comprobados.
`;
write('24-secuencia-y-validacion.md',sequence);

// Validación documental, no pruebas de aplicación.
const written=fs.readdirSync(out).filter(f=>f.endsWith('.md'));
if(written.length!==26) throw Error('Número de documentos inesperado '+written.length);
const seen=new Set();
const visiting=new Set();
function visit(id){if(visiting.has(id))throw Error('Dependencia circular '+id);if(seen.has(id))return;visiting.add(id);for(const d of modules.find(m=>m.id===id).depends)visit(d);visiting.delete(id);seen.add(id);}
modules.forEach(m=>visit(m.id));
for(const f of written){
 const text=fs.readFileSync(path.join(out,f),'utf8');
 if((text.match(/^```/gm)||[]).length%2)throw Error('Code fence '+f);
 for(const match of text.matchAll(/\]\(([^)]+)\)/g)){
  const dest=match[1];if(/^(https?:|[A-Z]:\/)/i.test(dest))continue;
  const target=decodeURIComponent(dest.split('#')[0]);if(target&&!fs.existsSync(path.resolve(out,target)))throw Error('Link inexistente '+f+' '+target);
 }
 if(/^\d\d-(?!contrato|secuencia)/.test(f)){
  for(const r of roles)if(!text.includes('| '+r.name+' |'))throw Error('Rol ausente '+f+' '+r.name);
 }
}
for(const c of conceptRows){
 const occurrences=modules.reduce((n,m)=>n+(fs.readFileSync(path.join(out,files.get(m.id)),'utf8').includes('| '+c.id+' |')?1:0),0);
 if(occurrences!==1)throw Error('Cobertura incorrecta '+c.id+' '+occurrences);
}
const result={output:out,files:written.length,options:modules.length,roles:roles.length,concepts:conceptRows.length,references:existing.length,conceptsByOption:Object.fromEntries(modules.map(m=>[m.name,conceptRows.filter(c=>c.system===m.name).length])),checks:'Links locales, referencias de código/SQL, 9 roles por opción, 124 conceptos una vez, DAG sin ciclos y fences balanceados.'};
fs.writeFileSync(path.join(work,'implementation-plan-validation.json'),JSON.stringify(result,null,2)+'\n');
console.log(JSON.stringify(result,null,2));
