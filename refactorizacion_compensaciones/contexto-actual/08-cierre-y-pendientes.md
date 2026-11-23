# Cierre de Avances y Pendientes Vigentes

Organización documental posterior del12/11: 769 archivos de antecedentes/prototipos/conversaciones, output/outputs y capturas/preview fueron reubicados bajo archivo-historico, con manifiesto y SHA256 verificados. No explorar el archivo por defecto. Se conservan rutas activas de contexto/fuentes, pruebas, migraciones, fixtures, planes por rol y ejecuciones consumidoras. Referencias de scripts/documentos actualizadas; el mapa excluye el archivo. No se ejecutó SQL ni se modificaron reglas operativas por este traslado.

Corte: 12/11/2026, America/Lima. Este documento consolida decisiones vigentes. La entrega SQL115 incluye instalación y pruebas reales de desarrollo del 12/11, documentadas al final. Las demás cifras conservan la fecha y alcance de su informe; no se consideran reejecutadas por actualizar este dossier.

## Qué significa cerrado

- **Decisión cerrada:** el usuario definió el comportamiento; no debe volver a preguntarse salvo contradicción nueva.
- **Implementado local:** existe en los archivos actuales; requiere confirmar instalación si interviene SQL.
- **Instalado en desarrollo según informe:** existe avance/resultado fechado que lo acredita. No prueba el estado remoto de hoy.
- **Aceptado/producción:** exige evidencia independiente de ese entorno y flujo. Este dossier no declara Compensaciones completo en producción.

## Avance por rol

| Rol / área | Implementación y evidencia existente | Qué permanece abierto |
| --- | --- | --- |
| ATC | Tres bloques con SQL80/81 en desarrollo según avances del 02/11. Captación, TikTok, QR, Referidos, Llamadas, Tarjetas, Innovación, Dashboard/Asistencia. Refinamiento UI posterior del 06–08/11 y SQL99–108 según área. | Fuente real Pancake, adjudicación real, aceptación final de recorridos y producción. Las verificaciones visuales posteriores cubren pantallas específicas; no sustituyen toda la matriz de roles/temas/anchos. |
| Jefe de Sede | SQL82–85/109–115 en desarrollo según informes. Tres capturas directas; calidad/cuota diaria auditada en SafetyPay, corrección y expediente; Dashboard con Liderazgo y Mis Observaciones y Consecuencias. SQL115: siete grupos de integración, corrección/aprobación/descargo/rechazo y privacidad; DOM de Jefatura. | Fuente Pancake real, margen/candado económico mensual de calidad, aceptación integral hasta liquidación/cierre y producción. El equipo diario de Liderazgo no sustituye la base confirmada del mes anterior. |
| Facturación | Tres bloques SQL86/87 en desarrollo; auditoría tipada, fuentes/versiones, revisión e importes por cronología. Informe del bloque 3 conserva pruebas y cadena financiera revertida. | Aceptación visual/por responsables, fuente Pancake, precisiones de negocio del plan que no hayan sido cerradas posteriormente, producción. |
| Pagos (cuatro cargos) | SQL88–90 instalados en desarrollo según avances del 03/11. Carteras/gestor, detecciones antes del pago, cierres/vouchers, conciliación y cronología. | Aceptación específica de cada cargo, conciliaciones auténticas y fuentes externas. DOM con Operador de Alta Demanda no certifica Jefe Superior, Cartera Media ni Virtual. |
| Marketing | SQL91–93 en desarrollo según informes del 03/11. Campañas, Viral, Recuperación, Alerta Temprana y consecuencias; cadena financiera con fixtures revertidos. | API/fuente auténtica de redes y Pancake; expedientes históricos incompletos siguen En Revisión; producción. |
| Administración | Cinco bloques SQL94–98 instalados en desarrollo según informes del 03–04/11. Revisión independiente y versionada, personal/reglas, bonos/incidencias, Sueldos/Cierre. | Aceptación de responsables, revisor suplente autorizado, despliegue y validación productiva. No hubo pagos/cierres económicos reales para demostrar las pantallas. |
| Base común | Configuración/vigencia, asistencia, importación, colaboradores, cuentas, snapshots, permisos, exportación y reportes. SQL105/106 para edición/KPI, SQL107 para período automático, SQL108 para tardanza personal; instalaciones documentadas por área. | No dar por reejecutados todos los contratos tras los últimos parches. Revisar definición/ACL vigente al cambiar una función repetida. |

