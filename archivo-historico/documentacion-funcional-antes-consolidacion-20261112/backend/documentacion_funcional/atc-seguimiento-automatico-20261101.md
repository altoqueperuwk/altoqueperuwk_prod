# Seguimiento Automático ATC

Implementación local del segundo bloque. No se conectó ni modificó una base remota. El motor evalúa derechos provisionales; **no aprueba beneficios, no liquida, no paga y no mueve Caja**.

## Flujo

1. Alta/edición del cliente, operación, comisión de Pago Deuda, anulación, asistencia o evidencia invalida el seguimiento de los periodos afectados.
2. El trigger agrega invalidaciones privadas inmutables por mes/colaborador ATC. El consumidor agrupa los eventos del lote y evalúa una vez cada par. No ejecuta el motor ni actualiza las filas de trabajo del consumidor dentro del pago bancario.
3. El proceso periódico consume lotes acotados, utiliza el simulador económico existente y conserva resultado, revisión y huella. Repetir una tarea no genera otra comisión ni una liquidación.
4. Dashboard puede reutilizar el resultado reciente mediante el helper privado de consulta. Si está pendiente/desactualizado, conserva lectura compatible del motor, sin encolar ni escribir al abrir una página.
5. Recuperación periódica vuelve a evaluar periodos abiertos, incluidos vencimientos sin una nueva operación. No hace falta mantener una página abierta.
6. Un periodo o una liquidación aprobados no se reescriben. Cambios posteriores conservan el resultado congelado y señalan revisión para el procedimiento administrativo de ajuste existente.

Las reglas de importe, siete días, primera operación, General/LIVE y Pago Deuda siguen en 30/57/58/74. El worker no contiene otra tarifa ni copia el algoritmo de comisiones. El cobro de comisión en un mes distinto invalida también el mes de alta del cliente.

## Seguridad y Consistencia

- Invalidaciones, cola, resultado e historial con RLS y sin permisos de tabla para usuarios de aplicación. Helpers sin EXECUTE para PUBLIC/anon/authenticated. Solo `service_role` recibe el ciclo; la cuenta propietaria de migraciones puede programarlo.
- Nada de JWT falsos o impersonación del empleado. Se llama al motor privado con IDs resueltos de las fuentes; no se llama a RPC de usuario bajo una identidad artificial.
- El consumidor puede retener sus propias filas de cola hasta confirmar el lote, pero la captura bancaria solo inserta invalidaciones nuevas y no toca esas filas. Advisory lock por tarea evita dos consumidores del mismo par. Solo se reconocen los IDs de eventos visibles capturados antes del cálculo; no se usa max(id) como watermark, porque una transacción antigua podría confirmar tarde. Nuevos eventos pendientes impiden usar la caché.
- El periodo tiene bloqueo compartido durante la evaluación y se comprueban de nuevo cierre/aprobación antes de publicar. Así se conserva el snapshot previo si un intercalado cambia el estado. Todos los motivos del lote se conservan: cerrar y anular dentro de una misma transacción sigue solicitando revisión.
- Errores conservan tarea y aplican espera progresiva de 5–300 segundos. Solo se guarda SQLSTATE, no mensajes con datos personales. Un fallo no se sustituye por cero.
- Resultado reutilizable durante un máximo de 60 segundos y solo sin invalidación pendiente. La evaluación periódica es eventualmente consistente; no promete actualización instantánea de todas las pantallas.
- La recuperación está acotada por lote, rota según fecha de evaluación y no crea periodos automáticamente. Un periodo inexistente conserva tarea con P0002 para resolver configuración.

## Instalación y Activación Pendientes

