# Mapeo de la implementación actual

## 1. Resumen ejecutivo

La implementación no está incompleta desde el punto de vista estructural. Actualmente existen:

- 9 rutas frontend de Compensaciones.
- 25 archivos TSX y 22 archivos TS dentro del feature.
- 19 scripts SQL, del `17` al `35`.
- 57 declaraciones de tablas, incluyendo tablas históricas.
- 132 funciones SQL públicas y privadas.
- Flujos para colaboradores, asistencia, evidencias, incidencias, liquidación, pagos, cierres, ajustes y exportaciones.

La principal brecha es de traducción funcional y visual. La interfaz nueva presenta entidades técnicas —periodos, eventos, incidencias, planes, versiones y reglas— mientras el usuario legacy trabaja con tareas concretas —sueldos, calificaciones, llamadas, referidos, tarjetas, reportes de penalidad y cierre mensual—.

## 2. Navegación y arquitectura frontend

Las rutas están declaradas en `src/main.tsx`; `/compensaciones` redirige a `/compensaciones/resumen`. El menú se obtiene desde `tb_permiso_menu` y el script `35.compensaciones_navegacion.sql` registra las nueve opciones.

| Ruta | Implementación actual | Servicios/RPC principales | Lectura del diagnóstico |
|---|---|---|---|
| `/compensaciones/resumen` | KPI de total, pagado, saldo, liquidaciones pendientes, progreso e histórico de periodos | `f_get_tb_compensacion_periodo` | Funciona como tablero financiero. Falta la mezcla operativa del legacy: clientes nuevos, conversión, productividad, puntualidad, asistencia, metas, ranking y accesos a pendientes. |
| `/compensaciones/colaboradores` | `FilterBar`, tabla, alta/edición, drawer, asignaciones y cuentas de pago | RPC de colaborador, usuario elegible, cargo, jornada, plan, asignación y cuenta | Tiene buen soporte CRUD, pero la tabla no reproduce las tarjetas laborales conocidas por el usuario. Las acciones laborales y compensación quedan dispersas entre popup y drawer. |
| `/compensaciones/asistencia` | Importación Excel, última carga, solicitudes, KPI, filtros, tabla y correcciones | RPC de carga, validación, confirmación, jornada y solicitud | Es el módulo más cercano al legacy. Faltan pestañas Resumen/Historial, selección masiva, separación visual de estado de entrada/salida y encabezado de horario/tolerancia. |
| `/compensaciones/evidencias` | Bandeja genérica por categoría/tipo con popup único | RPC de tipo de evento, evento, envío, resolución, observación y anulación | El modelo es flexible, pero obliga al usuario a entender “tipos de evidencia”. Debe presentarse mediante pestañas y formularios familiares: Calificaciones, Llamadas, Referidos, Tarjetas y Otras evidencias. |
| `/compensaciones/incidencias` | KPI, bandejas Recibidos/Enviados/Historial/Todos, alta y detalle | RPC de catálogo, incidencia, envío, descargo, resolución, observación y anulación | La base coincide con Penalidades, pero Auditoría de pagos no tiene una vista propia equivalente al legacy y el formulario sigue siendo demasiado genérico. |
| `/compensaciones/liquidaciones` | Apertura de periodo, cálculo masivo, KPI, filtros, tabla y detalle con aprobación/pago | RPC de periodo, simulación, cálculo, aprobación, observación, rechazo, reapertura y pago | Técnicamente completo, pero no se reconoce como la pantalla “Sueldos”. Faltan días pagables, tardanzas, extras, comisiones y estados de sueldo/comisiones directamente en la tabla. |
| `/compensaciones/cierres` | Prevalidación, política de pago, bloqueos, cierre, historial y ajustes | RPC de prevalidación, cierre, reapertura, integridad y ajustes | Es más técnico que el legacy. Debe priorizar “Pendientes antes de cerrar”, “Resumen de dinero” y “Detalle congelable”, manteniendo la auditoría en segundo nivel. |
| `/compensaciones/configuracion` | Vista simple operativa y modo avanzado con 9 pestañas técnicas | RPC de planes, versiones, conceptos, cargos, jornadas, eventos, accesos, reglas, metas y penalidades | La vista simple es la dirección correcta. El modo avanzado debe permanecer restringido; la pantalla principal debe copiar la jerarquía de Administración legacy y ocultar conceptos internos. |
| `/compensaciones/reportes` | 6 tipos de reporte, filtros, resúmenes, tabla, PDF/XLSX/CSV e historial | RPC financiero, sedes, conceptos, asistencia, productividad, pagos y exportación | Tiene una base superior al legacy, pero su primer contacto es técnico. Debe iniciar como “General financiero” y “Por colaborador”, dejando los demás reportes como vistas complementarias. |

