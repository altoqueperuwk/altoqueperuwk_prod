# Contrato Transversal de Implementación

Actualizado: 02/11/2026. **Plan de implementación pendiente; no acredita despliegue ni cambios ejecutados.**

[Índice vigente](README.md) · [Contrato transversal](00-contrato-transversal.md) · [Planes por rol](roles/README.md)

## 1. Fuentes y Precedencia

1. Acuerdos posteriores explícitos del usuario, incluido menú + cards, registro/revisión por concepto y supervisión de asuntos no bancarios.
2. [Excel de trabajo aceptado](../../archivo-historico/outputs/esquema-centro-trabajo-20261102/Esquema_Roles_Conceptos_menu_y_cards.xlsx): Cuadro A:F conserva el PDF; N:U responsabilidades/condiciones, V:X navegación. Mapa legacy conserva cobertura DOM separada de propuestas.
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

## 3. Composición Visual Obligatoria

Referencia piloto: [src/features/compensaciones/atenciones/clientes-nuevos-page.tsx](../../src/features/compensaciones/atenciones/clientes-nuevos-page.tsx) y [src/features/compensaciones/atenciones/cliente-nuevo-form.tsx](../../src/features/compensaciones/atenciones/cliente-nuevo-form.tsx). El orden habitual es título → KPI → registro frecuente inline → Filtros de Búsqueda → datatable. Un seguimiento sin captura no necesita formulario. Asistencia coloca solicitudes debajo de KPI; SafetyPay coloca gráficos arriba y registro inmediatamente antes de filtros/tabla.

### Jerarquía y Paneles

- Títulos de KPI, registro y filtros: `text-xs font-medium text-tertiary`. Título principal usa CompensacionHeading; diálogos conservan jerarquía `text-lg font-semibold text-primary`.
- Iniciales principales en mayúscula: En Seguimiento, Bono Habilitado, Registrar Cliente Nuevo, Filtros de Búsqueda; conectores de/y en minúscula. Nombres de conceptos fuente se conservan en la definición económica, aunque se normalice su presentación.
- Reutilizar CompensacionPanel: cabecera bg-secondary y contenido frontal bg-primary con borde y esquinas superpuestas. Una sola separación de cabecera; no añadir un footer vacío ni un tercer cuadro decorativo.
- KPI: valores tabulares, `text-display-xs font-semibold`, iconos contextuales Clock/Check/Alert y colores semánticos warning/success/error. Importe agregado sin devengo puede ser S/ 0.00; fila aún no habilitada muestra Pendiente, no una pérdida definitiva.
- No añadir gráficos por homologación. Los tres de SafetyPay sí tienen diseño acordado: anillos concéntricos tipo Untitled UI, tamaño 30% menor respecto a la composición anterior, leyenda al costado, altura uniforme y total legible. Distribución de Estrellas conserva su gráfico y comparte fila con QR.

Patrón estructural de referencia; preferir el componente compartido existente:

```tsx
<section className="min-w-0 rounded-2xl border border-secondary bg-secondary">
  <h2 className="px-4 pt-3 pb-5 text-xs font-medium text-tertiary">Filtros de Búsqueda</h2>
  <div className="relative -mx-px -mt-2 -mb-px rounded-xl border border-secondary bg-primary p-4 shadow-xs">
    {/* Controles Untitled UI del módulo */}
  </div>
</section>
```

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

- [src/features/compensaciones/shared/compensacion-panel.tsx](../../src/features/compensaciones/shared/compensacion-panel.tsx)
- [src/features/compensaciones/shared/compensacion-surface.tsx](../../src/features/compensaciones/shared/compensacion-surface.tsx)
- [src/features/compensaciones/shared/compensacion-heading.tsx](../../src/features/compensaciones/shared/compensacion-heading.tsx)
- [src/features/compensaciones/shared/compensacion-note-field.tsx](../../src/features/compensaciones/shared/compensacion-note-field.tsx)
- [src/features/compensaciones/shared/compensacion-date-picker.tsx](../../src/features/compensaciones/shared/compensacion-date-picker.tsx)
- [src/features/compensaciones/shared/compensacion-fecha-cell.tsx](../../src/features/compensaciones/shared/compensacion-fecha-cell.tsx)
- [src/features/compensaciones/shared/compensacion-table-styles.ts](../../src/features/compensaciones/shared/compensacion-table-styles.ts)
- [src/components/shared/data-table.tsx](../../src/components/shared/data-table.tsx)
- [src/components/shared/inline-alert.tsx](../../src/components/shared/inline-alert.tsx)
- [src/providers/toast-provider.tsx](../../src/providers/toast-provider.tsx)
- [src/components/application/date-picker/month-picker.tsx](../../src/components/application/date-picker/month-picker.tsx)

