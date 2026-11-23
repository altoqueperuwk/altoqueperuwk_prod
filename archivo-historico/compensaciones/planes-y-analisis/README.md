> **Corte vigente 12/11/2026:** [guía total de continuidad](contexto-actual/README.md) y [cierres/pendientes por rol](contexto-actual/08-cierre-y-pendientes.md). Los planes y estados que siguen son antecedentes fechados; no sustituyen las decisiones posteriores ni certifican producción.

> **Comenzar aquí — contexto vigente al 12/11/2026:** [guía para continuar en otro chat](contexto-actual/README.md). Incluye reglas, mapa de archivos y funciones, cambios recientes y pendientes. Los apartados siguientes conservan el historial; sus restricciones y estados antiguos pueden haber sido sustituidos.

> **Plan vigente de trabajo (02/11/2026):** [índice actualizado](plan-implementacion-20261031/README.md), [planes por rol](plan-implementacion-20261031/roles/README.md) y [menú + Centro de Trabajo](plan-implementacion-20261031/28-menu-y-accesos.md). Los bloques que siguen son antecedentes de evolución; no son el menú objetivo actual ni autorizan inferencias económicas sustituidas.

# Refactorización del módulo de Compensaciones

Plan UI del 06/11/2026: [homologación reutilizable de siete rutas, con Llamadas como referencia](74_plan_ui_reutilizable_siete_rutas.md). Aplicado en desarrollo: acciones directas de aprobación/rechazo y adjuntos mediante botón; [resultado y verificación](avances/ui-siete-rutas-20261106.md).

Entrega administrativa vigente, 04/11/2026: [cinco bloques implementados en desarrollo](plan-implementacion-20261031/roles/administracion-cinco-bloques.md), [avance de Sueldos y Cierre](avances/administracion-orquestacion-5-20261104.md) y [manual breve](manuales/administracion-sueldos-cierre.md). Aceptación funcional y producción pendientes; los documentos históricos siguientes conservan su fecha y alcance originales.

Fecha del diagnóstico: 2026-09-30  
Estado: refactorización backend iniciada en desarrollo; registro de migración por bloques  
Aplicación revisada: `http://localhost:5173/compensaciones/`

## Objetivo

Entrega actual: [CONFIG-SIMPLE-10 — carreras RPC y conciliación verificable](24_configuracion_simple_10.md). Carreras reales de 2/6 RPC probadas y fixtures retirados. Conciliación real pendiente por falta de muestra elegible en desarrollo; checklist de aceptación disponible.

Refactorizar la implementación actual sin descartar su modelo técnico, pero cambiando su presentación y sus contratos de consulta para que el usuario reconozca la forma de trabajo de la web productiva.

El resultado debe combinar:

- La distribución visual y el lenguaje operativo del sistema legacy.
- Las reglas cerradas en `levantamiento_web_legacy/10_decisiones_cerradas_beta.md`.
- El modelo trazable, versionado y auditable que ya existe en los SQL de Compensaciones.
- Untitled UI, React Aria, `motion/react`, Supabase y las convenciones actuales del proyecto.

## Fuentes y precedencia

1. Confirmaciones posteriores del cliente y ESQUEMA 12: prevalecen sobre ESQUEMA 9 y sobre inferencias antiguas. Véase el registro de migración.
2. [`10_decisiones_cerradas_beta.md`](../levantamiento_web_legacy/10_decisiones_cerradas_beta.md): contrato funcional solo donde no contradiga esas fuentes posteriores.
3. [`09_estrategia_beta_por_inferencia.md`](../levantamiento_web_legacy/09_estrategia_beta_por_inferencia.md): distribución y experiencia objetivo.
4. Documentos y capturas de `levantamiento_web_legacy/`: referencia visual y operativa.
5. Implementación existente: punto de partida técnico, no fuente para cambiar reglas ya cerradas.

## Documentos de este plan

- [Mapeo de la implementación actual](01_mapeo_implementacion_actual.md)
- [Matriz de brechas y decisiones de refactorización](02_matriz_brechas.md)
- [Plan de trabajo por fases backend y frontend](03_plan_fases_backend_frontend.md)
- [Registro backend y migración a producción](04_registro_migracion_backend.md)
- [B02: prorrateo, personal virtual y pruebas](05_b02_prorrateo_y_virtual.md)
- [B03: calendario, horas extra, vigencias y migración](06_b03_calendario_extras_y_vigencias.md)
- [B04: bloqueo de marcaciones incompletas](07_b04_marcaciones_incompletas.md)
- [Avance estimado y pendientes del refactor](08_avance_y_pendientes.md)
- [B2-01: contrato agregado de fichas de colaboradores](09_b2_01_ficha_colaboradores.md)
- [B2-02: cabecera y estados de Asistencia](10_b2_02_cabecera_estados_asistencia.md)
- [F1/F2: conexión frontend de fichas y panel de Asistencia](11_frontend_conexion_fichas_panel.md)
- [F1/F2: tarjetas, cabecera y estados](12_frontend_tarjetas_cabecera_estados.md)
- [F1/F2: datos ficticios y validación de permisos en desarrollo](13_datos_ficticios_y_permisos_desarrollo.md)
- [Configuración simple 01: guardado atómico](14_configuracion_simple_01.md)
- [Configuración simple 02: tarifas registradas](15_configuracion_simple_02.md)
- [Configuración simple 03: fuente económica efectiva](16_configuracion_simple_03.md)
- [Configuración simple 04: penalidades](17_configuracion_simple_04.md)
- [Avance global actual de la simplificación](18_avance_simplificacion_global.md)
- [Configuración simple 05: horarios y jornadas](19_configuracion_simple_05.md)
- [Configuración simple 06: consumidores, metas y DOM parcial](20_configuracion_simple_06.md)
- [Configuración simple 07: bono compartido automático](21_configuracion_simple_07.md)
- [Configuración simple 08: Administración y revisión de jefatura](22_configuracion_simple_08.md)
- [Configuración simple 09: bloqueos, cierre/reporte y móvil](23_configuracion_simple_09.md)
- [Configuración simple 10: carreras RPC y conciliación](24_configuracion_simple_10.md)
- [Checklist de aceptación funcional](25_checklist_aceptacion_funcional.md)

