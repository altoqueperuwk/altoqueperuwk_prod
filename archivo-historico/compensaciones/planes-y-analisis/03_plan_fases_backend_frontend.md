# Plan de trabajo por fases

## 1. Estrategia de ejecución

No conviene terminar todo el backend y recién después rediseñar las nueve pantallas. El trabajo se organizará por contratos y recorridos verticales:

```text
Contrato funcional cerrado
  → corrección/regla backend
  → read model de pantalla
  → adaptación frontend legacy
  → pruebas del recorrido
  → siguiente módulo
```

Sin embargo, las tareas se presentan separadas por backend y frontend para controlar dependencias.

## 2. Fases backend

Estado al 2026-10-03: diagnósticos estructurales/preflight de B0 verificados (47 consultas, cero errores/advertencias), y B01/B02/B03 de B1 aplicados en desarrollo. Prorrateo laboral, exclusión virtual, extras, calendario nacional 2026 y cambios de cargo/jornada/versión probados con fixtures reversibles (79 comprobaciones en B03). Siguen pendientes excepciones de marcación, compensación del trabajo en feriado/descanso y recorrido real de pago/cierre. Véanse los documentos 04, 05 y 06 para el orden de producción y resultados, no solo la lista propuesta de esta sección.

Actualización B04: marcaciones incompletas protegidas y regularización aprobada probada; 92 comprobaciones y diagnóstico posterior sin errores. Excepciones monetarias y compensación de feriados siguen pendientes. Véanse [ficha B04](07_b04_marcaciones_incompletas.md) y [avance estimado](08_avance_y_pendientes.md). B2–B7 y F0–F8 no se consideran cerrados por la existencia del módulo anterior.

### B0 — Línea base y congelamiento de contratos

Objetivo: impedir que el refactor cambie accidentalmente importes o permisos.

Trabajo:

- Registrar firmas RPC consumidas actualmente por cada página.
- Ejecutar los scripts de pruebas `17`, `18` y `19` sobre desarrollo.
- Guardar resultados de periodos, liquidaciones, cierres y permisos con datos de prueba.
- Convertir `10_decisiones_cerradas_beta.md` en casos de aceptación técnicos.
- Documentar el fallo frontend preexistente ajeno a Compensaciones.

Criterio de salida: inventario de contratos y resultado reproducible de validaciones antes del primer cambio.

### B1 — Corrección de semillas y reglas P0

Archivos principales: `17`, `22`, `24`, `25`, `26` y `30`.

Trabajo:

- Conservar sueldo del asistente virtual S/1,500 según ESQUEMA 12; descartar la corrección a S/500 del diagnóstico basado en ESQUEMA 9.
- Cambiar prorrateo de `DIAS_CALENDARIO` a días laborables programados.
- Verificar refrigerio contra la confirmación posterior del cliente (una hora siempre); no aplicar automáticamente la inferencia antigua de cero minutos en part-time.
- Conservar cuotas ESQUEMA 12: Norte/Sur 350 mensajes y 175 respuestas; Lince 300/150, margen 10–15. No restaurar cuotas antiguas de ESQUEMA 9.
- Verificar tolerancia de cinco minutos y conteo total desde la hora programada al superarla.
- Verificar extras de 25%/35%, días justificados y tramos por vigencia.
- Agregar actualizaciones idempotentes que no alteren cierres históricos.

Criterio de salida: simulaciones deterministas para jornada general, ambos part-time, virtual, cambio de cargo y feriado.

### B2 — Fachadas para Resumen, Colaboradores y Asistencia

Estado parcial: B2-01 aplicado en desarrollo. Ficha agregada de Colaboradores, cuentas enmascaradas, matriz publicada y permisos financieros separados; 63 comprobaciones y 47 diagnósticos sin errores. [Contrato y evidencia](09_b2_01_ficha_colaboradores.md). Aún falta adaptar el consumidor frontend y completar los demás contratos de B2.

B2-02 aplicado: cabecera filtrada de Asistencia, horario único/mixto y estados separados de entrada/salida; 75 comprobaciones y 47 diagnósticos sin errores. [Contrato y evidencia](10_b2_02_cabecera_estados_asistencia.md). Pendientes historial, revisión del lote existente, Resumen y consumidor visual.

Archivos principales: `20`, `21`, `24`, `25`, `26` y `34`.

Trabajo:

- Ampliar el resumen del periodo con KPI operativos, metas y pendientes navegables.
- Devolver ficha agregada para tarjetas de colaborador: identidad, cargo, sede, jornada, sueldo, bonos base, cuenta principal y capacidades.
- Incorporar historial laboral y acciones de renuncia/inactivación sin modificar `tb_usuario`.
- Agregar cabecera de asistencia: archivo, importación, horario, tolerancia y periodo.
- Exponer estado de entrada y salida por separado.
- Agregar historial de correcciones y resolución de solicitudes por lote.

Criterio de salida: las tres primeras pantallas pueden renderizarse con una consulta principal cada una y acciones con permisos explícitos.

