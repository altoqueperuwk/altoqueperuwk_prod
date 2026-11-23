# Seguridad integral ATC · NO CERRADA

Ivonne y Nicolle · comprobaciones sobre backend instalado, API HTTP y DOM real.

## Resultado

244 comprobaciones backend/API: 236 correctas, 8 fallidas. Los fallos repetidos por perfil/canal representan tres problemas de autorización. Además: 32 tests de interfaz/comprobante correctos en 6 archivos.

## Hallazgos

- CRÍTICO: f_patch_tb_usuario sigue siendo ejecutable por authenticated, SECURITY DEFINER y sin comprobación del actor. Ambas asesoras pudieron hacer un UPDATE sin cambios sobre la otra cuenta. El catálogo confirma que acepta id_rol y flag_super_admin. Riesgo de escalamiento inferido del código instalado; NO se cambió ningún rol, contraseña ni privilegio.

- ALTO: f_get_tb_usuario devuelve el catálogo completo (30 usuarios) a ambas asesoras. Confirmado por sesiones HTTP reales, sin guardar el contenido devuelto.

- ALTO: f_get_tb_permiso_usuario permite consultar permisos de la otra asesora. /sistema/permiso-usuario muestra usuarios y el editor de permisos desde ATC. El botón Guardar está habilitado, aunque las llamadas de asignación y suplantación de id_usuario_registra sí se rechazan en el backend.

## Matriz

| Área | Resultado | Evidencia |
|---|---|---|
| Fichas, asignaciones, cuentas y asistencia | PASS | Consulta propia y rechazo/vacío para IDs ajenos. |
| Llamadas, referidos, tarjetas, propuestas y TikTok | PASS | Detalle, edición, envío y registro para otra beneficiaria rechazados. |
| Incidencias y descargos | PASS | Sin acceso a casos ajenos donde no participan; el responsable ajeno no puede ser suplantado. |
| Sueldos e historial de pagos | PASS · fixtures | Liquidaciones sintéticas aisladas por ID; no hay sueldos reales disponibles. |
| Aprobar, calcular, pagar, liberar, reportes y cierres | PASS | RPC administrativas de compensaciones probadas rechazadas en ambos perfiles. |
| Storage TikTok / descarga HTTP | PASS · parcial | Imagen real de Ivonne: HTTP 200 propio; firma y descarga rechazadas para Nicolle. |
| Catálogo de usuarios y permisos | FAIL | Consultas administrativas expuestas a ambos perfiles ATC. |
| Edición heredada de usuarios | FAIL · crítico | RPC instalada permite UPDATE sin cambios sobre otra cuenta, sin control del actor. |

## Alcance y límites

- No es una certificación de todas las rutas ni una auditoría de penetración completa. El cierre está bloqueado por los fallos encontrados.

- No existen liquidaciones reales: se usaron fixtures CALCULADA/APROBADA de enero 2098 y eventos de prueba con IDs negativos dentro de ROLLBACK. No se emitió ni descargó un comprobante de sueldo real. Los 32 tests de interfaz/comprobante usan servicios simulados.

- Solo hay una imagen real, de Ivonne. La descarga de imagen propia de Nicolle queda pendiente hasta disponer de una evidencia suya; el sentido Nicolle → Ivonne sí se probó por HTTP.

- Las URLs firmadas son enlaces portadores con duración de 15 minutos en la app. No se garantiza que una URL ya compartida deje de funcionar al cerrar sesión; no se guardaron URLs ni tokens en el informe.

- Los buscadores de operaciones pagadas por DNI/código son una excepción funcional autorizada para reclamar atenciones. No se deben confundir con las tablas de atenciones/bonos personales; su minimización y protección contra enumeración requieren una revisión específica.

- Solo se probó desarrollo. No se inspeccionó ni modificó producción, no se desplegaron funciones y no se guardaron operaciones nuevas desde el navegador.

## Evidencias

- [Ivonne · operación propia](01-ivonne-safetypay.jpg) · [DOM](01-ivonne-safetypay.dom.txt): Registro real visible únicamente en la tabla de Ivonne.
- [Ivonne · Mis atenciones](02-ivonne-atenciones.jpg) · [DOM](02-ivonne-atenciones.dom.txt): Tabla sin acciones administrativas de liberación.
- [Ivonne · evidencia privada](03-ivonne-evidencia-propia.jpg) · [DOM](03-ivonne-evidencia-propia.dom.txt): Detalle y visor de imagen propios; sin aprobar o rechazar.
- [FALLO · ruta administrativa accesible](04-ivonne-ruta-admin-expuesta.jpg) · [DOM](04-ivonne-ruta-admin-expuesta.dom.txt): Acceso directo a Sistema / Permisos de Usuario desde ATC.
- [FALLO · editor administrativo visible](05-ivonne-editor-admin.jpg) · [DOM](05-ivonne-editor-admin.dom.txt): Guardar Permisos está habilitado; NO se presionó. La RPC de asignación sí deniega.
- [Nicolle · TikTok aislado](06-nicolle-tiktok-aislado.jpg) · [DOM](06-nicolle-tiktok-aislado.dom.txt): No muestra el registro ni la imagen de Ivonne después del cambio de sesión.
- [Nicolle · SafetyPay aislado](07-nicolle-safetypay-aislado.jpg) · [DOM](07-nicolle-safetypay-aislado.dom.txt): No aparece la operación de Ivonne. Identidad de Nicolle visible.
- [Nicolle · configuración bloqueada](08-nicolle-configuracion-403.jpg) · [DOM](08-nicolle-configuracion-403.dom.txt): La ruta protegida de Compensaciones devuelve 403 correctamente.
- [FALLO · Nicolle también accede a usuarios](09-nicolle-ruta-admin-expuesta.jpg) · [DOM](09-nicolle-ruta-admin-expuesta.dom.txt): La ausencia de Sistema en el menú no impide abrir la ruta directamente.

## Reproducción

Scripts auditar.cjs, probar-aislamiento.cjs, probar-registros.cjs, probar-storage.cjs y verificar-catalogo.cjs. Reciben la ruta local de pg como primer argumento. El helper exige DATABASE_ENVIRONMENT=development. No usar runners antiguos que instalan funciones para esta auditoría del estado real.

Resultados: resultados.json, registros-resultados.json, storage-resultados.json, catalogo-seguridad.json. No contienen contraseñas ni tokens.

Pruebas de componentes: liquidaciones-page.test.tsx, comprobante-sueldo.test.ts, incidencia-atc.test.tsx, evidencia-popup-atc.test.tsx, atenciones-page.test.tsx y router-provider.test.tsx (vitest run: 6 archivos, 32 tests).

## Integridad

Transacciones revertidas: true. Filas temporales restantes: {"eventos":0,"liquidaciones":0,"periodos":0}. Sesión de Ivonne restaurada; galería dejada abierta.

## Próximo paso

Restringir la RPC heredada de edición de usuarios; autorizar consultas de usuarios/permisos según actor y destino; proteger la ruta administrativa antes de cargar datos. Reejecutar esta misma matriz y después completar comprobante real y evidencia propia de Nicolle. No se aplicaron correcciones funcionales en esta fase de pruebas.
