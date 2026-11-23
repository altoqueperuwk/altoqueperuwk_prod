# Puntualidad automática — 14/10/2026

## Regla implementada

- Hasta cinco minutos de demora conserva el bono. Una sola entrada posterior a esa tolerancia pierde el bono mensual completo.
- La tolerancia es universal. Los minutos descontables conservan el cálculo de demora completa, no solamente el exceso sobre cinco minutos.
- Se evalúa la asistencia consolidada al consultar: confirmar una importación Excel o corregir una marcación actualiza el resultado sin registrar evidencias manuales.
- Se mantienen los importes personalizados y las incidencias aprobadas de disciplina/uniforme de las reglas existentes.
- Sin entradas evaluables no se concede un importe. Las marcaciones incompletas requieren revisión. El resultado del mes sigue siendo provisional hasta su cierre y liquidación.
- La preliquidación incluye una única línea mensual automática cuando corresponde. No se ejecutan pagos ni se alteran liquidaciones históricas.

## Interfaz

La página conserva el diseño del sistema y muestra mes, búsqueda, resumen y una tabla con colaborador, tardanzas, bono, estado y motivo. Se retiran los pasos manuales de registrar, enviar y aprobar puntualidad.

La vista quedó abierta sin filtros, con diez colaboradores reales: seis conservan el bono y cuatro están por evaluar. No se dejaron tardanzas ficticias. Las evidencias manuales históricas se conservan, pero no duplican el cálculo automático ni bloquean por sus borradores.

![Pantalla verificada](./ejecuciones/puntualidad-automatica-2026-10-14/pantalla.jpg)

## Verificación

- 29 pruebas de frontend correctas; una prueba opcional existente omitida.
- Prueba específica de importación Excel correcta: 09:05 conserva y 09:06 retira el bono, con rollback de todos los datos de prueba.
- 50 comprobaciones SQL correctas: límites, importes, ausencia de datos, corrección de tardanza, preliquidación sin duplicados, permisos de consulta y rechazo del registro manual.
- TypeScript y compilación de producción correctos. Vite mantiene advertencias de tamaño de paquetes existentes.
- Verificación DOM y captura de la página real completadas.

## Hallazgo pendiente

La prueba integral antigua de asistencia confirmó la pérdida del bono después del Excel, pero falló posteriormente en `usuario_pagos_sin_acceso_no_modifica_asistencia`: los permisos actuales permiten esa acción. Se conservaron sus expectativas y no se cambiaron permisos para forzar el resultado. Los datos de esa ejecución también se revirtieron.

## Despliegue

Funciones actualizadas en desarrollo y caché de PostgREST recargada. Sin cambios estructurales en tablas ni modificaciones de asistencias o pagos reales. El script `scripts/puntualidad-automatica.cjs` permite reproducir las verificaciones con rollback por defecto; `--deploy` confirma únicamente las definiciones de funciones.

## Ampliación: seguimiento mensual por colaborador

Se mantiene una única fila por colaborador del alcance autorizado, no una fila por marcación. La tabla añade horario programado, número de tardanzas, minutos tarde, descuento por tardanzas, cantidad y minutos de salidas anticipadas y su descuento. El bono se presenta separado: perderlo no convierte su importe en una segunda penalidad.

Las salidas anticipadas no tienen tolerancia y se calculan por minutos completos desde la salida programada hasta la real. Se reutiliza la tarifa personalizada por minuto vigente para la fecha de cada jornada. Los descuentos respetan los días laborables, calendario y excepción de cargos sin huellero del cálculo existente. Si falta tarifa se advierte, sin inventar un importe. Salir antes no se considera una tardanza de entrada ni retira por sí solo el bono mensual.

La preliquidación añade las salidas anticipadas como líneas de descuento de asistencia con clave propia y origen `MINUTOS_SALIDA_ANTICIPADA`, reutilizando la regla por minuto existente. Las tardanzas se recalculan desde las horas reales para que coincidan con la tolerancia universal, incluso para jornadas consolidadas previamente. No se alteran pagos ni liquidaciones históricas.

Verificación de la ampliación:

- 31 pruebas frontend correctas y una opcional omitida.
- 88 comprobaciones SQL correctas: dos tardanzas de 6 y 8 minutos suman 14, bono cero; salidas anticipadas de 1, 5 y 14 minutos; comparación de ambos descuentos con preliquidación; claves sin duplicados y consulta sin colaboradores repetidos.
- Compilación TypeScript/Vite correcta; persiste la advertencia de tamaño de paquetes.
- Funciones desplegadas en desarrollo. Todos los datos de las pruebas SQL se revirtieron.
- DOM verificado y página abierta con los diez colaboradores reales, sin filtros. Los datos actuales no tienen tardanzas ni salidas anticipadas; no se fabricaron registros persistentes para alterar esos resultados.

![Seguimiento mensual verificado](./ejecuciones/puntualidad-automatica-2026-10-14/seguimiento-mensual.png)