### B3 — Fachadas de Evidencias e Incidencias

Archivos principales: `27`, `28` y `29`.

Trabajo:

- Exponer bandejas específicas para Calificaciones, Llamadas, Referidos, Tarjetas y Otras evidencias.
- Aplicar validadores de cada categoría sin trasladar reglas al frontend.
- Consolidar KPI por categoría, periodo, sede y estado.
- Separar consultas de Reportes de penalidad y Auditoría de pagos.
- Garantizar vínculo único entre bono del reportante y descuento del responsable.
- Mantener autoaprobación bloqueada, descargo, observación, anulación y trazabilidad.

Criterio de salida: cada pestaña dispone de catálogo, resumen, tabla y acciones en un contrato estable.

### B4 — Sueldos, pagos y cierres compatibles con legacy

Archivos principales: `30`, `31`, `32` y `34`.

Trabajo:

- Crear read model mensual con días pagables, tardanzas, penalidades, extras, sueldo, bonos, comisiones, total y estado por componente.
- Exponer detalle diario y trazabilidad por regla/evidencia.
- Soportar registro de sueldo y comisiones pagadas por separado y en lote.
- Devolver “Pendientes antes de cerrar” agrupados con ruta de resolución.
- Devolver “Resumen de dinero” y detalle congelable en el mismo contrato de cierre.
- Mantener reversa, reapertura, cuentas por pagar y snapshots.

Criterio de salida: un periodo de prueba recorre cálculo, aprobación, pago, prevalidación, cierre y reapertura sin conciliaciones negativas.

### B5 — Configuración operativa simplificada

Archivos principales: `22` y `23`.

Trabajo:

- Crear fachada de configuración por grupos reconocibles: parámetros generales, jefatura/SafetyPay, metas, valores por cargo, jornadas y penalidades.
- Guardar todos los cambios sobre una versión borrador en una operación transaccional.
- Devolver ayuda, unidad, vigencia y origen por parámetro.
- Mantener planes, conceptos, reglas y JSON como administración avanzada.
- Impedir que la publicación deje reglas incompletas o solapadas.

Criterio de salida: el encargado puede ajustar valores comunes sin conocer la estructura interna de reglas.

### B6 — Reportes, rendimiento y seguridad

Archivos principales: `33`, `34` y `35`.

Trabajo:

- Alinear reportes con liquidación vigente o snapshot cerrado.
- Añadir vistas General financiero y Por colaborador como contratos principales.
- Confirmar que exportaciones registren hash, regla, periodo, cierre y usuario.
- Revisar índices de filtros reales y planes de ejecución.
- Revisar `EXECUTE` para `authenticated`, helpers privados y acceso por sede.
- Mantener las nueve rutas del menú y sus permisos.

Criterio de salida: reportes concilian con el cierre y ningún usuario obtiene datos fuera de su alcance.

### B7 — Validación backend final

Trabajo:

- Extender las pruebas SQL existentes con todas las reglas cerradas.
- Agregar casos de idempotencia, concurrencia y periodos cerrados.
- Verificar importaciones duplicadas, autoaprobación, pagos excedidos y reapertura.
- Ejecutar validación integral y conciliación sobre cada periodo de prueba.

Criterio de salida: cero hallazgos `ERROR`; advertencias operativas conocidas y documentadas.

## 3. Fases frontend

### F0 — Base visual y arquitectura

Trabajo:

- Crear componentes de composición con Untitled UI para el patrón legacy.
- Mantener tokens semánticos, accesibilidad React Aria y animaciones de `motion/react`.
- Crear hooks y adaptadores por página; sacar consultas y mapeos de los componentes visuales.
- Aplicar `lazy()`/carga por ruta al feature para reducir el bundle inicial.
- Definir skeleton, error, vacío y acceso restringido comunes.

Criterio de salida: una maqueta con datos simulados reproduce encabezado, KPI, formularios, tablas y modales legacy sin duplicar estilos.

### F1 — Resumen

Trabajo:

- Replicar la jerarquía visual de Dashboard/Reportes legacy.
- Mostrar KPI operativos y financieros, metas por sede y rankings.
- Convertir KPI pendientes en enlaces filtrados a Asistencia, Evidencias, Incidencias o Liquidaciones.
- Mantener selector de periodo y alcance por sede.

Criterio de salida: el usuario identifica el estado mensual y llega a cualquier pendiente en un clic.

### F2 — Colaboradores y Asistencia

Trabajo en Colaboradores:

- Usar tarjetas en escritorio y lista adaptativa en pantallas pequeñas.
- Mostrar Información laboral, Compensación, Jornada y Cuentas para depósito.
- Mantener Crear, Registrar renuncia, Inactivar y Ver/Editar.
- Integrar asignaciones e historial en el mismo modal/drawer.

Trabajo en Asistencia:

- Replicar encabezado de archivo importado y pestañas Resumen/Historial.
- Mantener solicitudes arriba, KPI debajo y tabla diaria al final.
- Incorporar aprobación/rechazo individual y por selección.
- Mostrar entrada/salida y sus estados por separado.

