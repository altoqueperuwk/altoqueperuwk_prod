# Prompt — Completar la Lectura para Refinar Compensaciones

Copia el siguiente texto en el chat del agente que ya inició la revisión general. Este prompt acota la continuación a Compensaciones y sus dependencias reales.

---

Continúa en `D:\empresa\altoqueperuwk_prod`. Vamos a completar la refactorización y el refinamiento de **Compensaciones**, pero primero debes cerrar las brechas de lectura. **Esta fase es de análisis: todavía no hagas cambios ni ejecutes SQL o pruebas.**

## 1. Punto de partida: tu lectura aún es incompleta

Toma como referencia el siguiente estado que reportaste. No repitas lo ya comprendido sin necesidad, pero tampoco presentes una lectura parcial como completa:

| Bloque | Estado previo reportado | Cómo continuar |
| --- | --- | --- |
| Entradas, mapa e índice SQL | Guías clave completas; índice hasta línea 256 de 797 | Completar las secciones de Compensaciones y resolver las dependencias externas. Las líneas pueden cambiar: usa encabezados y nombres de funciones. |
| Operaciones y cajas: SQL03/04/05/10/11/12 | Núcleo monetario parcial | Leer lo que Compensaciones consume o necesita para atribución, validez, reversión y conciliación. No completar todos los módulos bancarios por rutina. |
| Importación, KPI y métricas | Lectura parcial | Completar los contratos que alimentan resultados y controles de Compensaciones. |
| Reportes SQL13/14/15 | SQL14 completo; otros parciales | Seguir únicamente dependencias compartidas con Compensaciones; no asumir que métricas comerciales y laborales son equivalentes. |
| Cierre y conciliación | Casi completo | Resolver la relación con cierre de caja, `f_get_tb_caja_operativa_cierre` y gestión de cajas si los contratos laborales las requieren. |
| SQL de Compensaciones | Lectura sustancial de 4 de aproximadamente 102 archivos | Cubrir modelo, contratos actuales y evoluciones necesarias; identificar explícitamente qué archivos siguen sin leer. |
| Frontend | Servicios/hooks parciales; páginas casi sin leer | Leer páginas, formularios, tablas, fichas y acciones por rol, además de sus servicios. |
| Pruebas | Contadas, no leídas ni ejecutadas | Leer las suites relevantes por contrato y explicar cobertura y vacíos; no ejecutarlas en esta fase. |
| Avances y ejecuciones | Solo resúmenes del dossier | Consultar informes concretos que sustenten instalaciones, verificaciones y límites importantes. |
| Dossier04/05/06, fuentes por rol y PDF | Sin leer | Completar el cruce económico, funcional y técnico. |

Estas cantidades y líneas son referencias del corte anterior, no una certificación del árbol actual. Si no conservas el registro de qué archivos leíste, declara esa incertidumbre y reconstruye la cobertura necesaria.

## 2. Alcance y condiciones

- Respeta `AGENTS.md`. Trabaja sin agentes adicionales y conserva los cambios locales existentes.
- No crees ni edites archivos, tampoco documentación, temporales, inventarios o configuración. Mantén el registro de lectura y el diagnóstico en el chat.
- No ejecutes SQL, RPC, migraciones, instaladores, limpiezas, pruebas, compilaciones, generadores ni comandos que escriban resultados. No instales dependencias, levantes servicios ni hagas commits.
- No conectes a bases, busques credenciales o leas secretos. No necesitas una sesión de navegador para esta lectura. En futuras pruebas yo realizaré el login del perfil requerido y te avisaré.
- No leas ni indexes `archivo-historico/` por defecto. No recuperes planes de rol, menús o checklists sustituidos para decidir lo que falta.
- Revisa los otros módulos **solo hasta resolver las dependencias de Compensaciones**. Este encargo sustituye la intención de completar indiscriminadamente toda la lectura general.

## 3. Primero: fuentes vigentes y reglas económicas

Retoma `refactorizacion_compensaciones/README.md` y `contexto-actual/README.md`. Reutiliza tu comprensión de01/02/08/09, comprobando sus decisiones vigentes si aparecen diferencias. Completa:

1. `contexto-actual/04-inventario-generado.md`: archivos, RPC, funciones y ubicaciones repetidas por área.
2. `contexto-actual/05-cobertura-pdf-legacy.md`: conceptos, reglas por cargo y brechas reales.
3. `contexto-actual/06-mapa-proyecto-generado.md`: dependencias transversales. Consulta `mapa-proyecto.json` mediante búsquedas acotadas cuando necesites resolver un consumidor o import.
4. `contexto-actual/fuentes/roles/`: ocho fuentes económicas con 135 filas y sus observaciones. Leerlas como fuente, no como permisos ni tareas pendientes.
5. Transcripciones PDF disponibles en `contexto-actual/fuentes/`: PDF12 como referencia económica y PDF9 como antecedente. Abrir páginas originales solo para discrepancias que la transcripción no resuelva.
6. La skill `compensaciones-ui` indicada en AGENTS.md o su copia portable y referencias: comprender los patrones aprobados sin modificar la skill.