Informes por rol y evidencia: [índice 07](07-fuentes-y-evidencias-generado.md), [planes por rol](../../archivo-historico/compensaciones/plan-implementacion-20261031/roles/README.md). Conceptos y montos fuente: [matriz 05](05-cobertura-pdf-legacy.md).

## Decisiones funcionales cerradas que el siguiente agente debe preservar

1. Los conceptos, tarifas y requisitos provienen de configuración vigente del servidor; registrar, cumplir condiciones, aprobar y pagar son pasos distintos.
2. Registro Nuevo/TikTok mantienen conceptos y decisiones independientes; Referido depende de efectivización elegible al 1%, cliente/banco/monto/plazo y ambigüedad protegida. Pago Deuda exige la etapa final válida cuando el concepto lo admite.
3. Jefatura supervisa equipo autorizado por sede y vigencia. Sus propias penalidades se consultan en Dashboard/Resumen; Administración las gestiona. Ser beneficiario del PDF no concede captura ni aprobación.
4. Un hallazgo puede generar penalidad ATC, comisión de Jefatura y penalidad propia de Jefatura. Administración resuelve **por consecuencia**; comisión y penalidad pueden coexistir. No hay regla automática de correspondencia entre cualquier error ATC y cualquier penalidad Jefe: se selecciona el concepto aplicable con fundamento.
5. Las tres opciones de Caza de Errores son rutas independientes con KPI, captura inline, filtros mensuales y listado al estilo Referidos. La entrada anterior Auditoría Activa del Equipo se retiró de Jefatura el 12/11.
6. Fecha va al final de los campos antes de acciones; reportante Jefe implícito. DNI valida cliente existente; selector se llama Colaborador. Notas permanece; Evidencia se retiró de estas tres capturas por decisión expresa.
7. Período actual automático por America/Lima: creación del mes faltante abierto, sin reabrir históricos ni ejecutar cálculo, aprobación, pago o cierre.
8. Reinicio global solo desarrollo: operaciones/cajas y datos operativos de Compensaciones; conservar colaboradores/configuración/clientes. Desvincular usuario registrador de clientes asociados a colaboradores para vaciar Registro Nuevo; conservar historial. Revisar triggers que regeneran invalidaciones. No ejecutar el reset al retomar documentación.

## UI cerrada en las entregas recientes

- Título sin subtítulo; KPI/paneles en dos capas, tabla compacta, filas por ancho real y acciones al extremo derecho. Documento y Fecha tienen ancho protegido. Pills largos se envuelven en su columna.
- Captura frecuente inline, una superficie sin subdivisiones redundantes. Botones junto a campos con igual altura. Guardar/Limpiar/Actualizar primarios; Cancelar secundario, iconos Untitled UI.
- Popup de edición con cabecera/pie separados, título compacto sin icono decorativo, X/Escape, scroll del cuerpo y bloqueo durante guardado.
- Colaboradores: nombre de tabla de dos palabras sin username; color estable por cargo/sede. Alta visible con usuarios sin ficha; DNI implícito en alta. Importes visibles y vigentes. Usuario del sistema inmutable al editar.
- Cuentas: botón Agregar y cuenta principal bloqueada; popup captura arriba y mini DataTable abajo con edición inline. Borrador hasta guardar ficha, baja lógica y confirmación al quitar cuenta existente.
- Ficha final: cuatro columnas de etiquetas/valores, Badge de estado, cuentas Banco/Tipo/Nro., sin CCI. Esta decisión sustituye la ficha con inputs deshabilitados o pestañas de consulta.
- QR: enlace truncado con copiar/renovar, iconos de ver/copiar/descargar, popup al pulsar QR u ojo, borde blanco fino y esquinas redondeadas. Paneles de distribución/QR con altura simétrica. Avisos de acciones mediante toast.
- Caza de Errores: checkboxes integrados como controles en el formulario, con máximo de dos apilados por columna, sin borde/panel ni encabezado Concepto/Observación. Error Registro usa tres checkbox exclusivos («Error de datos», «Error Registro Manual», «Error de Códigos») y dropdown del dato específico errado. Conversación usa checkbox exclusivos «Abandono de chat»/«Proceso al aire» y observaciones. SafetyPay ofrece solo «Monto vacío/erróneo»/«Código vacío». Manual y Código comparten ATC_ERROR_REGISTRO, distinguiéndose en el motivo. Ver código actual, no reconstruir opciones desde una captura antigua.

