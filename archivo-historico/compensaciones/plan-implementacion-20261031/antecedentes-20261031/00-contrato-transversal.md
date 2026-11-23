> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# Contrato Transversal de Implementación

Fecha de corte: 31/10/2026. Estado: plan objetivo, pendiente de ejecución. Aplica a las 23 opciones y a todos los perfiles. El diseño no altera por sí mismo reglas económicas o permisos.

## 1. Fuentes y Precedencia

1. Acuerdos explícitos del usuario, incluida la consolidación de opciones y el tratamiento de SafetyPay.
2. ESQUEMA 12.pdf, páginas 2–7: conceptos, tipos, importes y condiciones por rol. La matriz conserva 124 filas del levantamiento; algunas representan criterios separados de un mismo concepto.
3. [archivo-historico/outputs/roles-esquema-20261031/decisiones-mapeo-compensaciones.md](../../../archivo-historico/outputs/roles-esquema-20261031/decisiones-mapeo-compensaciones.md): decisiones de negocio ya adoptadas. P = PDF, A = acuerdo, I = inferencia; no presentar I como cita literal del PDF.
4. [tmp/spreadsheets/roles-esquema-20261031/legacy-deep-audit.json](../../../tmp/spreadsheets/roles-esquema-20261031/legacy-deep-audit.json): evidencia de DOM/scroll/apertura de veinte opciones, solo sesión administrativa. Las mutaciones y los permisos de otros perfiles no se comprobaron.
5. AGENTS.md y skill [compensaciones-ui](C:/Users/Lenovo/.codex/skills/compensaciones-ui/SKILL.md): interfaz objetivo. Reutilizar fuentes reales del repositorio antes de construir componentes nuevos.

PDF local: [ESQUEMA 12.pdf](C:/Users/Lenovo/Downloads/ESQUEMA%2012.pdf). Matriz de trabajo: [archivo-historico/outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx](../../../archivo-historico/outputs/roles-esquema-20261031/matriz-roles-compensaciones.xlsx). No se debe importar al sistema un importe de una observación antigua si contradice la decisión final. Los textos PDF que acompañan cada concepto en estos planes son extractos del levantamiento, no una nueva transcripción pericial.

No se ejecutaron cambios de aplicación, funciones SQL, datos, pagos ni producción para redactar este paquete. Los archivos citados prueban que existe código local, no que esté desplegado o aprobado por pruebas.

## 2. Catálogo, Roles y Navegación

El catálogo objetivo tiene 23 nombres: veinte del legacy y tres ampliaciones (Propuesta de Innovación, Cierre Diario de Pagos y Marketing). El mismo destino conserva el mismo nombre en todos los roles; nunca usar un if por rol para rebautizarlo. El rol sí modifica alcance, campos y acciones.

Navegación agrupada para orientación: General (Dashboard, Estadísticas); Personal (Asistencia, Sueldos, Colaboradores, Calificaciones); Registros (SafetyPay, Referidos, Llamadas, Tarjetas Erróneas, Todos los Registros); Control (Reportes de Penalidad, Auditoría de Pagos, Cierre Mensual, Archivo Mensual, Alertas); Sistema (Administración, Grupos por DNI, Historial de Cambios, Reportes); Bonos y Actividad (Propuesta de Innovación, Cierre Diario de Pagos, Marketing). Las tres ampliaciones pueden agruparse con su función cuando mejora el flujo, sin renombrar destinos. No duplicar el módulo bancario global Operaciones: queda fuera de este catálogo de Compensaciones y conserva sus permisos propios.

Sidebar de 280px fijo, sin colapso; usuario, logout y tema en footer. Header solo breadcrumb. Iconos Untitled UI coherentes por grupo, reutilizados por rol. No cambiar de grupo una misma opción para simular que es una función distinta. El detalle de rutas existentes/propuestas se encuentra en cada plan.

Ocho perfiles económicos del PDF más Administración. Los cuatro perfiles de Pagos se resuelven por cargo/asignación vigente aunque compartan rol técnico de autenticación. No inferir función por username, correo, nombre o banco; no inventar IDs de rol. Identidad = usuario autenticado → colaborador válido → cargo y asignación vigentes. Un usuario sin perfil completo recibe error de configuración, no acceso administrativo por defecto.