## Restricciones

Simplificación de ficha: [formulario de colaborador](47_colaborador_formulario_simple.md). Nombre completo, documento como identificador de asistencia y contacto fuera del formulario; modal compacto, 21 pruebas dirigidas y DOM escritorio/móvil. Sin cambios SQL ni nuevos registros de prueba.

Estado de datos de prueba: el lote `[FICTICIO DOM]` fue retirado de desarrollo por solicitud del usuario. [Alcance y respaldo](46_retiro_ficticio_dom.md). Las capturas/documentos anteriores se conservan como evidencia histórica.

- No modificar `tb_usuario`; se conserva como identidad operativa y cada colaborador la referencia mediante FK.
- Los cambios SQL se limitan a los archivos `17.compensaciones_personal_configuracion.sql` a `35.compensaciones_navegacion.sql`, de acuerdo con la restricción vigente del proyecto.
- No copiar PII ni montos individuales desde las capturas de producción.
- No reemplazar componentes compartidos si pueden adaptarse mediante composición.
- No cambiar cálculos de periodos cerrados; toda regla se aplica por versión y vigencia.
- El refactor se realizará por recorridos verticales verificables, evitando un rediseño completo sin contratos backend estables.

## Resultado esperado

Última pasada frontend: [bloque 11 por pantalla](26_frontend_simple_por_pantalla.md). Unifica las nueve cabeceras y simplifica accesos/formularios; no declara paridad completa con el legacy.

Afinado posterior: [bloque 12: tablas, detalles y formularios](27_tablas_detalles_formularios.md). Mejora Evidencias e Incidencias y distingue importes previstos de aprobados; documenta las brechas del contrato y de validación con datos poblados.

Bloque financiero: [Sueldos, Cierres y Reportes](28_finanzas_tablas_y_detalles.md). Unifica estados y saldos, separa simulación del cálculo guardado y valida celdas pobladas en una vista ficticia aislada.

Validación posterior: [bloque 14: finanzas integradas](29_validacion_integrada_finanzas.md). Prepara un mes ficticio en desarrollo y verifica las pantallas reales con tres sueldos sin aprobar; documenta los bloqueos de cierre y las validaciones aún pendientes.

Continuación: [bloque 15: carga de meses y exportaciones](30_carga_meses_y_exportaciones.md). Distingue errores de consulta y ausencia de meses; verifica archivos CSV/XLSX con variables financieras y documenta el límite de DOM móvil/PDF visual.

Verificación posterior: [bloque 16: PDF visual y conciliación](31_pdf_visual_y_conciliacion.md). Corrige el formato del PDF y revisa su render completo; concilia el mes ficticio con 19 comprobaciones de solo lectura. No certifica nómina real ni DOM móvil.

Continuación: [bloque 17: DOM móvil y PDF multipágina](32_movil_y_pdf_multipagina.md). Verifica las nueve rutas en un marco real de 390 px, corrige el selector de Resumen y revisa un PDF de seis páginas. Documenta el requisito de datos reales y los límites de la aceptación móvil.

Continuación: [bloque 18: menú y formularios móviles](33_menu_y_formularios_moviles.md). Comprueba navegación y formularios adicionales a 390 px, corrige etiquetas y mantiene pendiente la conciliación con un mes real.

Validación posterior: [bloque 19: conciliación inferida para beta](34_conciliacion_inferida_beta.md). Por autorización del usuario sustituye la exigencia de un mes real para la beta: 142 comprobaciones backend y 147 pruebas frontend, con referencia independiente y rollback.

El menú de Compensaciones conserva sus recursos backend, pero separa las tareas de Evidencias en accesos directos. Actualización: [menús de Evidencias](37_menus_evidencias.md).

```text
Compensaciones
├── Resumen
├── Colaboradores
├── Asistencia
├── Calificaciones
├── Llamadas
├── Tarjetas erróneas
├── Referidos
├── Otros bonos
├── Todos los registros
├── Incidencias
├── Liquidaciones
├── Cierres
├── Configuración
└── Reportes
```

