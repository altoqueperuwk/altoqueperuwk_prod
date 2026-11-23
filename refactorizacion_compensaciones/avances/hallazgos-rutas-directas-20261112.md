# Hallazgos: Rutas Directas y Nombres Finales

12/11/2026, America/Lima. Frontend local y SQL112/113 instalados exclusivamente en desarrollo. No se modificó producción ni se generaron reportes económicos reales.

## Resultado

- Retirada Auditoría Activa del Equipo del menú/Centro y acceso de Jefatura. Auditoría de Pagos conserva su ruta/permisos en otros perfiles.
- Mal Flujo SafetyPay: /compensaciones/mal-flujo-safetypay.
- Conversación al Aire: /compensaciones/conversacion-al-aire.
- Error en Registro o Código: /compensaciones/error-registro-codigo.
- Menú, Centro, título principal y breadcrumb comparten nombres. Los enlaces anidados antiguos redirigen, exigiendo permiso de destino. Una ruta antigua sin permiso nuevo no concede acceso.
- Los permisos de las tres capturas conservaron sus IDs, usuarios y estados. Se inactivó únicamente el acceso antiguo a auditoria-activa de jefes ordinarios mediante la RPC auditada de permisos.

## SQL y verificación

SQL113 adapta política, contexto compartido, clasificación sin evidencia de casos históricos/nuevos y RPC de alta/envío. No agrega ni modifica tablas, tarifas o datos de hallazgos. Incluye DML de menú/permisos y consulta DROP informativa.

SQL112 era requisito pendiente: se instaló antes de SQL113 dentro de la misma transacción para mantener la decisión de capturas sin Evidencia. La prueba previa revirtió todos los cambios. [Instalación y ocho grupos de comprobaciones](../ejecuciones/hallazgos-rutas-directas-2026-11-12T12-57-06-625Z/resultado.json). Se verificó una cuenta Jefe con permiso vigente: navegación sin entrada anterior y catálogo accesible después de retirarla. Se comprobaron reaplicación, conservación de IDs/asignaciones y permisos de otros perfiles. Copia de definiciones/ACL previas en la misma carpeta.

[Comprobación posterior al COMMIT](../ejecuciones/hallazgos-rutas-directas-2026-11-12T12-57-06-625Z/postinstalacion.json): ocho cuerpos de función coinciden con SQL112/113; el helper privado no es ejecutable por authenticated ni anon.

Frontend: 78 pruebas aprobadas en cinco archivos (política, guard/aliases, menú, Centro y formulario). npm run build correcto, advertencia existente de bundles grandes. DOM autenticado: las tres rutas directas, título y formulario; menú Control contiene solo las tres opciones; Centro muestra 13 opciones. [Captura del menú](../../tmp/hallazgos-menu-rutas-20261112.png).

## Límites

No se creó un hallazgo ni se aprobaron penalidades/comisiones para comprobar este cambio de navegación. La aceptación integral de alta/envío/resolución y liquidación por consecuencia sigue pendiente. No se modificó producción. Los scripts anteriores SQL111/112 son históricos: para instalar selectivamente o retomar, consultar contexto-actual y comparar definiciones/ACL vigentes.
