# Configuración simple 04 — Penalidades efectivas y conservación al registrar

Fecha: 2026-10-04. Desarrollo exclusivamente. Entrega parcial de la simplificación global.

## Brecha corregida

El alta de una incidencia conservaba un snapshot parcial en datos.penalidad_tipo_snapshot, pero el resolver leía el catálogo actual para el descuento, bono y condición de descargo. La bandeja también mostraba importes del catálogo actual. Por tanto, un cambio de configuración podía modificar una incidencia pendiente y desalinear la lectura de un resultado aprobado.

Ahora el reporte nuevo conserva la penalidad completa que corresponde a su fecha en America/Lima. La aprobación/descargo usan esa captura. El catálogo y alta de penalidades ya no exigen una matriz PUBLICADA cuando existe un guardado efectivo con penalidades.

## Cambios SQL

- 17: ALTER TABLE tb_compensacion_configuracion_efectiva ADD COLUMN IF NOT EXISTS penalidades_snapshot jsonb, con CHECK array o NULL. Debajo del CREATE de la misma tabla. NULL distingue guardados anteriores sin esta captura. No se reconstruyen datos pasados.
- 22: f_post_compensacion_configuracion_guardar captura reglas y catálogo de penalidades en la misma transacción. Idempotencia compara ambos snapshots. Las penalidades nuevas se aplican desde el día siguiente en Lima, igual que tarifas. No crea historial adicional por repetir el mismo guardado sin cambios.
- 22: f_private_compensacion_penalidades_fecha selecciona captura efectiva; si no hay captura, conserva fallback histórico por matriz publicada. Un array vacío significa catálogo sin penalidades, no petición de fallback.
- 29: catálogo de responsables usa asignaciones activas sin exigir publicación; catálogo de penalidades consulta fuente efectiva por fecha y cargo. Mantiene permisos y disponibilidad de reportes entre sedes.
- 29: alta conserva to_jsonb completo del tipo de penalidad y política REGISTRO_V1. Fecha laboral y periodo de imputación usan America/Lima, no el huso de la sesión.
- 29: helper privado f_private_compensacion_incidencia_penalidad_registrada combina el catálogo con los campos capturados, que prevalecen. Valida que la captura corresponda al id de penalidad del reporte.
- 29: resolver/descargo consultan ese helper. Se conservan control de autoaprobación, descargo previo, duplicados, permisos y bloqueo de mes cerrado.
- 29: listado prioriza importes aprobados; si no existen, importes registrados; solo para datos ausentes usa catálogo. Un bono NULL explícito en captura no adquiere después un bono nuevo del catálogo.

Sin cambios de firmas RPC existentes, tabla tb_usuario, pagos, funciones externas a Compensaciones o exportaciones. Helpers sin ejecución directa para anon/authenticated. La consulta DROP final contiene solo las funciones afectadas de cada archivo y genera sentencias; no se ejecuta para eliminar funciones.

## Compatibilidad y límites

Reportes anteriores con snapshot parcial conservan los campos disponibles; condiciones que nunca se capturaron siguen usando el catálogo como fallback. No afirmar que existe un historial completo para todos los reportes antiguos. Reportes sin captura mantienen compatibilidad. Resultados aprobados existentes conservan sus importes de criterios_validacion_snapshot, aunque discrepen de la captura original de alta.

Jornadas/horarios, metas, fuentes de referidos adicionales, vistas de referencia e inicialización de catálogo editable sin borrador siguen pendientes. No retirar todavía la edición avanzada. El catálogo fuente continúa siendo el borrador de edición; no se requiere publicarlo para usar la captura efectiva.

## Verificación

Validación previa revertida: ejecuciones/CONFIG-SIMPLE-04-2026-10-04T12-20-34-610Z/resultado.json, 134 comprobaciones PostgreSQL. Incluye contratos/ACL, catálogo con origen BORRADOR, captura completa, mutación de catálogo que no altera la captura, dos tarifas, prohibición de autoaprobación, descargo capturado obligatorio, descuento/bono preservados, lectura consistente, límite de mes en otro huso, snapshot histórico parcial y bono nulo. Incluye regresión de CONFIG-SIMPLE-02/03 y B04.

Aplicación confirmada en desarrollo: ejecuciones/CONFIG-SIMPLE-04-2026-10-04T12-22-18-883Z/resultado.json, 134 comprobaciones, COMMIT de DDL tras revertir fixtures. Respaldo/rollback en esa misma carpeta; sin cambios de negocio permanentes.

El caso de descargo valida la condición requerida en el resolver; no constituye un recorrido de usuario completo de la RPC de descargo en navegador. Todas las fixtures, permisos temporales y cambios de datos se revierten antes de confirmar DDL.

Frontend: 25 pruebas aprobadas de servicio/configuración/parámetros y bandejas. Sin cambios de componentes en este bloque: el contrato de lectura sigue siendo compatible y sus importes ahora provienen de snapshots. Sin npm run build ni pruebas DOM nuevas.

## Aplicación y migración

Orden selectivo: ALTER del 17 → helper y guardado del 22 → helper de registro del 29 → catálogo/alta/lectura/descargo/resolver del 29. Requiere CONFIG-SIMPLE-03 y las dependencias 17–23 ya instaladas.

```powershell
node refactorizacion_compensaciones/scripts/aplicar-configuracion-simple-04.cjs <ruta_pg>
node refactorizacion_compensaciones/scripts/aplicar-configuracion-simple-04.cjs <ruta_pg> --apply-development
```

Lee únicamente el destino development autorizado en .env.example. Respalda cuerpos, firmas y ACL; rechaza diferencias ajenas al bloque. Reemplaza solo ocho funciones seleccionadas, preservando los permisos existentes; no ejecuta SQL completos ni semillas. El ALTER y las funciones se confirman en una única transacción después de revertir los datos de prueba. Se recarga PostgREST.

Cada ejecución genera baseline.json, rollback.sql y resultado.json. El rollback restaura las definiciones y retira helpers nuevos. Solo permite retirar la columna añadida cuando no hay capturas de penalidades: si ya hay guardados de negocio requiere recuperación de datos, sin borrar snapshots.

Producción: pendiente de autorización y preflight/respaldos del propio destino. No usar baseline de desarrollo ni cargar fixtures en producción.