Fuente portable de UI: [snapshot de la skill](fuentes/compensaciones-ui/SKILL.md). La skill instalada está en `C:/Users/Lenovo/.codex/skills/compensaciones-ui/`; si falta en otro equipo, usar la copia y sus referencias.

## Entrega previa: Evidencia retirada de las tres capturas

Frontend: `incidencias/caza-errores-form.tsx` eliminó input, estado y bloqueo HTTPS; envía evidencia vacía. `incidencias.service.ts` conserva el contrato y serializa `[]`. Notas y selección de observaciones describen el hallazgo; no se agregó una obligatoriedad nueva a Notas.

Backend: [SQL112](../../backend/backend_implementacion/112.compensaciones_caza_errores_sin_evidencia.sql), **instalado solo en desarrollo el 12/11 junto con SQL113**. Contiene cinco funciones: helper privado de flujo/vínculos, alta Caza de Errores, envío genérico, resolución genérica y contexto de revisión administrativa. La excepción a evidencia queda limitada al flujo nuevo y sus consecuencias enlazadas; no retira requisitos de otras incidencias. No altera tablas ni borra adjuntos históricos. Su consulta DROP final es informativa.

`npm run build` terminó correctamente tras la retirada de Evidencia, con la advertencia conocida de bundles grandes. No se ejecutaron pruebas SQL/DOM de este cambio ni se certificó el envío sin adjuntos contra una base remota. La instalación posterior de SQL112/113 ya permite el nuevo contrato en desarrollo; falta verificar integralmente alta/envío/revisión y consolidación por consecuencia.

## Pendientes priorizados y condición de cierre

| Prioridad | Trabajo | Condición para cerrarlo |
| --- | --- | --- |
| 1 | Aceptación económica integral por consecuencia | SQL115 probó corrección, comisión aprobada, penalidad propia/descargo/rechazo independientes y privacidad con rollback. Pendientes combinaciones históricas, fuentes/adjuntos anteriores y consolidación hasta liquidación/cierre. |
| 1 | Validación integrada Caza de Errores | Jefe de misma/otra sede, permiso por ruta, ATC afectado, Administración independiente, duplicado/reintento, período bloqueado, descargo y consecuencias resueltas por separado. |
| 1 | Consolidación económica de consecuencias | Dashboard de ATC y Jefe muestra pendiente/aprobado/rechazado; penalidad/comisión acumulables se calculan una vez, sin doble fuente, reversa o mutación de snapshot consolidado. |
| 2 | Confirmar brechas PDF por cargo | Revisar fuente/cálculo de antifraude 100%, base/escalones de cuadros de comisiones, virtualidad y requisitos específicos sin asumir que una tarifa de PDF está instalada. |
| 2 | Pancake / cuotas / adjudicación | Fuente auténtica confirmada; ingestión/atribución auditable; cuotas/margen/calidad y Colaborador del Mes validados con negocio. Preparación e importación manual no son integración real. |
| 2 | UX de descargos desde Dashboard | Definición y aceptación de visualización posterior pedida por usuario; conservar capacidades actuales del servidor. |
| 2 | Aceptación de UI por rol | Anchos móvil/tablet/laptop/amplio, teclado, ambos temas y datos representativos autorizados; dejar evidencia de qué ruta/estado se revisó. |
| 3 | Producción | Plan independiente de preflight, migraciones/ACL, respaldo, aceptación y despliegue. Ningún cierre de desarrollo equivale a autorización productiva. |

## Trabajo documental de este corte

Se regeneraron inventarios y se agregó mapa completo del proyecto, cruce de 135 filas/40 conceptos, fuentes portables, índice de documentos/resultados y guía de traspaso. No se cambió código de negocio, SQL ni datos durante esta actualización. Los hashes del mapa identifican los archivos locales actuales, incluidos modificados y sin seguimiento; no equivalen al hash instalado en un informe anterior.

## Verificación documental del 12/11