Usa03 como diario fechado y07 para localizar informes. Las decisiones expresas posteriores y los cierres vigentes pueden sustituir propuestas anteriores. Identifica diferencias entre PDF, decisión del usuario e implementación; no inventes una regla para conciliarlas.

## 4. Backend propio: leer contratos completos y sus evoluciones

Usa `backend/backend_implementacion/00.indice_backend_implementacion.md` y el inventario04. Organiza la lectura en estos bloques, resolviendo nombres exactos en el índice:

| Bloque | Qué debes comprender |
| --- | --- |
| Modelo y configuración | Tablas y evoluciones de SQL17/18/19, cargos, conceptos, tarifas, vigencias, asignaciones, cuentas, períodos e historial. |
| Seguridad | Identidad, alcances propios/equipo/sede, permisos por usuario, revisión independiente y controles de servidor. |
| Asistencia | Marcaciones, importación, calendario, solicitudes/correcciones, tardanza, puntualidad y disciplina. |
| Captaciones y evidencias | Registro Nuevo, TikTok Live, Referidos, Llamadas, Atención Calificada/QR, Tarjetas e Innovación: fuente, atribución, plazos y revisión. |
| SafetyPay y Liderazgo | Actividad, meta, calidad/cuota diaria, seguimiento operativo y base económica confirmada; distinguir captura de aprobación. |
| Incidencias y Caza de Errores | Mal Flujo SafetyPay, Conversación al Aire y Error en Registro o Código; expediente, corrección, consecuencias, descargos y revisión. |
| Otros roles | Facturación, cargos de Pagos y Marketing: capturas, supervisión, fuentes y límites por cargo. |
| Finanzas y Administración | Cálculo, consolidación, liquidaciones, snapshots, cierres, pagos, revisión, reportes y delegados protegidos. |

Para cada RPC activa lee su firma y cuerpo completo: identidad, autorización, parámetros, estados, versión, idempotencia, auditoría, cálculo y efectos. Sigue los helpers llamados hasta entender el resultado, sin deducirlos únicamente por su nombre.

Las funciones base20–34 y sus evoluciones35–115 pueden coexistir o reemplazarse parcialmente. Revisa las declaraciones repetidas y sobrecargas; el mayor prefijo no demuestra la versión instalada. Presta atención a98 y sus delegados financieros,99–104 en captaciones/revisión/archivos,105–106 en colaboradores,107–108 en período/tardanza y109–115 en alcance y hallazgos. Si existen evoluciones posteriores, inclúyelas.

Para cada archivo SQL de Compensaciones inventariado registra una clasificación: **leído**, **contratos actuales leídos parcialmente**, **antecedente sustituido con reemplazo identificado** o **pendiente**. Clasificar como sustituido exige identificar sus reemplazos y comprobar que no conserva tablas, helpers, firmas o llamadas activas necesarias. No necesitas releer íntegramente un cuerpo idéntico ya contrastado, pero sí sus diferencias, ACL y dependencias.

No marques el backend como comprendido mientras queden contratos actuales sin leer. No ejecutes consultas DROP ni reinstales bases completas para averiguar versiones.

## 5. SQL esencial que complementa Compensaciones

Sigue referencias reales en SQL y consumidores frontend; usa este cuadro como entrada, no como autorización para recorrer todos los dominios:

| Dependencia | Fuentes iniciales | Qué resolver para Compensaciones |
| --- | --- | --- |
| Usuarios y permisos | SQL01 `01.core_catalogos_permisos.sql`, Auth, servicio de permisos y Edge administrativa correspondiente | Vínculo Auth–usuario–colaborador, usuarios elegibles, rol frente a cargo, permisos de destinos, equipo y alcance. |
| Clientes | SQL02 `02.core_clientes_servicios_empresas_reglas.sql` y sus evoluciones referenciadas | Identidad documental, existencia, fecha de alta, registrador, historial y atribución de Registro Nuevo/TikTok/Referidos. |
| Operación final | SQL03 `03.operacion_proceso_y_excel.sql`, SQL04 `04.pago_deuda.sql` y helpers llamados | Operación elegible, pago real, estado final, monto/comisión, tipo de servicio, gestor, plazos, reversa y anulación. |
| Cajas y fuentes monetarias | SQL05 `05.ruta_operacion_y_cajas.sql`; SQL10/11/12 cuando una fuente los requiera | Movimientos y cierre que sostienen la operación; distinguir solicitud, atención, transferencia, recaudación y resultado confirmado. |
| Métricas y reportes | Los dos archivos SQL13 y SQL14/15 cuando sean dependencia | Origen y alcance de indicadores/exportaciones compartidos; evitar doble conteo y confundir comisión comercial con laboral. |
| Reinicio de desarrollo | `07.limpieza_operaciones_global.sql` | Candado de desarrollo, registros laborales limpiados, clientes conservados/desvinculados y configuración/colaboradores preservados según contrato vigente. Solo lectura. |