Sueldos, Administración, Grupos por DNI, Historial de Cambios, Cierre Mensual y Archivo Mensual son administrativos. Jefatura/Superior ven ficha operativa del equipo, sin salarios, cuentas, credenciales o permisos del personal. Facturación/Superior ven Reportes operativos, no nóminas. Admin no se vuelve beneficiario económico automáticamente y no se autoaprueba. Si no existe revisor independiente autorizado, el caso queda pendiente de asignación; no inventar una excepción de autoaprobación.

## 3. Composición Visual Obligatoria

Referencia piloto: [src/features/compensaciones/atenciones/clientes-nuevos-page.tsx](../../../src/features/compensaciones/atenciones/clientes-nuevos-page.tsx) y [src/features/compensaciones/atenciones/cliente-nuevo-form.tsx](../../../src/features/compensaciones/atenciones/cliente-nuevo-form.tsx). El orden habitual es título → KPI → registro frecuente inline → Filtros de Búsqueda → datatable. Un seguimiento sin captura no necesita formulario. Asistencia coloca solicitudes debajo de KPI; SafetyPay coloca gráficos arriba y registro inmediatamente antes de filtros/tabla.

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

- [src/features/compensaciones/shared/compensacion-panel.tsx](../../../src/features/compensaciones/shared/compensacion-panel.tsx)
- [src/features/compensaciones/shared/compensacion-surface.tsx](../../../src/features/compensaciones/shared/compensacion-surface.tsx)
- [src/features/compensaciones/shared/compensacion-heading.tsx](../../../src/features/compensaciones/shared/compensacion-heading.tsx)
- [src/features/compensaciones/shared/compensacion-note-field.tsx](../../../src/features/compensaciones/shared/compensacion-note-field.tsx)
- [src/features/compensaciones/shared/compensacion-date-picker.tsx](../../../src/features/compensaciones/shared/compensacion-date-picker.tsx)
- [src/features/compensaciones/shared/compensacion-fecha-cell.tsx](../../../src/features/compensaciones/shared/compensacion-fecha-cell.tsx)
- [src/features/compensaciones/shared/compensacion-table-styles.ts](../../../src/features/compensaciones/shared/compensacion-table-styles.ts)
- [src/components/shared/data-table.tsx](../../../src/components/shared/data-table.tsx)
- [src/components/shared/inline-alert.tsx](../../../src/components/shared/inline-alert.tsx)
- [src/providers/toast-provider.tsx](../../../src/providers/toast-provider.tsx)
- [src/components/application/date-picker/month-picker.tsx](../../../src/components/application/date-picker/month-picker.tsx)

## 4. Estados y Contrato de Datos

Tres planos separados:

| Plano | Ejemplos | Efecto |
| --- | --- | --- |
| Operación del Cliente | Pendiente / Pagado / Anulado | Pago real elegible y fecha final según tipo; Pago Deuda exige cobro de comisión/paso 4. |
| Elegibilidad del Incentivo | En Seguimiento / En Revisión / Habilitado / No Cumple / No Aplica | Indica cumplimiento; Parcial solo como agregado de varias líneas. No significa desembolso. |
| Nómina y Pago del Colaborador | Borrador / Validada / Liquidada / Pagada / Ajustada | Proceso administrativo posterior, con referencia e importe de pago. |


Toda línea económica conserva beneficiario, identidad/cargo vigentes, empresa/ámbito, periodo, concepto, origen/caso/operación, base, cantidad, tarifa, importe, versión de regla, decisión/revisor y fecha de cálculo. Guardar valores monetarios con precisión decimal/centavos, no floats acumulados. Descuentos se almacenan como cargos positivos con tipo Descuento; presentación con signo si ayuda, sin restarlos dos veces.

Unicidad del movimiento por beneficiario + concepto + evento económico estable. La versión de regla se almacena como evidencia, **no se añade a la clave de unicidad para permitir cobrar otra vez el mismo hecho**. Grupos excluyentes General/LIVE y S/2/S/0.30 por misma atención/beneficiario; aportes reales de otras personas requieren atribución y regla propia. Reintentos y concurrencia no duplican comisiones, sanciones, registros o cierres.