Cada opción conservará las tareas y patrones que el usuario reconoce de producción. Las referencias técnicas y capturas históricas permanecen en el backend; Configuración ya no expone gestión avanzada, planes ni versiones. Los permisos se administran en una sección separada y restringida.

Último bloque: [Llamadas con registro simple](38_llamadas_registro_simple.md). Dos campos, una acción de guardado pendiente, identidad/fecha automáticas y aprobación/rechazo por fila. Incluye cambios backend, inferencias y orden de migración; SafetyPay sigue pendiente para el final.

Auditoría posterior de solo lectura: [DOM actual del legacy frente a Compensaciones](39_auditoria_dom_legacy_actual.md). Contrasta pantallas productivas y locales, separa brechas funcionales de diferencias visuales y registra evidencia sin ejecutar acciones de negocio en producción. Destaca Tarjetas erróneas, Calificaciones, Referidos y el distinto alcance de Todos los registros.

Continuación: [Tarjetas erróneas con registro simple](40_tarjetas_terceros_registro_simple.md). Formulario específico, envío atómico pendiente, revisión por fila y pruebas con rollback. Por directriz del usuario, **Todos los registros queda para el final, pendiente de consulta al cliente**; SafetyPay también sigue aplazado.

Continuación: [Calificaciones: bandeja y validez](41_calificaciones_bandeja_legacy.md). Respuestas separadas de bonos mensuales, requisitos capturados, ranking y distribución completos, filtros y revisión segura. La conexión al formulario externo no está implementada y no se simula con un alta manual.

Continuación: [Referidos: registro y validación](42_referidos_registro_y_validacion.md). Alta simple con cliente existente, envío atómico, identidad de sesión, operación candidata y comisión calculada por servidor. DOM móvil a 390 px comprobado. Se conserva la primera operación elegible: múltiples efectivizaciones y exclusiones específicas del legacy siguen abiertas, sin declarar paridad completa.

Estado posterior: [Referidos: múltiples efectivizaciones](43_referidos_efectivizaciones_multiples.md). Una revisión/comisión por operación, mes de operación, snapshots independientes, exclusiones conservadoras y acumulados. Aplicado solo en desarrollo; 88 comprobaciones backend y 87 pruebas frontend. Queda aceptación visual del historial poblado y validación de las equivalencias inferidas, sin declarar cierre integral del módulo.

Continuación: [Referidos: conciliación ficticia y QA](44_referidos_conciliacion_y_qa.md). 101 comprobaciones backend y 96 pruebas frontend; conciliación de comisión mensual entre liquidación, reportes y prevalidación de cierre. Corrige un falso bloqueo de aprobación por precisión decimal. Sus pendientes de concurrencia/cierre/DOM se verifican posteriormente en el bloque 45.

Verificación posterior: [Referidos: concurrencia, cierre y DOM autenticado](45_referidos_concurrencia_cierre_dom.md). 56 comprobaciones backend, cinco carreras con 26 llamadas RPC y 25 pruebas frontend dirigidas. Cierre global ficticio con reporte congelado y rollback; historial real autenticado en escritorio y a 390 px. Fixtures retirados. Sin nuevos cambios SQL ni acceso a producción; no certifica stress HTTP, teléfono físico ni aceptación del cliente.

Colaboradores: [Importes individuales](48_colaborador_importes_individuales.md). Sueldo, tardanza y puntualidad editables en la ficha compacta; guardado atómico, permisos financieros, vigencia interna y cálculo por persona. Migración documentada y pruebas con rollback, sin modificar producción.

Carga DOM en desarrollo: [Capturas legacy y fichas registradas](49_carga_colaboradores_capturas_legacy.md). Ocho colaboradores y siete cuentas guardados desde formularios; vigencia desde hoy sin cambios artificiales de tarifas. Ivonne pendiente de DNI completo. Equivalencias y valores de prueba explícitamente separados de los datos extraídos.

Continuación: [Ficha unificada y compacta](50_ficha_unificada_colaborador.md). Una entrada para editar datos, asignación, importes y cuentas, con Guardar atómico. 39 pruebas frontend, 8 comprobaciones backend con rollback y DOM escritorio/móvil a 390 px. Aplicado solo en desarrollo.

Asistencia: [Lectura de Total Punches por columnas y DNI](51_asistencia_total_punches.md). Separación de Punch Records, trazabilidad por fila, conteo y validación de horas. Archivo aportado: 23 filas / 47 marcaciones; 26 pruebas aprobadas, incluida integración con rollback. Los dos DNI aún requieren ficha/asignación en desarrollo antes de confirmar septiembre.

Verificación: [Asistencia con los ocho colaboradores existentes](52_asistencia_pruebas_integrales.md). 41 pruebas aprobadas y 36 comprobaciones integrales con rollback; importación, confirmación, panel, duplicados, feriado y solicitud de corrección. Aprobación por segundo actor pendiente por falta de otro administrador habilitado. Revisar refrigerio de 60 minutos en el horario part-time; no se modificó configuración.