Criterio de salida: ambos recorridos pueden ejecutarse siguiendo las capturas legacy sin capacitación técnica.

### F3 — Evidencias

Trabajo:

- Introducir pestañas Calificaciones, Llamadas, Referidos, Tarjetas y Otras evidencias.
- Dar a cada pestaña sus KPI, formulario, filtros y columnas conocidas.
- Reutilizar el ciclo genérico internamente mediante adaptadores.
- Mantener detalle y decisiones en modal.
- Evitar mostrar claves internas, JSON o categorías técnicas.

Criterio de salida: cada tarea frecuente conserva nombre, campos y resultado económico reconocibles.

### F4 — Incidencias

Trabajo:

- Replicar Reportes de penalidad con Recibidos, Enviados, Nuevo reporte e Historial.
- Incorporar Auditoría de pagos como subvista diferenciada.
- Mostrar bono del reportante y descuento del responsable antes de decidir.
- Integrar descargo y trazabilidad sin sobrecargar la bandeja principal.

Criterio de salida: reportante, responsable y aprobador comprenden el efecto del caso sin interpretar el modelo interno.

### F5 — Liquidaciones y Cierres

Trabajo en Liquidaciones:

- Presentar la opción como Sueldos dentro del contenido, manteniendo la ruta Liquidaciones.
- Replicar mes visible/estado, filtros y tabla económica legacy.
- Reordenar el detalle por sueldo, descuentos, comisiones y cálculo diario.
- Mantener aprobar, observar, pagar y reversar según capacidades.

Trabajo en Cierres:

- Mostrar estado, sueldos, comisiones, referidos y total general.
- Priorizar Pendientes antes de cerrar y Resumen de dinero.
- Mantener detalle congelable y confirmación de cierre.
- Llevar política avanzada, integridad y versiones a secciones secundarias.

Criterio de salida: un administrador puede explicar y cerrar el mes usando el mismo lenguaje del legacy.

### F6 — Configuración

Trabajo:

- Usar la vista simple como pantalla predeterminada.
- Replicar tarjetas verticales: parámetros generales, bonos de jefatura/SafetyPay, metas por sede, valores por cargo, jornadas y penalidades.
- Mostrar un único Guardar parámetros, vigencia y resumen de cambios.
- Mantener Administración avanzada plegada y protegida por permiso.
- Dividir el archivo actual en secciones, hooks y adaptadores mantenibles.

Criterio de salida: un encargado operativo puede configurar montos habituales sin conocer planes, versiones, conceptos ni JSON.

### F7 — Reportes

Trabajo:

- Iniciar con General financiero y Por colaborador.
- Replicar panel de mes, sede, totales y descarga PDF.
- Incorporar KPI, gráficos y tablas legacy con datos del nuevo backend.
- Mantener XLSX/CSV, conceptos, asistencia, productividad y pagos como opciones avanzadas.

Criterio de salida: el PDF y la pantalla concilian exactamente con la liquidación o cierre seleccionado.

### F8 — Pruebas y beta

Trabajo:

- Pruebas unitarias de hooks, adaptadores, permisos y estados.
- Pruebas de componentes para formularios y acciones críticas.
- Pruebas de integración contra Supabase de desarrollo.
- Recorrido manual con datos ficticios y capturas comparativas.
- Prueba inicial del cliente; sus observaciones se registrarán como retirar, ajustar o refactorizar.

Criterio de salida: todos los recorridos de aceptación completados y sin diferencias monetarias entre UI, RPC, liquidación, cierre y reporte.

## 4. Orden recomendado de entrega

| Entrega | Backend | Frontend | Resultado demostrable |
|---|---|---|---|
| 1 | B0–B1 | F0 | Línea base y cálculos corregidos. |
| 2 | B2 | F1–F2 | Resumen, Colaboradores y Asistencia familiares. |
| 3 | B3 | F3–F4 | Evidencias e Incidencias por tarea legacy. |
| 4 | B4 | F5 | Sueldos, pagos y cierre mensual completos. |
| 5 | B5 | F6 | Administración simplificada. |
| 6 | B6 | F7 | Reportes y exportaciones conciliados. |
| 7 | B7 | F8 | Beta validada integralmente. |

## 5. Definición de terminado

La refactorización estará terminada cuando:

- Las nueve rutas conservan permisos y funcionan con contratos estables.
- Los cálculos coinciden con el contrato cerrado y no con valores accidentales de las semillas actuales.
- El usuario reconoce distribución, términos y acciones del legacy.
- La complejidad técnica no aparece en la experiencia principal.
- Todas las acciones económicas muestran efecto, requieren permiso y quedan auditadas.
- Un cierre concilia con liquidaciones, pagos, reportes y exportaciones.
- Los scripts de validación backend no devuelven errores.
- Build y pruebas frontend del módulo pasan; cualquier fallo ajeno queda identificado por separado.