Resuelve los nombres exactos de funciones externas que llaman los contratos laborales. Busca sus declaraciones en todo el SQL activo, aunque estén fuera de estos archivos. No termines esta parte con una lista genérica de prefijos: entrega la cadena concreta **flujo de Compensaciones → función externa → tablas/estados requeridos → consecuencia**.

Si una integración o condición del PDF todavía no tiene fuente real, identifícala como brecha. Un fixture, una simulación o una pantalla no demuestra integración bancaria, Pancake ni fuente productiva.

## 6. Frontend: completar las pantallas, no solo servicios

Recorre las áreas activas bajo `src/features/compensaciones/`, las rutas en `src/main.tsx`, Auth, menú, guardas y Centro de Trabajo. Sigue el mapa02/04 para localizar páginas y componentes exactos.

Para cada opción activa lee su captura, filtros, tabla, ficha/modal, acciones, servicio, tipos y RPC. Incluye las diferencias de consulta, registro, aprobación y administración por perfil, sin asumir que compartir componente concede los mismos permisos.

Comprende también las dependencias usadas fuera del módulo: panel QR en `src/features/atencion/mi-enlace-qr/`, clientes, permisos y componentes UI compartidos. Contrasta la implementación con la skill: registros inline, anchos por contenido, fechas, checkboxes con máximo dos por columna, botones, pills responsivos, tablas compactas y popups/fichas aprobados. Señala diferencias observadas en código; no afirmes verificación visual o responsive sin haberla realizado.

## 7. Pruebas e informes: leer evidencia pertinente

Lee pruebas unitarias, de servicios y de integración relacionadas con los contratos activos. Prioriza autorización y alcance, atribución de clientes/operaciones, plazos/reversas, versiones/idempotencia, cálculo, cierres, hallazgos y consecuencias independientes.

Desde07 lee los avances que respaldan el estado actual de cada bloque. Para hallazgos/Jefatura incluye los informes recientes de registro, fixtures visibles y seguimiento/expedientes. Consulta resultados concretos solo cuando hagan falta para confirmar entorno, fecha, éxito, rollback o instalación; evita exponer datos personales.

Explica qué cubren las pruebas leídas y qué falta. No presentes «193 pruebas contadas» como193 pruebas comprendidas, ni resultados históricos como pruebas ejecutadas por ti. No borres ni modifiques fixtures persistentes solicitados por el usuario.

## 8. Control de avance y resultado esperado

Trabaja por bloques y mantén en el chat un registro compacto de archivos/rangos leídos, RPC resueltas y pendientes. Una búsqueda, un inventario, un encabezado o una salida truncada no equivalen a leer un contrato. Si el contexto se compacta, conserva este registro y continúa sin reiniciar.

Al terminar, entrega:

1. Un resumen sencillo de cómo funciona hoy Compensaciones y cómo se conecta con Clientes, Usuarios y Operaciones.
2. Un cuadro por módulo/rol: **opción → comportamiento actual → frontend/RPC/SQL → regla PDF/decisión vigente → brecha de refinamiento o negocio**.
3. El cuadro de dependencias externas con funciones concretas, no solo nombres de archivos.
4. Cobertura de lectura del SQL, frontend, fuentes económicas, pruebas e informes. Enumera lo aún pendiente; no ocultes una lectura incompleta.
5. Una propuesta priorizada para continuar la refactorización: qué está cerrado y debe preservarse, qué necesita ajuste visual, qué requiere backend y qué exige definición o aceptación. No conviertas una instalación sin verificar en una tarea de reimplementar.

Distingue **implementado local**, **probado según informe fechado**, **instalado según informe fechado**, **pendiente** y **no verificado**. La lectura del repositorio no certifica la base remota ni producción.

Cierra confirmando que no cambiaste archivos ni ejecutaste SQL o pruebas. Espera mi instrucción antes de iniciar la implementación.