## 4. Estados, Caso y Efectos Económicos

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

Reutilizar React 19, Vite 8, Tailwind v4, React Router v7, Supabase, Untitled UI, motion/react y Recharts existentes. Rutas actuales en [src/main.tsx](../../src/main.tsx); catálogo/nav en [src/features/compensaciones/shared/compensaciones-navigation.ts](../../src/features/compensaciones/shared/compensaciones-navigation.ts). Separar nombres de menú de rutas técnicas; alias conservan enlaces previos sin duplicar opción. Mantener servicios/features por módulo y extraer componentes solo ante repetición real.

Los RPC citados en cada plan se extrajeron de servicios locales. Primero contrastar firma/retorno/dependencias y versión instalada en entorno de pruebas, luego decidir extensión o migración; no crear una función casi igual por no leer la existente. Los contratos descritos como propuestos todavía no son endpoints implementados.

AGENTS.md exige para cambios SQL futuros:

1. ALTER TABLE/DROP COLUMN debajo del CREATE TABLE de esa misma tabla, en el mismo archivo; no dispersar evolución estructural.
2. Orden tabla → funciones actualizadas → consulta generadora DROP al final; incluir solo las funciones afectadas reales.
3. Una eliminación de input/menú no exige eliminar columna/histórico. Migración en ambiente de pruebas, respaldo y comparación previa a publicación.
4. Al entregar SQL modificado, resumen exacto por archivo con lista de funciones y mención explícita de cambios estructurales. La redacción de estos planes no modifica SQL.

```sql
SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_xxx', 'f_yyy')
ORDER BY n.nspname, p.proname;
```

Esta consulta **genera texto**, no ejecuta DROP automáticamente. Sustituir ejemplos por funciones realmente modificadas; inspeccionar dependencias y no ejecutar borrados indiscriminados ni instalar scripts completos ajenos al cambio.

## 8. Calidad Común y Definición de Terminado

- [ ] Acceso negativo por los nueve perfiles mediante URL, RPC, filtro manipulado, exportación y storage; sin fuga de campos en respuesta.
- [ ] Menú y card comparten destino/permiso; no autoaprobación; mutaciones simultáneas/reintentos no duplican ni sobrescriben estado más reciente.
- [ ] Periodo Lima, inicio/fin y límite exacto de 168h verificados; limpiar/filtros/paginación coherentes.
- [ ] Sin consulta global por cada fila ni spinner silencioso; cargar/error/reintentar/vacío/dato incompleto diferenciados.
- [ ] Comparación visual 1920/1440, laptops 1207/1013/862 y móviles 390/360, temas claro/oscuro, teclado y reduced motion.
- [ ] Misma cabecera/cuerpo de panel, tamaños, pills, iconos y títulos que Atenciones; DNI sin color, nombre legible y fechas sin coma.
- [ ] Datos existentes preservados; alias probados; diferencias de reglas migradas prospectivamente con trazabilidad.
- [ ] Pruebas de dominio proporcionales al cambio; no tests que solo comprueban una clase CSS. npm test y npm run build cuando se implemente código, además de pruebas SQL e integración en ambiente de prueba.
- [ ] Resultado funcional validado con datos ficticios identificados y fuentes auténticas anonimizadas cuando corresponda; ningún dummy se convierte en dato laboral real.
- [ ] Evidencia de lo ejecutado separada de supuestos y pruebas aún pendientes; publicación en producción requiere su propio alcance/autorización.

Volver al [índice](README.md) y a la [secuencia](24-secuencia-y-validacion.md).
