# Plan de simplificación de Compensaciones

Fecha: 2026-10-04. Estado: implementación iniciada; simplificación completa pendiente.

Primer bloque aplicado: guardado operativo transaccional, protección por valor anterior y selección del plan de negocio. Detalle y migración: `../refactorizacion_compensaciones/14_configuracion_simple_01.md`. Todavía no se retiró la dependencia del cálculo respecto a versiones publicadas.

## Objetivo

El encargado administra su empresa, no un motor de reglas. Debe reconocer las tareas del legacy y completar cada una sin conocer planes, versiones, códigos, fórmulas o claves de tablas. Simplificar la experiencia no significa eliminar controles financieros.

La misma simplicidad debe beneficiar al responsable técnico: explicar el módulo, escribir su manual, mantener el código y rastrear un cálculo no debe exigir entender un framework de reglas. No basta con esconder la complejidad detrás de una pantalla sencilla.

Base: `02_personal.md`, `03_operaciones.md`, `04_control.md`, `05_sistema_y_reportes.md`, `10_decisiones_cerradas_beta.md` y los componentes actuales de Compensaciones. El comportamiento documentado del legacy es evidencia; las decisiones propuestas abajo no se presentan como funcionamiento ya implementado.

## Diagnóstico

- El legacy agrupa parámetros, bonos, metas, sueldos por cargo y penalidades en una página con Guardar parámetros.
- La vista operativa actual ya replica esa distribución, con colores, textos breves y bloques responsive. Se conserva ese trabajo.
- La pantalla avanzada todavía expone planes/versiones, reglas, conceptos, cargos, jornadas, tipos de evidencia y accesos.
- La edición operativa depende de una versión BORRADOR. El usuario debe resolver una condición técnica antes de cambiar un importe.
- El backend consulta versiones PUBLICADA con vigencia, también para calendario/asignaciones. No basta con ocultar el selector: eliminar el versionado sin adaptar las consultas puede romper cálculos.
- El guardado operativo ejecuta llamadas independientes con Promise.all. Un fallo puede dejar cambios parciales. El nuevo guardado deberá ser transaccional.
- Evidencias e incidencias ya agrupan tareas del legacy, pero sus nombres genéricos y filtros pueden ocultar la tarea que el usuario busca.

## Experiencia objetivo

Mantener Compensaciones como grupo, sin reconstruir navegación ajena al módulo. Los títulos y accesos visibles usarán vocabulario de negocio:

| Acceso | Qué hace el encargado | Qué resuelve el sistema |
|---|---|---|
| Resumen | Ve pendientes y cuánto falta pagar | Consolidación del mes y enlaces a pendientes |
| Colaboradores | Elige usuario, cargo, horario y sueldo | Referencias a tb_usuario y trazabilidad de cambios |
| Asistencia | Sube el Excel y revisa excepciones | Importación, duplicados, jornadas y cálculos |
| Bonos y comisiones | Registra calificaciones, llamadas, referidos o tarjetas erróneas | Tipos de evidencia y validaciones |
| Penalidades | Reporta errores y revisa solicitudes | Incidencias, permisos y descuentos |
| Sueldos | Revisa el mes y registra pagos | Liquidaciones, desglose y estados |
| Cierre mensual | Resuelve pendientes y cierra | Validaciones y conservación del cierre |
| Configuración | Cambia importes y guarda | Vigencia e historial automático |
| Reportes | Elige mes/sede y descarga | Datos consolidados y exportación |

Bonos y comisiones y Penalidades son etiquetas propuestas para Evidencias e Incidencias; conservar rutas y compatibilidad. Presentar las categorías del legacy como accesos directos dentro de esas pantallas, no como un catálogo técnico obligatorio. No duplicar reportes de SafetyPay/tarjetas comerciales: reutilizar las operaciones existentes.

## Decisiones de simplificación

