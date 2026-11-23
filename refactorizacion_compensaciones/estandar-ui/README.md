# Estándar UI de Compensaciones — paquete de prompts

Creado: 16/11/2026. Origen: piloto en `/compensaciones/atenciones` (Registro Nuevo). Esta carpeta lleva ese piloto al resto de rutas y roles de Compensaciones, con un estándar único de avisos, estados, tablas, filtros, modales e identidad.

## Cómo usarla

1. Dar al agente **primero** [00-contexto-maestro.md](00-contexto-maestro.md). Contiene todo lo decidido y los errores ya cometidos; los demás prompts lo dan por leído.
2. Ejecutar los prompts **en orden**. Cada uno es autónomo, pero los 01 a 05 construyen piezas compartidas y el 06 las aplica ruta por ruta.
3. Cerrar cada prompt con [07-checklist-verificacion.md](07-checklist-verificacion.md).

| Orden | Archivo                                                      | Resultado                                                |
| ----- | ------------------------------------------------------------ | -------------------------------------------------------- |
| 0     | [00-contexto-maestro.md](00-contexto-maestro.md)             | Conocimiento común (obligatorio)                         |
| 1     | [01-avisos.md](01-avisos.md)                                 | Sistema de avisos único (`AlertProvider`, tipos, textos) |
| 2     | [02-estados-y-badges.md](02-estados-y-badges.md)             | Vocabulario global de estados y `StatusBadge`            |
| 3     | [03-tablas.md](03-tablas.md)                                 | `DataTable` y celdas estándar                            |
| 4     | [04-filtros-y-formularios.md](04-filtros-y-formularios.md)   | Filtros, selector de periodo, validación de formularios  |
| 5     | [05-modales-e-informacion.md](05-modales-e-informacion.md)   | Cabecera de popups y modal "Información de…"             |
| 6     | [06-aplicar-por-ruta.md](06-aplicar-por-ruta.md)             | Plantilla para migrar cada pantalla + orden sugerido     |
| 7     | [07-checklist-verificacion.md](07-checklist-verificacion.md) | Pruebas y revisión visual                                |
| 8     | [08-inventario-rutas.md](08-inventario-rutas.md)             | Lista completa de rutas de Compensaciones y su estado    |

## Seguimiento de ejecución

17/11/2026: pasos 01–05 implementados con verificación técnica y límites visuales documentados en [avisos](01-verificacion-avisos.md), [estados](02-verificacion-estados.md), [tablas](03-verificacion-tablas.md), [filtros/formularios](04-verificacion-filtros.md) y [modales](05-verificacion-modales.md). El usuario aprobó el [diccionario](02-propuesta-diccionario.md), conservar Válida/Liberada, usar scroll interno con cabecera fija y limitar la consulta de la interfaz a periodos mensuales. El paso 06 completó Referidos: identidad aprobada, interfaz verificada y SQL128 instalado solo en desarrollo tras confirmación explícita; ver [pruebas e instalación](06-referidos-verificacion.md). Llamadas tiene [frontend verificado y SQL129 instalado solo en desarrollo](06-llamadas-verificacion.md), tras confirmación explícita; conserva su paleta anterior. Tarjetas Erróneas tiene frontend comprobado con Atención al Cliente y SQL130 instalado solo en desarrollo, tras confirmación explícita y comprobación desde otra conexión (ver [verificación](06-tarjetas-verificacion.md)). TikTok Live reutiliza el piloto y tiene verificación de interfaz/pruebas documentada en [su cierre](06-tiktok-verificacion.md), sin SQL nuevo ni marca adicional. Colaborador del Mes está [homologado y verificado con Administración](06-colaborador-mes-verificacion.md), con estados aprobados y 608 pruebas correctas, sin cambios económicos ni SQL. Puntualidad y Disciplina tiene [interfaz verificada con Administración](06-puntualidad-verificacion.md), 550 pruebas correctas y tipos limpios, sin SQL nuevo. Sigue Incidencias del Equipo; se solicitó al usuario login con Jefe de Sede porque su pantalla es diferente a la administrativa. La revisión visual de cada ruta y perfil sigue pendiente; los bancos compartidos no equivalen a aceptación global. La coincidencia exacta por DNI de Referidos está activa en desarrollo mediante SQL128; nombres parciales, permisos y cálculos se conservaron.

> **Refactorización global para ATC y Jefe de Sede:** el plan de orquestación con agentes en paralelo está en [../orquestacion-atc-jefe/README.md](../orquestacion-atc-jefe/README.md).

## Reglas que valen para todos los prompts

- Solo base de datos **de desarrollo**, con herramientas `pg` en una carpeta temporal; nunca producción.
- **No hacer commit** hasta que el usuario lo pida.
- **No modificar nada bajo `/operaciones/*`** (rutas, páginas, servicios ni SQL de operaciones).
- El portal legacy `https://atkportal.app` es solo de consulta visual.
- Respuestas al usuario: cortas y directas, en español.
- El usuario aprueba el diseño viendo la pantalla. Ante una decisión visual nueva, mostrar opciones antes de aplicar.

## Ejecución por lotes: instrucción vigente del usuario

El usuario sustituyó el ritmo anterior por trabajo paralelo: Lote 1 Registros/Bonos, Lote 2 Control y Lote 3 Personal/General/Liquidaciones/Gestión. Escritores por carpetas sin solapamiento, reutilización del estándar existente, un informe de media página por ruta y revisión única por lote. Solo se consulta producto para estados/columnas nuevos; SQL realmente necesario se agrupa para una confirmación. Compensaciones y componentes se verifican juntos entre lotes. Incidencias del Equipo tiene frontend aplicado, 107 pruebas correctas y tipos limpios; SQL131 pasó 21 casos con ROLLBACK y sigue sin instalar, para revisar con el lote Control. La revisión visual de Control se pospuso al priorizar Lote 1.

Lote 1 cerrado: 5 entradas ✅; Abandono bloqueado visual por perfil Pagos y Mis Bonos por alias/restricción de URL (componentes homologados y probados). Global: 1784 correctas, 0 fallos, 14 omitidas.

Lote 2 cerrado en presentación: 9 vistas de Control homologadas y revisadas. Tres fallos del barrido se corrigieron y verificaron; Pagos se cerró con el Lote 3 y SafetyPay conserva una intermitencia conocida. SQL131 continúa preparado, sin instalar.

Lote 3 cerrado: Personal, General, Liquidaciones y Gestión de Bonos migrados y revisados en 1280 px, sin desborde. Pruebas dirigidas de los tres frentes: 485 correctas y 5 omitidas. Barrido global final: 1804 correctas, 0 fallos y 14 omitidas; tipos limpios. La ruta efectiva de Centro de Trabajo es `/compensaciones/resumen?vista=centro`.