## 3. Flujo frontend actual

```text
Menú dinámico / permisos
  → página por entidad técnica
  → servicio Supabase
  → RPC específica
  → tabla genérica / modal
  → acción financiera o administrativa
```

El flujo objetivo debe cambiar a:

```text
Menú Compensaciones
  → tarea reconocible del legacy
  → vista familiar con KPI + formulario/bandeja
  → fachada de consulta específica para la pantalla
  → modelo técnico existente
  → trazabilidad, aprobación y liquidación
```

La diferencia es importante: no se elimina el modelo genérico; se agrega una capa de presentación y contratos orientados a tareas.

## 4. Backend implementado

| Bloque | Archivos | Responsabilidad actual |
|---|---|---|
| Modelo maestro | `17` | Cargos, jornadas, colaboradores, planes, versiones, conceptos, reglas, metas, asignaciones, cuentas, excepciones, accesos y penalidades; incluye semillas. |
| Asistencia y evidencias | `18` | Cargas, marcaciones, jornadas consolidadas, solicitudes, tipos/eventos, revisiones, referencias y referidos. |
| Liquidación y cierre | `19` | Periodos, liquidaciones, tramos, detalle, cierres, aprobaciones, pagos, ajustes y exportaciones. |
| Seguridad y personal | `20`–`21` | Contexto, permisos, colaboradores, asignaciones y cuentas de pago. |
| Matriz configurable | `22`–`23` | Planes, versiones, conceptos, reglas, metas, excepciones y penalidades. |
| Periodos y asistencia | `24`–`26` | Apertura de periodo, importación del huellero, consolidación y correcciones. |
| Evidencias y referidos | `27`–`28` | Ciclo de eventos y referidos. |
| Incidencias | `29` | Registro, referencias, descargo y resolución. |
| Cálculo y pagos | `30`–`31` | Simulación, cálculo, decisiones de liquidación, pago y reversa. |
| Cierres y ajustes | `32` | Prevalidación, snapshot, cierre, reapertura e integridad. |
| Reportes | `33` | Reportes consolidados y exportaciones. |
| Validación integral | `34` | Hallazgos y conciliación por periodo. |
| Navegación | `35` | Grupo y opciones del menú. |

## 5. Fortalezas que deben conservarse

- Referencia de colaborador hacia `tb_usuario` sin duplicar ni refactorizar la identidad existente.
- Vigencias de cargo, sede, jornada, sueldo y reglas.
- Históricos y snapshots.
- Prevención de autoaprobación.
- Estados explícitos para evidencia, incidencia, liquidación, pago y cierre.
- Idempotencia de importaciones y exportaciones.
- Separación entre cálculo, aprobación y pago.
- Reapertura y reversa auditables.
- Restricción de totales por alcance y permisos.

## 6. Inconsistencias contra el contrato cerrado

Estas diferencias se resolverán durante la refactorización; no abren una nueva consulta al cliente.

| Tema | Implementación actual | Contrato cerrado | Acción requerida |
|---|---|---|---|
| Asistente virtual | La semilla configura sueldo base S/1,500 | S/1,500 según ESQUEMA 12 | Conservar. El diagnóstico anterior usaba ESQUEMA 9, ya sustituido. |
| Prorrateo de sueldo | Reglas semilla usan `DIAS_CALENDARIO` | Días laborables programados del mes | Cambiar configuración y cálculo; cubrir feriados, descansos y tramos por vigencia. |
| Refrigerio part-time | Jornadas part-time guardan 60 minutos | Confirmación posterior del usuario: una hora siempre | Conservar en este bloque; descartar la modificación automática a cero de la inferencia anterior. Validar el impacto en el bloque monetario. |
| Cuotas de calidad de jefatura | Semilla ampliada contiene Norte/Sur 350/175 y Lince 300/150 | ESQUEMA 12 conserva esos valores, margen 10–15 | Conservar. No aplicar los umbrales antiguos de ESQUEMA 9. |
| Configuración técnica | Existen planes, versiones, reglas y JSON editables | El usuario debe ver parámetros simples | Mantener edición técnica solo en modo avanzado con permiso; nunca como entrada principal. |

## 7. Estado técnico de línea base

- `npm run build`: correcto.
- Advertencia de bundle: el JS principal supera 4 MB sin comprimir; conviene aplicar lazy loading por ruta durante el refactor.
- `npm test`: 44 pruebas correctas y 1 fallo ajeno a Compensaciones en `action-rules.test.ts` de Operaciones.
- Compensaciones solo tiene una prueba frontend específica, correspondiente al parser de asistencia Excel.
- Existen tres scripts de validación backend: modelo, integridad y preflight frontend.

Esta línea base debe registrarse antes de modificar código para distinguir regresiones del módulo de fallos preexistentes.