Inventario total: 1.341 archivos (838 en src, 280 en backend y el resto recursos públicos/configuración/Edge/scripts), con 217 archivos identificados como pruebas/fixtures, 510 nombres RPC literales de consumidores y 626 nombres de función SQL. Estos son recuentos estáticos, no suites ejecutadas ni funciones instaladas. Verificador: 3.864 enlaces comprobados, seis copias fuente con SHA256 y cruce de 135 filas/40 conceptos; cero errores. Se conservó reporte local en verificacion-dossier.json. No se ejecutó npm build ni regresión funcional en este corte exclusivamente documental.

## Último refinamiento UI del 12/11

Selección de conceptos y textos abreviados corregidos según la matriz UI anterior. Máximo dos checkbox apilados por columna. Seis pruebas nuevas dirigidas cubren las dos opciones SafetyPay, selección exclusiva de Conversación, limpieza de observaciones y envío de las tres variantes de Error Registro con su penalidad/motivo correctos. Las seis pasaron; compilación correcta. No se realizó revisión DOM ni se instaló SQL.

## 12/11 — Rutas directas y retiro del acceso anterior

Se retira Auditoría Activa del Equipo de Jefatura (menú, Centro y acceso directo); otros roles conservan Auditoría de Pagos. Nuevos nombres/rutas: Mal Flujo SafetyPay → /compensaciones/mal-flujo-safetypay; Conversación al Aire → /compensaciones/conversacion-al-aire; Error en Registro o Código → /compensaciones/error-registro-codigo. Se actualizan títulos/breadcrumb y se redirigen los tres enlaces antiguos solo si existe permiso de destino. Centro de Trabajo: 13 opciones en el usuario Jefe verificado.

SQL112 y SQL113 instalados exclusivamente en desarrollo con scripts/hallazgos-rutas-development.cjs --apply, después de prueba con ROLLBACK. SQL113 conserva IDs/asignaciones de las tres entradas, inactiva el permiso antiguo solo de jefes ordinarios y adapta el contexto compartido a un acceso específico activo. El helper sin evidencia reconoce referencias históricas y nuevas sin reescribir eventos. Sin cambios de tablas ni tarifas. [Resultado de instalación](../ejecuciones/hallazgos-rutas-directas-2026-11-12T12-57-06-625Z/resultado.json).

Ocho grupos de comprobaciones: versiones base conocidas, rutas, IDs/asignaciones, retiro limitado, otros perfiles, política exacta, navegación/catálogo autenticados y reaplicación idempotente. Se comprobó una cuenta Jefe con permisos vigentes. No se crearon hallazgos ni se probó resolución económica integral. 78 pruebas frontend dirigidas y build aprobados; DOM de las tres rutas, menú y Centro con sesión Jefe. Captura: tmp/hallazgos-menu-rutas-20261112.png.

## 12/11 — Observaciones siempre visibles en Conversación al Aire

Los dos tipos y las cinco observaciones se muestran desde el inicio, sin inserciones condicionales al marcar Abandono de chat/Proceso al aire. Una observación elige automáticamente su tipo y limpia observaciones incompatibles. Máximo dos checkbox por columna, con wrap de columnas. DOM comprobado en navegador local: siete checkbox antes/después, formulario de 136 px de alto en ambos estados; selección automática y Cancelar sin persistir. Captura: tmp/conversacion-observaciones-visibles-20261112.png. Ocho pruebas dirigidas aprobadas y build correcto. Skill instalada/copia portable actualizadas. Sin SQL ni datos económicos nuevos.

## 12/11 — Registro real probado en las tres opciones; SQL114

Prueba por RPC con contexto de Jefe real y rol authenticated, ATC vigente de su sede y cliente existente. Se detectó que crear la comisión intentaba insertar decision=BORRADOR en un historial que solo admite decisiones de revisión. SQL114 elimina ese paso inválido: el borrador conserva su estado y el historial comienza al enviar. También permite reintentar un envío propio PENDIENTE y agrega historial de comisión solo en su transición desde BORRADOR, con bloqueo período→evento.

SQL114 instalado solo en desarrollo mediante scripts/hallazgos-registro-development.cjs --apply-fix, tras pruebas temporales con ROLLBACK y conservando ACL; cuerpos de las dos funciones verificados después del COMMIT. No se cambió ninguna restricción de tabla, tarifa ni permiso.