1. Una configuración actual de negocio. No se obliga a seleccionar planes, crear borradores ni publicar versiones.
2. Guardar parámetros valida y aplica el conjunto en una sola transacción. Sin cambios pendientes, no crea historial nuevo.
3. No exigir planes/versiones como arquitectura objetivo. Priorizar parámetros actuales, historial de cambios y valores conservados en cada registro. Las versiones existentes son una dependencia de transición: retirar su papel en el cálculo solo después de migrar y verificar sus consumidores, sin borrar el historial.
4. Retirar el acceso operativo a Configuración avanzada. No trasladar el problema a otra pantalla técnica obligatoria. Catálogos y permisos siguen existiendo, pero no forman parte del flujo diario de configuración.
5. Sueldos personalizados permanecen en la ficha del colaborador. Cambiar un valor base de cargo no debe sobrescribirlos.
6. Mostrar solo monto, porcentaje, horario y condiciones comprensibles. Las fórmulas se traducen a ayudas breves; no se editan como JSON.
7. Mantener títulos en estilo oración, unidades visibles y acciones concretas. El color acompaña al texto, nunca lo reemplaza.
8. Los estados técnicos se traducen a estados de negocio sin cambiar sus códigos persistidos.

## Lógica objetivo: directa y documentable

- Configuración actual por actividad, cargo y sede, con campos concretos. No diseñar un motor universal para reglas hipotéticas.
- Cálculos explícitos por concepto: cantidad de llamadas aprobadas × tarifa aplicable; minutos de tardanza × importe por minuto del cargo; otros bonos según su condición documentada. No todas las reglas son multiplicaciones: tramos, porcentajes y cuotas conservan sus condiciones reales.
- Cada registro conserva el importe o los parámetros usados y su origen. La aprobación decide si procede el pago/descuento, no cambia silenciosamente su tarifa.
- Sueldo y jornada individuales con fecha de aplicación; metas por sede y mes. Son datos de negocio necesarios, no planes que el usuario deba publicar.
- Historial automático de quién cambió qué y cuándo. Consulta separada, no un paso para configurar.
- Detalle de sueldo trazable con cantidad, tarifa, bono o descuento y total. El encargado y el técnico deben poder explicar el mismo resultado.
- Reutilizar tb_usuario y las operaciones existentes. Evitar duplicar identidades, cálculos bancarios o módulos ya cubiertos.
- Las capturas prueban la distribución y los mensajes visibles del legacy, no su implementación interna. No asumir que carece de historial o que sus fórmulas son simples solo porque su pantalla lo sea.

### Manual como criterio de diseño

El manual operativo debe poder escribirse con acciones: cambiar importes y guardar; asignar sueldo/horario; subir Excel; revisar bonos y penalidades; revisar sueldos y registrar pagos; cerrar el mes; descargar reportes. Sin capítulos obligatorios sobre versiones, prioridades, JSON o publicación de matrices.

La documentación técnica se separa del manual y debe incluir, por concepto, entrada → cálculo → resultado → protección histórica, más funciones/tablas responsables y orden de migración. Si explicar un campo requiere enseñar un mecanismo técnico, revisar el diseño antes de darlo por terminado.

## Política temporal propuesta para la beta

Esta política requiere implementación y pruebas; no está garantizada por la interfaz actual.

- Un cambio guardado afecta registros nuevos, no reescribe importes de registros anteriores.
- Los registros manuales conservan el valor aplicable al crearse; aprobarlos no les asigna silenciosamente una tarifa posterior.
- Las operaciones existentes se vinculan a su fecha de origen, no a la fecha en que se sincronizan. Una importación tardía no debe adquirir la tarifa nueva por accidente.
- Cambios de sueldo, jornada y cargo conservan su vigencia laboral; no se aplica indiscriminadamente la regla de creación de evidencias a estos conceptos.
- Metas siguen siendo mensuales. Modificarlas puede afectar el resultado pendiente de ese mes y debe advertirse antes de guardar.
- Los meses cerrados, liquidaciones aprobadas y pagos registrados no se recalculan automáticamente. Corregirlos exige el flujo auditado existente.
- Antes de implementar, verificar qué conceptos ya guardan un importe y cuáles se calculan desde reglas. Si la vigencia actual solo usa fechas y no horas, resolver cambios del mismo día sin sobrescribir el historial: snapshot por registro y/o evolución estructural localizada según el caso.
- Para registros históricos sin snapshot, preservar el resultado existente y documentar su origen; no inventar tarifas pasadas.

