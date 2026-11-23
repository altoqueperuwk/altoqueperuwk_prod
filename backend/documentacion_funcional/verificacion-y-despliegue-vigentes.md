# Verificación y Despliegue — Guía Vigente

Corte12/11/2026. Esta actualización es solo documental: no ejecuta tests de aplicación, SQL, instalaciones, pagos ni cierres. Una ruta o función encontrada no demuestra que esté instalada ni autorizada en un ambiente remoto.

## Qué verificar por cambio

| Cambio | Comprobación pertinente |
| --- | --- |
| Texto/estilo reversible | Composición y formato de la pantalla solicitada; no inventar pruebas que repitan clases. |
| Formulario/servicio | Validación, contrato, concurrencia/respuestas tardías, errores y alcance. |
| Operación/caja | Fuente/estado/transacción, saldo, movimientos/KPI, reversa y cierre; fixtures de desarrollo con rollback. |
| Permisos | Identidad real, rol/cargo/sede vigentes, acceso a RPC y aislamiento; ocultar menú no prueba seguridad. |
| Función SQL | Firma, cuerpo/ACL instalados y dependencias; modificar solo las funciones afectadas. |
| Reporte | Mismas fuentes, filtros y clasificaciones que bandejas; paridad Excel/PDF y snapshots históricos. |
| Compensaciones | Separar registro, requisito, aprobación por consecuencia, liquidación, registro de pago y cierre. |

## Ubicaciones activas

Las pruebas están en src y backend/backend_pruebas. Los ejecutores están en scripts y refactorizacion_compensaciones/scripts. Hay pruebas que leen fixtures y resultados de ejecuciones anteriores; no archivar esas dependencias sin adaptar el consumidor.

Leer cada ejecutor antes de usarlo: algunos flags instalan funciones o conservan fixtures. Los nombres development/prod y los permisos de menú no reemplazan la comprobación de identidad real del destino. No usar un ejecutor antiguo como receta universal de instalación.

Los scripts de migración de octubre conservan huellas y guardas para sus versiones de origen. No deben aplicarse indiscriminadamente a una base posterior.

## Reglas SQL del proyecto

Seguir AGENTS.md: evolución estructural debajo de la tabla en su archivo, tablas→funciones→consulta informativa DROP al final. La consulta que genera DROP no es una instrucción para ejecutar sus resultados. Conservar firmas, ACL, SECURITY DEFINER/search_path cuando corresponda y validación de identidad del contrato. No conceder EXECUTE de helpers privados para resolver una pantalla.

No reinstalar archivos maestros enteros para un parche aislado: contienen declaraciones repetidas, DDL y sentencias administrativas. El [índice SQL](../backend_implementacion/00.indice_backend_implementacion.md) identifica evoluciones locales; resolver firma/sobrecarga/cuerpo reales antes de instalar.

## Evidencia y límites

Guardar fecha, ambiente, alcance, resultado y si hubo rollback/commit. Una prueba con fixtures no certifica fuentes auténticas Pancake ni operaciones productivas. Los informes históricos mantienen su resultado original; actualizar su Markdown no vuelve a ejecutar sus verificaciones.

Los archivos históricos se abren solo de manera puntual. No explorar archivo-historico como contexto inicial. Los fixtures persistentes solicitados por el usuario no se eliminan ni aprueban automáticamente. Para revisar otro perfil en navegador, el usuario inicia sesión y avisa; no buscar contraseñas ni credenciales.

Esta revisión solo modifica Markdown. Los inventarios JSON y sus hashes mantienen su generación anterior; regenerarlos requiere una tarea aparte si se necesita volver a certificar esos hashes. La validación documental actual comprueba fuentes/enlaces y clasificaciones, sin atribuirse pruebas de aplicación o DB.
