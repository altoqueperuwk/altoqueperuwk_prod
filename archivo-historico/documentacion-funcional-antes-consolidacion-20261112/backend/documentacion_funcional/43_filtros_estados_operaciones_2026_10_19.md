# Filtros de estados — despliegue puntual 19/10/2026

## Alcance autorizado

Modificar y compilar exclusivamente las cinco funciones indicadas por el usuario. No ejecutar archivos SQL completos, DROP FUNCTION, cambios de tablas, índices ni build frontend.

## Regla aplicada

- `f_get_tb_ruta_operacion_kpi_operaciones_v2`: excluir estado 10 por ID; limitar operaciones con tipo EFECTIVIZACION a IDs 3/4. Mantener reglas de otros servicios y retenciones de la definición vigente de producción.
- `f_get_tb_ruta_operacion_gastos_salida_v2`: misma elegibilidad de Efectivización; identificar Pagado por ID 4. Mantener excepción PROCESADO de Pago Deuda.
- `f_get_tb_operacion_asistida_bandeja`: consulta ordinaria POS/Link Pago admite IDs 3/4; consulta explícita Eliminado admite ID 10. Resolver el filtro solicitado Pendiente/Pagado/Eliminado por ID. Otros nombres solicitados no devuelven filas.
- `f_get_tb_pago_deuda_match_flags_lote`: evaluar únicamente orígenes con IDs 3/4; excluir candidatos con ID 10. Conservar la condición PROCESADO de los candidatos de Pago Deuda.
- `f_get_tb_operacion_retencion_bandeja_badges`: excluir ID 10; limitar Efectivización a IDs 3/4; contador de pendientes de Efectivización usa ID 3. Mantener las reglas de otros contadores.

No se modificó `f_get_tb_operacion_bandeja_unificada`: no estaba incluida en la lista autorizada de esta solicitud. Este despliegue no sustituye todos los filtros por nombre dentro de los cálculos; agrega elegibilidad numérica y cambia las comparaciones descritas.

## Despliegue confirmado

1. Copia previa de las cinco definiciones reales en `C:/Users/Lenovo/AppData/Local/Temp/codex-estados-prod-20261019-backup.sql` (fuera del repositorio).
2. Parche construido sobre esas definiciones, sin publicar diferencias ajenas de los archivos locales.
3. Verificación de que cada definición seguía igual que en la lectura previa antes de reemplazarla.
4. Cinco `CREATE OR REPLACE FUNCTION` dentro de una transacción, COMMIT confirmado.
5. `NOTIFY pgrst, 'reload schema'` enviado en esa transacción.
6. Sin DROP ejecutados, sin cambios de permisos, sin cambios de datos.

## Verificación

Pruebas básicas completadas contra producción:

| Función | Entrada de prueba | Resultado | Tiempo cliente |
| --- | --- | --- | --- |
| match flags lote | array vacío | 0 filas | 3068 ms |
| asistida bandeja | ruta inexistente | 0 filas | 485 ms |
| KPI operaciones | ruta inexistente | 0 filas | 1130 ms |
| gastos salida | ruta inexistente | 0 | 2645 ms |
| retención badges | ruta inexistente | 5 contadores | 551 ms |

Estas pruebas no validan saldos reales, permisos por perfil, contenido de bandejas ni mejora de rendimiento bajo carga. No dar el incidente de lentitud por resuelto con esta evidencia.

Los archivos locales preservan cambios preexistentes; no usarlos completos como paquete de despliegue de este parche.
