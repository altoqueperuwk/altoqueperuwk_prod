# Preparación de 600 operaciones BCP en desarrollo

Proyecto exclusivo: `ouehhtlrcvcixurgonrb`. Ruta: `/operaciones/bcp`.

## Alcance autorizado

- 300 operaciones para Hueso Cash S.A. (empresa 2, cuenta BCP 1).
- 300 operaciones para Capital Nova S.A. (empresa 5, cuenta BCP 4).
- Estado inicial Pendiente (3), sin marcar pagadas ni realizar transferencias.
- Códigos de operación de cuatro dígitos, elegidos evitando códigos existentes.
- DNIs activos existentes en `tb_cliente`; no se crean clientes ni se guardan sus documentos en este manifiesto.
- Montos de prueba variados: la generación usa S/100 a S/500; las dos operaciones iniciales por DOM fueron S/125 para Hueso y S/100 para Capital Nova.

## Método

Una operación por empresa se registró y verificó en el formulario del frontend local. Las restantes se preparan secuencialmente mediante `f_post_tb_operacion_proceso`, la misma función utilizada por ese formulario, con los parámetros y usuario de las operaciones iniciales. Cada llamada se comprueba y confirma en una transacción individual; un resultado con error provoca rollback, no éxito simulado.

No hay INSERT directo en tablas, modificación de funciones, cambios de frontend ni uso de producción. La conexión de preparación usa permisos de base de datos; por ello esta carga no valida RLS, permisos del usuario vía PostgREST ni el rendimiento de 600 envíos DOM. Tampoco constituye una prueba de estrés concurrente.

## Evidencia

`manifest.json` registra códigos, empresas, importes e IDs confirmados. Durante la carga su estado es `preparing`; solo pasa a `complete` después de verificar 300 filas por empresa, estado 3, códigos de cuatro dígitos y correspondencia con clientes existentes.

No borrar ni volver a insertar filas para repetir la carga. Si una solicitud queda con resultado incierto, conciliar primero por ID/código contra el manifiesto y la base; no reintentar a ciegas. No hay limpieza/eliminación de datos autorizada por este archivo.

Las pruebas posteriores de concurrencia deben medir solicitudes reales del frontend/API y conciliación de saldos, con los perfiles/sesiones que indique el usuario. Si requieren más saldo inicial o cambios de configuración, definir ese paso aparte: no se modifica la caja inicial para preparar estas operaciones pendientes.

## Resultado verificado

Carga completada y manifiesto en estado `complete`.

| Empresa | Operaciones | Códigos | Total depositado |
| --- | ---: | --- | ---: |
| Hueso Cash S.A. | 300 | 7000–7299 | S/89.200,00 |
| Capital Nova S.A. | 300 | 7300–7599 | S/89.175,00 |

Las 600 filas se verificaron contra sus IDs: estado Pendiente (3), 300 códigos distintos por empresa, códigos de cuatro dígitos y DNIs presentes en `tb_cliente`. Tras recargar el frontend, el DOM mostró ambos contadores en 300 y filas pendientes de Capital Nova. La captura `600-operaciones-bcp.jpg` conserva esa evidencia. La tabla virtualizada no muestra las 300 filas simultáneamente; la validación íntegra se realizó en BD.