Resultado final sin parche temporal: 10 grupos de integración aprobados; seis capturas (SafetyPay, abandono, proceso al aire, datos, registro manual, códigos), alta/consulta/envío sin adjuntos, comisión única pendiente y autor correcto. Bloqueos por concepto/ruta, DNI, responsable propio, permiso individual y rol ATC; reenvío sin duplicar historial. [Ejecución final](../../archivo-historico/compensaciones/ejecuciones/hallazgos-registro-2026-11-12T13-16-39-944Z/resultado.json). [Instalación](../../archivo-historico/compensaciones/ejecuciones/hallazgos-registro-2026-11-12T13-15-42-611Z/resultado.json).

46 pruebas frontend dirigidas en formularios/servicio/política y build aprobados. Pruebas de formularios/servicio con mocks; integración registra por RPC real, sin envío de formularios por navegador en esta entrega. Todas las filas de prueba se revirtieron; cero eventos de prueba restantes. Las secuencias PostgreSQL pueden avanzar pese al rollback. Aprobación/rechazo, descargos y consolidación económica por consecuencia siguen fuera de esta validación de registro.

## 12/11 — Pruebas persistentes para revisar con Ivonne

Por petición expresa posterior a las pruebas con rollback, se dejaron seis hallazgos de PRUEBA contra atc_ivonne: SafetyPay (1), Conversación (2), Registro (3), con su Jefe de Lince como reportante. Claves QA_IVONNE_HALLAZGOS_20261112: y títulos PRUEBA UI; motivos aclaran que no son faltas reales. Todos PENDIENTE, sin descuentos aprobados; seis comisiones vinculadas del Jefe también pendientes. Cliente sintético CLIENTE PRUEBA HALLAZGOS IVONNE sin usuario registrador, sin operación ni atribución de Registro Nuevo.

Script scripts/hallazgos-ivonne-development.cjs: identidad estricta de desarrollo, permisos/equipo reales, claves estables para evitar duplicación; sin flag revierte, --create conserva por solicitud del usuario. [Resultado persistente](../ejecuciones/hallazgos-ivonne-visibles-2026-11-12T13-26-18-762Z/resultado.json). Raíces: 97, 99, 101, 103, 105 y 107. No borrar ni anular automáticamente estos fixtures: el usuario los conservará para revisar el flujo.

El usuario inició sesión personalmente con Ivonne. DOM verificado: Dashboard con 6 pendientes en revisión y detalle con PRUEBA UI · Error Registro Manual / Error de Códigos. Las cinco familias muestran 1/1/2/1/1 pendientes; manual/código comparten familia económica pero mantienen dos registros. El aviso Datos Incompletos procede de decisiones monetarias pendientes; no se aprobaron casos para ocultarlo. Capturas locales tmp/ivonne-hallazgos-pendientes-20261112.png y tmp/ivonne-detalle-errores-prueba-20261112.png. Sesión dejada en Dashboard de Ivonne.

Preferencia permanente guardada en AGENTS.md: al cambiar usuario para pruebas, pedir al usuario que inicie sesión y esperar su aviso; no pedir contraseñas ni buscar credenciales. Esta entrega no cambia SQL, reglas económicas ni permisos.


## 12/11 — Seguimiento y Expedientes de Jefatura (SQL115)

Implementado e instalado en desarrollo: control diario de calidad/cuota auditado; corrección por autor; comisión condicionada a corrección previa a escalar; expediente con consecuencias económicas propias; Dashboard de Jefatura con tabla de observaciones/descargos y detalle de Liderazgo incluso sin importe generado. Rechazados siguen consultables. No hay nuevos accesos de menú.

Siete grupos de integración nuevos y diez de regresión con rollback;102 pruebas frontend en11 archivos y build correctos. DOM con Jefatura y popups en laptop/tablet, sin guardar hechos reales. [avance SQL115](../avances/jefatura-seguimiento-expedientes-20261112.md) conserva el mapa, contratos, resultado de instalación y límites.

La brecha1 del análisis PDF queda cubierta como captura/consulta manual auditada; no se cierra fuente auténtica Pancake, margen ni candado económico mensual completo. Las brechas2–5 tienen implementación/UI y pruebas dirigidas; falta aceptación integral de casos históricos/liquidación/cierre y producción. El equipo diario de Liderazgo no cambia el contrato económico del mes anterior ni su equipo confirmado. No tratar la falta de ATC del mes fuente anterior como ausencia de equipo actual.