## Fases y entregables

### 1. Contrato funcional y migración

Inventariar campos visibles, valores actuales, fuentes de cálculo, snapshots y asignaciones activas. Mapear versiones de negocio frente a planes ficticios de desarrollo: nunca elegir la primera versión disponible ni el último borrador por defecto. Clasificar la complejidad actual en conservar por seguridad, simplificar por concepto o retirar tras migración. Registrar qué RPC y tablas cambian y cómo se migran sin perder historial.

Entrega: mapa campo → fuente → momento de aplicación → protección histórica, con casos de cambio de tarifa. Criterio de cierre: ningún importe queda sujeto a una vigencia ambigua.

### 2. Backend de configuración simple

Crear lectura de configuración actual y guardado único. El backend valida permisos/importes, aplica cambios y conserva antes/después, responsable y vigencia. Sustituir gradualmente la dependencia de publicar matrices por parámetros directos y cálculos explícitos; usar compatibilidad interna temporal donde todavía existan consumidores versionados. Proteger concurrencia: no sobrescribir cambios de otro administrador sin avisar. Mantener RPC existentes mientras se conecta y valida el nuevo contrato.

Entrega: funciones, pruebas transaccionales y guía de migración. Criterio de cierre: error en cualquier campo revierte todo; repetir el guardado sin cambios no duplica historial; un cambio de tarifa no altera lo anterior; cada cálculo puede explicarse sin recorrer un catálogo de reglas genéricas. Toda dependencia versionada pendiente queda inventariada, no escondida.

### 3. Frontend de Configuración

Conectar la vista operativa al nuevo contrato. Eliminar dependencias visibles de borrador, selector de matriz, publicación y acceso avanzado. Conservar colores, bloques en fila, ayudas cortas y campos económicos actuales. Guardar muestra resultado y, cuando corresponde, efecto sobre metas del mes. No esconder errores detrás de una confirmación de éxito.

Entrega: Configuración utilizable con una sola pantalla y un único guardado. Criterio de cierre: editar y guardar sin crear/seleccionar/publicar versiones.

### 4. Simplificación del resto del módulo

Aplicar los accesos y nombres de la tabla objetivo, preservando rutas. Colaboradores usa tb_usuario y predeterminados comprensibles; Asistencia prioriza subir Excel y resolver marcaciones; Bonos y comisiones abre formularios por categoría; Penalidades prioriza reportar/aprobar/rechazar; Sueldos muestra sueldo, bonos, descuentos y total; Cierre mensual explica los bloqueos con enlaces para resolverlos; Reportes requiere solo los filtros necesarios.

Conservar estados, permisos y separación entre sueldo y comisiones. Registrar pagos no ejecuta transferencias bancarias. No eliminar verificaciones para reducir el número de clics.

Entrega: una tarea principal reconocible por pantalla, con detalles secundarios bajo demanda. Criterio de cierre: ningún flujo diario exige IDs, JSON, fórmulas o conceptos de implementación.

### 5. Validación y salida a pruebas

Pruebas ligeras por bloque, sin npm run build en cada modificación. Verificar dos administradores concurrentes, usuario sin permiso, guardado fallido, cambios del mismo día, operación sincronizada tarde, liquidación anterior y mes cerrado. DOM desktop/móvil, modales, scroll, textos y contraste. Completar prueba financiera integral con datos ficticios en desarrollo.