1. Comparar la versión real del motor 30 y sus dependencias. Instalar primero los parches del bloque anterior, especialmente 57/58/73/74. Evitar reinstalar scripts base completos que recrean historia.
2. Respaldar definiciones/ACL y contrastar las doce tablas fuente indicadas por el script. Ejecutar 75 en una transacción en staging. Crea cuatro tablas privadas, índices de pendientes y triggers AFTER; no cambia estructura de tablas bancarias existentes.
3. Aplicar el contrato de Dashboard 76, que utiliza el helper cuando existe. Mantener lectura compatible si aún no se instaló 75; esa compatibilidad no significa worker activo.
4. Ejecutar pruebas funcionales sobre el esquema completo de staging; medir el coste de lotes, recuperación, fuentes pesadas y contención antes de activar.
5. Habilitar la programación una sola vez desde una cuenta autorizada. **Este documento no ejecuta ni instala pg_cron**. Si la extensión no está disponible, usar el scheduler institucional con credencial de servicio protegida y ejecutar únicamente el ciclo; nunca una clave de servicio en el navegador.

Ejemplo OPT-IN para una base que ya tiene pg_cron, tras validar la carga:

```sql
DO $$
BEGIN
  IF to_regclass('cron.job') IS NULL THEN
    RAISE EXCEPTION 'pg_cron no disponible; activar scheduler autorizado';
  END IF;
  IF NOT EXISTS(SELECT 1 FROM cron.job WHERE jobname='compensaciones-atc-seguimiento') THEN
    PERFORM cron.schedule('compensaciones-atc-seguimiento','* * * * *',
      'SELECT public.f_private_compensacion_seguimiento_ciclo(25);');
  ELSE
    RAISE NOTICE 'Job existente: comprobar propietario, frecuencia y comando antes de modificar';
  END IF;
END;
$$;
```

Comprobar que el job existente esté activo, tenga el propietario esperado y el comando correcto; no interpretar el NOTICE como activación comprobada. Ajustar frecuencia/lote solo tras medir. Supervisar `cron.job_run_details` y la cola, sin publicar datos de nómina.

6. Verificar un pago ficticio en staging, su revisión en cola, consumo por scheduler y lectura de Dashboard. Probar Pago Deuda hasta comisión y anulación posterior. No generar pagos reales para una prueba.
7. Noviembre no estaba configurado en la consulta del bloque anterior. Administración debe preparar el periodo mediante su flujo; el worker no lo crea para eludir ese control.

## Pausa y Reversión

Desactivar primero el job autorizado. Ante incidencia en la captura bancaria, retirar únicamente los triggers `trg_compensacion_seguimiento` creados por 75 dentro de una migración revisada; conservar cola, resultados e historial. La consulta de Dashboard puede volver al motor compatible. No borrar pagos, clientes o nóminas ni ejecutar los DROP generados como una reversión automática.

## Pruebas Ejecutadas y Límites

`node --test backend/backend_pruebas/75.seguimiento-automatico.test.mjs`: pruebas en PostgreSQL embebido, sin red, con helper 57 real y motor económico acotado de prueba. Verifican evento por pago sin UI, comisión única, recuperación, lote idempotente, reversas, congelación, cambio de mes, errores/backoff, lectura sin escritura y ACL. Los intercalados controlados de cierre/cálculo y procesamiento/anulación no equivalen a conexiones concurrentes reales.

No prueba el motor completo 30, el scheduler de un servidor, p95 productivo ni carreras entre conexiones PostgreSQL independientes. Esas validaciones siguen pendientes de staging. Las pruebas de dominio del bloque anterior cubren por separado la ventana de 168 horas y Pago Deuda; no se afirma validación end-to-end remota.

[75.compensaciones_seguimiento_automatico.sql](../backend_implementacion/75.compensaciones_seguimiento_automatico.sql)

- f_private_compensacion_seguimiento_encolar
- f_private_compensacion_seguimiento_evento
- f_private_compensacion_seguimiento_recuperar
- f_private_compensacion_seguimiento_procesar
- f_private_compensacion_seguimiento_ciclo
- f_private_compensacion_seguimiento_consultar

Crea invalidaciones, cola, resultados e historial privados, triggers, consumo con reintentos y consulta compatible del seguimiento. Nuevos CREATE TABLE/INDEX/TRIGGER, RLS y permisos; sin ALTER estructural de fuentes ni DROP COLUMN. El DROP TRIGGER es de reinstalación idempotente; el generador final de DROP FUNCTION solo produce texto.
