# Colaboradores: importes individuales

Fecha: 7 de octubre de 2026. Implementado y aplicado exclusivamente en desarrollo. Producción y legacy no fueron modificados.

## Uso sencillo

Al registrar un colaborador, elegir cargo y sede muestra **Compensación** con tres montos en soles: sueldo mensual, penalidad por minuto y bono de puntualidad. Se precargan de la configuración efectiva del cargo y pueden modificarse para esa persona. No se solicitan planes, versiones ni fechas técnicas adicionales.

Al editar, se precargan los importes personales vigentes. Una modificación entra en vigor hoy, en horario de Lima. El alta toma la fecha de ingreso. Un campo vacío vuelve al valor del cargo; cero es un importe propio válido. Hasta dos decimales, sin negativos y con máximo S/ 99,999,999 por campo.

El guardado es una sola transacción para ficha, asignación inicial e importes. Si falla una validación, no queda un colaborador creado a medias. Una vez guardados los montos numéricos, son condiciones personales: cambiar los valores del cargo no los reemplaza. Las tarjetas consultan la misma fuente efectiva que el cálculo.

## Alcance financiero e histórico

- Sueldo: conserva el método de prorrateo de la regla base. Divide el mes cuando cambia una condición individual, sin reasignar las marcaciones.
- Tardanza: aplica la tarifa personal vigente en la fecha de la jornada.
- Puntualidad: utiliza el monto individual al capturar la tarifa del evento. No introduce una concesión automática nueva del bono ni modifica evidencias ya registradas/aprobadas.
- La referencia mostrada en la tarjeta no equivale al pago liquidado. Para un mes abierto con cambios se usa el flujo existente de recálculo/aprobación; los snapshots cerrados no se reescriben.
- Se rechazan cambios que afectarían un periodo cerrado o se superpondrían a una condición futura. Repetir exactamente los mismos importes no crea una vigencia nueva.
- No se utiliza el mecanismo genérico de excepciones, que requiere revisión adicional antes de liquidar.

## Configuración y permisos

La personalización conserva las reglas del cargo como soporte de cálculo; no crea reglas huérfanas. Para cada importe numérico debe existir una regla efectiva activa del concepto y cargo/sede correspondiente. Si falta, el servidor indica que primero se guarden los valores del cargo en Configuración y revierte toda la operación.

Durante el DOM, desarrollo tenía el plan general en BORRADOR y ninguna configuración efectiva: los campos aparecieron vacíos con «Según cargo». No se activó ni guardó configuración por iniciativa del agente. La precarga numérica, el guardado y el cálculo fueron verificados con configuración ficticia efectiva bajo rollback.

Se requiere el permiso existente de registrar/editar colaboradores y acceso financiero de consulta sobre la persona. Sin acceso financiero, la RPC no expone importes ni permite guardarlos. La tabla y los helpers internos no son accesibles directamente por anon/authenticated. No se modificaron identidades ni contraseñas.

## Backend modificado

- SQL 17: nuevas tablas `tb_compensacion_colaborador_importe` y `_his`, restricciones, RLS, revocaciones y trigger de snapshot. Estructura junto a la creación de colaboradores, sin borrar columnas existentes.
- SQL 22: `f_private_compensacion_reglas_colaborador_fecha` y `f_private_compensacion_importes_tramos`.
- SQL 20: nueva fachada atómica `f_post_compensacion_colaborador_ficha(jsonb,jsonb,bigint)`.
- SQL 21: nueva precarga `f_get_compensacion_colaborador_importes(bigint,bigint,bigint,date,bigint)` y actualización de `f_get_tb_compensacion_colaborador_ficha`.
- SQL 27: `f_private_compensacion_evento_tarifa_registro` consulta importes individuales.
- SQL 30: `f_private_compensacion_liquidacion_simular` aplica importes personales y tramos de vigencia.

Las RPC antiguas de alta/edición permanecen compatibles. El frontend utiliza la fachada atómica cuando tiene importes autorizados; sin ellos conserva el contrato anterior. Cada archivo de funciones termina con el generador DROP de las funciones afectadas. No se ejecutó DROP de funciones.

## Migración a producción

1. Respaldar definiciones, ACL y datos afectados. Revisar el estado de la configuración general del ambiente destino.
2. Aplicar solamente el bloque nuevo de estructura de SQL 17, incluido su historial y permisos. No ejecutar semillas ni scripts de limpieza de pruebas.
3. Aplicar helpers de SQL 22 antes de sus consumidores. Reemplazar/agregar las funciones afectadas de SQL 20 y 21; después tarifa de SQL 27 y simulación de SQL 30. No cambian firmas existentes.
4. Verificar ACL: helpers privados sin EXECUTE público/anon/authenticated; dos RPC nuevas únicamente para authenticated, con sus validaciones internas de alcance.
5. Confirmar transacción y recargar PostgREST (`NOTIFY pgrst, 'reload schema'`); después publicar el frontend.
6. Probar con un colaborador autorizado, otro sin acceso financiero y un mes abierto. Confirmar que una condición no cambia el importe de otras personas ni un reporte cerrado.

Reversión: restaurar funciones y frontend previos a partir del respaldo. Conservar las nuevas tablas y su historial; no borrar condiciones personales ni liquidaciones para revertir. Las definiciones/ACL anteriores de desarrollo están en el resultado del runner, sin claves de conexión.

## Verificación

Runner: `scripts/colaborador-importes.cjs`. Conexión restringida a `DATABASE_ENVIRONMENT=development`; pruebas con rollback antes del despliegue selectivo. 38 comprobaciones específicas y 25 comunes aprobadas. Incluyen alta atómica, reversión ante importe inválido, idempotencia, permisos reales autenticados, aislamiento entre personas, tarjetas, bloqueo de cierre y ausencia de configuración efectiva.

Caso inferido: sueldo base S/ 1,200; personal S/ 1,800; tardanza de 30 minutos a S/ 0.75 = S/ 22.50; tarifa de puntualidad S/ 80. Cambio de sueldo a S/ 2,400 a mitad de febrero de 2027 con igual cantidad de días laborables por tramo = S/ 2,100. Todos los fixtures fueron revertidos.

Resultado: [ejecución aprobada](ejecuciones/COLABORADOR-IMPORTES-2026-10-08T01-42-37-753Z/resultado.json).

Frontend: 35 pruebas dirigidas aprobadas de popup, servicio, tarjetas y pantalla; TypeScript sin errores. No se ejecutó `npm run build` ni se afirma una suite integral del sistema.

DOM real autenticado: formulario abierto sin guardar datos; tres campos visibles en escritorio. Marco de 390 × 844 px con ruta real: ancho de página y contenido de 390 px, scroll interno hasta 456 px sobre 1,106 px de contenido en 650 px visibles. No es prueba en teléfono físico. Pestañas temporales cerradas.

- [Escritorio](../archivo-historico/refactorizacion_compensaciones/capturas/colaborador-importes-2026-10-07/escritorio.jpg).
- [Móvil con scroll](../archivo-historico/refactorizacion_compensaciones/capturas/colaborador-importes-2026-10-07/movil.jpg).

No certifica conciliación con un mes real, estrés HTTP ni aceptación final del cliente.