Entrega: evidencias, resultados, manual operativo breve, referencia técnica por cálculo y checklist de producción. Criterio de cierre: recorrido Configurar → Registrar → Revisar → Calcular → Registrar pago → Cerrar → Reportar sin configuración técnica manual y sin cambios retroactivos inesperados. El manual usa las mismas etiquetas que las pantallas y explica cada tarea sin términos de implementación.

## Límites y orden de ejecución

- Este documento describe el plan; cada entrega registra por separado sus cambios frontend, SQL, aplicación y pruebas.
- Ejecutar primero fases 1 y 2: esconder versiones ahora sin adaptar el backend dejaría una simplificación aparente.
- Modificar/compilar únicamente SQL de Compensaciones autorizado, archivos 17–35 y dependencias explícitamente autorizadas. Si un archivo externo requiere cambios, informar archivo y objeto para que el usuario los aplique.
- ALTER TABLE se mantiene junto a la creación de su tabla; funciones afectadas llevan consulta de DROP al final y resumen exigido por AGENTS.md.
- No refactorizar tb_usuario. Se conserva como identidad mediante referencias/FK.
- Documentar en cada fase scripts, orden de despliegue, verificación y recuperación. Sin despliegue a producción ni borrado de historial como parte de este plan.
- La revisión del cliente será una prueba de tareas conocidas, no una capacitación en matrices de compensación.

## Avance del 2026-10-04

CONFIG-SIMPLE-01 incorpora guardado atómico de campos operativos; todavía edita un borrador. CONFIG-SIMPLE-02 captura tarifas para evidencias nuevas con beneficiario/concepto y elimina la reselección de matriz al aprobar esas evidencias. Las anteriores conservan compatibilidad, sin inventar tarifas históricas.

El registro nuevo aún consulta una versión publicada. La sustitución de la fuente efectiva de configuración y de los consumidores de sueldo/asistencia/operaciones sigue pendiente. No ocultar publicación ni acceso avanzado hasta validar esos consumidores. Detalles de implementación, pruebas y despliegue en refactorizacion_compensaciones/14_configuracion_simple_01.md y 15_configuracion_simple_02.md.

### Actualización CONFIG-SIMPLE-03

Guardar parámetros ahora puede producir tarifas efectivas sin publicar una matriz, desde el día siguiente en Lima. Motor salarial, reglas de asistencia/comisiones operativas, calendario y captura de evidencias consultan esa fuente cuando existe; fechas anteriores siguen con compatibilidad publicada. No se activa automáticamente el catálogo durante el despliegue: requiere un guardado de negocio.

Siguen pendientes vigencias de jornadas/horarios, metas y penalidades, referidos adicionales, vistas de referencia y catálogo editable automático. No retirar aún la edición avanzada. Contrato y migración en refactorizacion_compensaciones/16_configuracion_simple_03.md.

### Actualización CONFIG-SIMPLE-04

Penalidades añadidas al guardado efectivo; alta/catálogo consultan por fecha sin exigir publicación cuando existe captura. Aprobación y lectura conservan descuento/bono registrados, sin tomar silenciosamente importes nuevos. Snapshots antiguos parciales conservan solo los campos conocidos. Jornadas/horarios y metas siguen pendientes.

Contrato en refactorizacion_compensaciones/17_configuracion_simple_04.md. Avance global estimado de esta simplificación: ~65%, con criterio y ponderación en refactorizacion_compensaciones/18_avance_simplificacion_global.md. No retirar controles avanzados hasta cerrar los consumidores restantes.

### Actualización CONFIG-SIMPLE-05

Horarios/tolerancia/refrigerio tienen vigencia automática desde mañana. Jornadas nuevas conservan el horario usado; reimportación, corrección y horas extra consultan esa captura. El cálculo mensual separa cambios de horario. Horas históricas programadas se conservan, pero parámetros nunca registrados no se reconstruyen. Desarrollo aplicado y pruebas focalizadas aprobadas; ficha en refactorizacion_compensaciones/19_configuracion_simple_05.md. Metas y otros consumidores siguen pendientes; aún no retirar la configuración avanzada.
