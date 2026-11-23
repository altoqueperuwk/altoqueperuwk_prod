# Liquidaciones exclusiva de administración

La página `/compensaciones/liquidaciones` y el recurso de servidor `LIQUIDACIONES` requieren rol Administrador o superadministrador. Un permiso antiguo asignado a ATC, jefatura u otro perfil no sustituye esa condición. El frontend también impide montar la página y consultar sus datos para esos perfiles.

ATC conserva exclusivamente su resumen económico en `/compensaciones/mis-bonos-descuentos`, dentro de Bonos. La nueva ruta requiere una asignación propia activa y usa el recurso `MIS_BONOS`. Las consultas de descuento personal y el resumen mantienen el alcance PROPIO, sin aprobación ni pago. El enlace antiguo del resumen se redirige solo cuando el nuevo permiso está asignado.

SQL61 crea una opción de catálogo para el resumen y transfiere únicamente a ATC que ya tenía la consulta económica autorizada. Desactiva Liquidaciones para no administradores, conservando IDs e historial. No altera tablas, tarifas, eventos ni liquidaciones existentes.

Instalación: solo las funciones afectadas de 01 (`f_private_compensacion_atc_ruta_permitida`), 20 (`f_private_compensacion_contexto`), 52 (`f_get_compensacion_atc_descuentos`) y 59 (`f_private_compensacion_mis_bonos_datos`); después ejecutar 61 con actor administrativo activo. No ejecutar archivos grandes completos.

Ejecutor `liquidaciones-admin-development.cjs`: destino development obligatorio, respaldo de funciones y asignaciones, transacción con reversión de fixtures, comparación de todos los importes antes/después y comprobación de permisos y navegación. Sin `--apply-development` revierte todo. Aplicación en desarrollo: cuatro accesos de Liquidaciones retirados y dos accesos ATC transferidos al resumen; ocho verificaciones correctas. Producción sin cambios.