Contrato de consulta propuesto (adaptar nombres al servicio existente, no crear RPC duplicada por comodidad):

```ts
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
```

Los filtros de identidad/empresa no son autoridad: servidor deriva el ámbito de sesión y valida cualquier filtro adicional. No enviar campos privados para ocultarlos luego con CSS. Diferenciar null/no evaluable, Pendiente y cero real. Errores de fuente mantienen En Revisión o dataState parcial, con motivo y reintento; nunca simular resultado cero.

Fechas de periodo y presentación en America/Lima. Para rango diario, consulta desde inicio inclusive hasta inicio del día siguiente exclusivo; para mes, hasta inicio del siguiente mes exclusivo. La ventana económica de registro es distinta: pago real entre alta y alta+168 horas **inclusive**. Conservar timestamps UTC y convertir para presentar; no comparar solo fecha calendario.

## 5. Reglas Económicas Comunes

| Regla | Base | Definición Adoptada | Responsable |
| --- | --- | --- | --- |
| R01 · Fuentes y vigencia | P+A+I | Acuerdos explícitos prevalecen; PDF define importes por rol. La ficha individual validada conserva su vigencia. Migrar prospectivamente sin recalcular meses cerrados. | Administración |
| R02 · Menú y seguridad | A+I | 20 opciones legacy + 3 ampliaciones en el catálogo global; cada rol ve su lista. Dashboard reúne seguimiento. Sueldos/cierres mensuales son administrativos; validar permisos también en servidor. | Administración |
| R03 · Estados e importes | A+I | Separar elegibilidad y pago. En Seguimiento / En Revisión / Habilitado / No Cumple / No Aplica; luego Liquidado / Pagado. Pendiente no equivale a comisión S/0 definitiva. | Sistema / Administración |
| R04 · Equipo e identidad | I | Vincular usuario-colaborador por ID, no por nombre. Resolver equipo comercial por sede, cargo y vigencia; guardar historia y excepciones. Un dato faltante genera revisión, no incumplimiento. | Administración |
| R05 · SafetyPay | P+A+I | Bolsa S/300 al 80% entre ATC y jefe comercial elegibles, como legacy; no S/300 por persona. Jefe: S/200 personal al 100% sin descuido confirmado; reporte pendiente retiene revisión. | Sistema / Administración |
| R06 · Liderazgo | P+I | S/30 por subordinado que conserva puntualidad y disciplina. Seguimiento diario provisional; cada incumplimiento confirmado excluye a esa persona, no elimina el importe de los demás. Cierre mensual automático. | Sistema |
| R07 · Puntualidad e incidencias | P+I | Horario vigente y tolerancia 5 minutos donde aplica; fuera de tolerancia, cobrar minutos desde inicio. Primer hecho pierde bono; uniforme/indisciplina posteriores requieren confirmación. Virtual sin tarifa por minuto. | Jefatura / Administración |
| R08 · Colaborador del Mes | P+I | Dos premios independientes S/100: atenciones Pancake y calificaciones 4/5 con presencialidad. Solo conserva-bono mensual; empate exacto divide la bolsa de su criterio. Falta de fuente mantiene revisión. | Administración |
| R09 · Nuevo cliente y siete días | P+A+I | Documento único validado contra historia. Primera operación pagada dentro de 168 horas habilita una comisión; Pago Deuda exige comisión cobrada/paso 4. Sin operación al vencer: No Cumple. | Sistema |
| R10 · Calificaciones y presencial | P+A+I | QR identifica al asesor; DNI vincula operaciones elegibles. S/2: 4/5 estrellas y Efectivización general 1/2% o Pago Deuda finalizado. S/0.30 reconoce registro presencial verificable, sin duplicarlo al mismo beneficiario. | Jefatura / Administración |
| R11 · Referidos, llamadas y tarjetas | P+A+I | Referido: 0.40% del monto pagado a tarifa 1%, por operación atribuida. Llamada: entrante contestada comprobable. Tarjeta: detección documentada y operación vinculada; una aprobación y premio por evento. | Revisor Independiente |
| R12 · Incidencias y hallazgos | P+I | Reporte + evidencia + revisión independiente. Sin descuento por denuncia pendiente; sin autoaprobación. Un caso puede tener responsable, jefe y detector distintos solo si cada regla del PDF lo permite. | Jefatura / Administración |
| R13 · Porcentajes y errores críticos | P+I | Cuadro: 30/60/90% por 1/2/3+ errores confirmados, como ajuste mensual único. Error crítico: propuesta 100% de comisión individual de operación afectada, mínimo S/40; nunca capital del cliente o sueldo base. | Gerencia |
| R14 · Innovación | P+I | S/50 por idea distinta aprobada e implementada. Jefe: meta personal + innovación &lt;= S/400 al mes; liderazgo/bolsa compartida fuera de ese tope. Sin doble pago de la misma idea. | Gerencia |
| R15 · TikTok y duplicados | P+A+I | Canal TikTok en Todos los Registros, con evidencia al alta. Paga según aporte documentado ATC/jefe/Pagos/Marketing y tarifa PDF; general y LIVE son alternativas para una misma captación del mismo beneficiario. | Sistema / Revisor |
| R16 · Marketing | P+I | Video: los tres umbrales del PDF dentro del mes. Recuperación: &gt;60 días sin operar, campaña previa y pago atribuible; una comisión por reactivación, no por cada operación posterior. | Administración |
| R17 · Cierre Diario de Pagos | P+I | Presentar por cartera/responsable/día. Propuesta de plazo: fin de turno +30 min; voucher &lt;=30 min tras pago. Incumplimientos se revisan, no se cargan por cronómetro. Cuadre Perfecto es bono mensual único. | Pagos / Facturación |
| R18 · Liquidación y archivo | A+I | Solo Administración liquida/paga/cierra. Guardar snapshot inmutable y archivo consultable al cerrar; corregir después mediante ajuste trazable. Historial incluye a Admin; sin borrar registros fuente. | Administración |
| R19 · Antifraude | P+I | Fraude confirmado por Gerencia aplica regla del PDF sobre comisiones del mes; no por alerta automática. Un 100% reemplaza otros porcentajes sobre la misma base para evitar doble descuento. | Gerencia |
| R20 · Validación posterior | I | Estas son decisiones de diseño, no pruebas del legacy. Probar permisos, límites de siete días, cierre de Pago Deuda, reversas, empates y revisiones. Datos ausentes quedan En Revisión, no se inventan. | Equipo de Implementación |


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

