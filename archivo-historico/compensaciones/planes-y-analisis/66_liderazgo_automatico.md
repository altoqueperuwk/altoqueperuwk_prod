# Equipo puntual: bono de liderazgo automático

## Regla implementada

Esquema 12, página 3: por cada subordinado que obtuvo puntualidad y disciplina el mes anterior. No exige que todo el equipo cumpla. Tarifa tomada de la regla efectiva del jefe (semilla S/30), sin importe introducido manualmente.

- Equipo explícito con vigencia mensual; no se deduce de sede o rol.
- Fuente confirmada: liquidación anterior APROBADA, PAGO_PARCIAL o PAGADA, no anulada ni reemplazada, con concepto BONO_PUNTUALIDAD positivo. Una simulación provisional no acredita haber ganado el bono.
- La consulta no crea premios, sueldos ni pagos. El cálculo del sueldo incorpora una sola línea LIDERAZGO:mes:jefe, con snapshot del equipo, relaciones y liquidaciones fuente.
- Sin equipo, tarifa o sueldo fuente confirmado: importe por confirmar y bloqueo de preliquidación de liderazgo. No se confunde con S/0 ganado.
- Los registros manuales anteriores no se borran: bloquean la automatización de ese jefe/mes para evitar doble pago y requieren conciliación explícita.
- Configuración de equipo solo por administrador. Jefatura consulta únicamente su propia ficha/equipo. ATC no tiene acceso.
- La configuración bloquea autoasignación, vigencias solapadas y modificaciones que afecten sueldos de jefatura ya aprobados. RLS y revocación de acceso directo a tablas e historial.

## Estado en desarrollo

Funciones y tabla instaladas el 23/10/2026. No se crearon equipos reales ni premios/pagos persistidos. Es necesario que administración configure las dependencias reales antes de obtener importes en la sesión. La nueva pantalla sustituye el formulario de evidencia por consulta, filtros y configuración laboral del equipo.

## Verificación

- Ejecutor PostgreSQL con guard development y rollback: diciembre/enero, dos elegibles de tres = S/60, candidato sin bono no suma, consulta idempotente, fuente faltante produce pendiente, simulador incorpora una sola línea, autoasignación y solapamiento denegados, escritura manual denegada, ATC y acceso directo a tabla denegados.
- Fixtures en meses 2090-12/2091-01 revertidos completamente; sin alterar asistencias ni sueldos reales.
- 12 pruebas unitarias aprobadas: consulta y ausencia de registro manual, fuente pendiente, alcance de controles de jefatura, configuración explícita, guardado laboral y errores, ruta sin formulario genérico.
- DOM administrador: consulta real de octubre usa septiembre, tarifa S/30, equipo inicialmente sin configurar y bono por confirmar. Abrir/cancelar configuración no escribe.
- La ampliación a la suite general `tablas-operativas.test.tsx` quedó sin resultado y se interrumpió; no se cuenta como aprobada. Las 12 pruebas específicas y la prueba PostgreSQL de esta entrega sí finalizaron correctamente.

## Despliegue y límites

1. Tabla e historial de equipo en 17 (solo ese bloque en actualización; no ejecutar semillas sobre configuraciones vigentes).
2. Funciones de 29.compensaciones_liderazgo_automatico.sql, después de 22 y antes del simulador de 30.
3. Contexto de evento de 20 y simulador de 30 actualizados.
4. Frontend.

El registro contable/confirmación/pago del sueldo conserva el flujo de aprobación existente. Esta entrega no ejecuta pagos. Producción no modificada.
