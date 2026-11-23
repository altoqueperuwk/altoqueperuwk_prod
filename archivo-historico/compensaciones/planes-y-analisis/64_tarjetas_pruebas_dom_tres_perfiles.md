# Tarjetas erróneas: pruebas DOM con tres perfiles

Fecha: 10/10/2026. Entorno: desarrollo, proyecto Supabase ouehhtlrcvcixurgonrb.
Ruta: http://localhost:5173/compensaciones/tarjetas-erroneas

Se utilizaron datos ficticios identificados como QA, sin modificar registros reales.

## Resultados

| Perfil | Caso | Resultado observado |
| --- | --- | --- |
| Atención al cliente, atc_ivonne | Registrar tarjeta | Correcto: mensaje «Tarjeta guardada. Pendiente de aprobación.», fila pendiente y KPI actualizado. Se crearon los eventos QA 303 y 304. |
| Atención al cliente, atc_ivonne | Acciones de revisión | No aparecen botones Aprobar ni Rechazar, conforme al flujo esperado. |
| Jefatura, jefe_lince | Registrar tarjeta propia | Bloqueado: «No hay una tarifa aplicable para registrar esta evidencia». El formulario está habilitado, pero el servidor rechaza el registro. No se creó un evento. |
| Jefatura, jefe_lince | Aprobar tarjeta registrada por ATC | Correcto: evento QA 303 aprobado, bono S/ 10.00 y KPI actualizado, consistente con el ejemplo legacy. |
| Administrador | Registrar tarjeta propia | Bloqueado: formulario deshabilitado con «Tu usuario no tiene un colaborador activo asociado. Solicita que vinculen tu cuenta.». |
| Administrador | Rechazar sin motivo | Validación correcta: «Ingresa el motivo del rechazo». |
| Administrador | Rechazar con motivo | Correcto: evento QA 304 rechazado y KPI actualizado. |

La aprobación como administrador no se ejecutó en esta sesión; la aprobación comprobada por DOM fue la de jefatura. No se afirma cobertura de todos los escenarios de alcance entre sedes.

## Bloqueos pendientes

1. Revisar la tarifa vigente aplicable al registro de tarjetas por jefatura. El error no es el anterior bloqueo de acceso EVIDENCIAS; ocurre al resolver la tarifa.
2. Definir/vincular la ficha de colaborador real del administrador si debe registrar tarjetas propias y recibir bonos. No se creó una ficha ficticia ni se cambiaron roles o permisos.

## Trazabilidad y limpieza

- QA 303: aprobado durante la prueba; posteriormente ANULADO, sin importe aprobado ni cálculo monetario activo. Se comprobó que no estaba incluido en liquidaciones antes de la limpieza.
- Se preservó el historial original y se agregó una revisión QA_LIMPIEZA_DESARROLLO con decisión ANULADO y explicación de la limpieza.
- QA 304: permanece RECHAZADO, sin importe aprobado, como evidencia del caso administrativo.
- El intento fallido de jefatura no dejó una fila persistida. Un diagnóstico adicional de la llamada RPC se ejecutó dentro de una transacción revertida y confirmó el error de tarifa.
- No se eliminaron registros ni se modificaron funciones SQL o código de aplicación en esta sesión de pruebas.
- Verificación final tras recargar el DOM como administrador: pendientes 0, aprobadas 0, rechazadas 1; QA 303 Anulado y QA 304 Rechazado.

## Conclusión

El registro de ATC, la aprobación de jefatura y el rechazo del administrador funcionan. No todos los perfiles pueden registrar todavía: permanecen los dos bloqueos indicados. La pestaña queda abierta como administrador para inspeccionar los resultados.