Reutilizar React 19, Vite 8, Tailwind v4, React Router v7, Supabase, Untitled UI, motion/react y Recharts existentes. Rutas actuales en [src/main.tsx](../../../src/main.tsx); catálogo/nav en [src/features/compensaciones/shared/compensaciones-navigation.ts](../../../src/features/compensaciones/shared/compensaciones-navigation.ts). Separar nombres de menú de rutas técnicas; alias conservan enlaces previos sin duplicar opción. Mantener servicios/features por módulo y extraer componentes solo ante repetición real.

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
- [ ] No autoaprobación; mutaciones simultáneas/reintentos no duplican ni sobrescriben estado más reciente.
- [ ] Periodo Lima, inicio/fin y límite exacto de 168h verificados; limpiar/filtros/paginación coherentes.
- [ ] Sin consulta global por cada fila ni spinner silencioso; cargar/error/reintentar/vacío/dato incompleto diferenciados.
- [ ] Comparación visual 1920/1440, laptops 1207/1013/862 y móviles 390/360, temas claro/oscuro, teclado y reduced motion.
- [ ] Misma cabecera/cuerpo de panel, tamaños, pills, iconos y títulos que Atenciones; DNI sin color, nombre legible y fechas sin coma.
- [ ] Datos existentes preservados; alias probados; diferencias de reglas migradas prospectivamente con trazabilidad.
- [ ] Pruebas de dominio proporcionales al cambio; no tests que solo comprueban una clase CSS. npm test y npm run build cuando se implemente código, además de pruebas SQL e integración en ambiente de prueba.
- [ ] Resultado funcional validado con datos ficticios identificados y fuentes auténticas anonimizadas cuando corresponda; ningún dummy se convierte en dato laboral real.
- [ ] Evidencia de lo ejecutado separada de supuestos y pruebas aún pendientes; publicación en producción requiere su propio alcance/autorización.

Volver al [índice](../README.md) y a la [secuencia](../24-secuencia-y-validacion.md).
