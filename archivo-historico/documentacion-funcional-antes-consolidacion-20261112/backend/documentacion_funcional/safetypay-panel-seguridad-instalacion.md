# SafetyPay: instalación acotada de seguridad del panel

Fuente única del cambio SQL: `backend/backend_implementacion/53.compensaciones_safetypay_panel_sede.sql`.
Este documento prepara una instalación; no acredita ejecución ni despliegue remoto.

## Contrato de seguridad

- `PROPIO`: ATC activo, colaborador activo propio y permiso vigente del menú. Filas, campos de detalle incluidos en cada fila, búsquedas, total, duplicados, bancos, códigos, ranking y todas las páginas usadas por Excel contienen solo operaciones del usuario de sesión, dentro de la sede comercial asignada en el mes.
- `meta`: conserva el evaluador económico de sede existente. Solo se proyectan objetivo, acumulado, porcentaje, operaciones, herencia y periodo de origen; no se devuelven miembros ni identidades de terceros. Los filtros de tabla no modifican esta meta mensual.
- `SEDE`: Jefatura autorizada, con sede explícita del contexto validado y cargo vigente por el control existente. No incluye otras sedes.
- `GLOBAL`: administrador o usuario con `flag_super_admin` validado por el contexto central. Puede consultar registros de todas las sedes comerciales incluso sin ficha/asignación personal. El JSON declara `alcance=GLOBAL`, `sede=Todas las Sedes`; no inventa una meta ni un bono global.
- Alcance ausente/desconocido o incompatible con el perfil: denegado. ATC sin asignación mensual: `SIN_ASIGNACION`, sin filas ni ranking.
- Tarjeta: se eliminan separadores y se conservan como máximo los cuatro últimos dígitos **antes** de construir el CTE consultable. Se conservan ceros iniciales; vacío queda `null`. Búsqueda y JSON usan ese valor; orden/paginación usan fecha/id. No se devuelven PAN ni snapshots completos de operaciones.
- Los dos helpers privados no tienen `EXECUTE` para `PUBLIC`, `anon` ni `authenticated`; la RPC del panel está autorizada para `authenticated` y vuelve a comprobar la sesión.

El campo `puede_modificar` sigue exigiendo propietario y estado pendiente sin procesamiento/cierre. Este cambio no modifica el registro, edición, borrado ni las fórmulas económicas.

## Funciones afectadas y dependencias

1. Nueva: `public.f_private_compensacion_safetypay_panel_contexto()`.
2. Actualizada: `public.f_private_compensacion_atc_safetypay_filas(date)`; conserva firma y columnas.
3. Actualizada: `public.f_get_compensacion_atc_safetypay_panel(date,text,text,text,boolean,integer,integer,date,date)`; conserva sus parámetros y añade `alcance` al JSON.

Se necesitan las versiones ya instaladas del contexto central de 20, del evaluador de metas, del control de usuario SafetyPay de 48 y del resumen de chats de 70. Verificar sus definiciones/permisos en el entorno destino antes de instalar. No instalar ni modificar 54 u otros SQL para aplicar este parche.

La función `f_post_compensacion_atc_safetypay_codigo` sigue en el archivo 53, sin cambios. La preparación siguiente la excluye junto con sus ACL. No hay `ALTER TABLE`, `DROP COLUMN` ni migración de datos. Se conserva el `DROP FUNCTION IF EXISTS` de compatibilidad para la firma antigua de siete argumentos del panel: evita que una sobrecarga antigua quede accesible.

## Prueba local reproducible

Desde la raíz del repositorio:

```powershell
node --test backend/backend_pruebas/safetypay-panel-seguridad.test.mjs
```

Usa PGlite en memoria, sin red, variables de conexión ni credenciales. Reutiliza la ubicación del runtime del test existente `67.facturacion_auditoria.test.mjs`:
`$env:TEMP/codex-facturacion-auditoria-test/node_modules/@electric-sql/pglite/dist/index.js`.
Se puede indicar otro runtime ya instalado con `PGLITE_MODULE`, apuntando a su `dist/index.js`.

El test instala en memoria el SQL 53 completo, el contexto central real y los controles reales de rutas/usuario. Usa tablas mínimas con datos sintéticos y fixtures para el evaluador económico y el resumen de chats; no verifica sus fórmulas ni el esquema completo desplegado. Comprueba aislamiento de dos ATC de la misma sede, cambio de sesión, otra sede, detalle de fila, todas las páginas de exportación, filtros, PAN, ceros/null, orden, duplicados sin señal ajena, Jefatura, administración sin asignación, denegaciones, ACL y generador DROP.

## Preparar el parche sin ejecutarlo

Guardar previamente las definiciones y ACL actuales de las tres funciones afectadas y de cualquier sobrecarga antigua del panel para la revisión del cambio. La firma antigua se elimina sin `CASCADE`; si tiene dependencias no resueltas, la transacción debe fallar y se debe revisar ese caso.

Este PowerShell solo construye y muestra SQL; no conecta a ninguna base de datos, no escribe archivos ni lo ejecuta:

```powershell
$safetySql = Get-Content -Raw -LiteralPath 'backend/backend_implementacion/53.compensaciones_safetypay_panel_sede.sql'
$safetyBoundary = $safetySql.IndexOf('-- Mismo INSERT operativo')
$safetyGenerator = $safetySql.IndexOf('-- Generador informativo')
if ($safetyBoundary -lt 0 -or $safetyGenerator -lt $safetyBoundary) { throw 'Marcadores de parche no encontrados' }
$safetyQueries = $safetySql.Substring(0, $safetyBoundary)
$safetyAcl = @'
REVOKE ALL ON FUNCTION public.f_private_compensacion_safetypay_panel_contexto(),
  public.f_private_compensacion_atc_safetypay_filas(date) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_atc_safetypay_panel(date,text,text,text,boolean,integer,integer,date,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_atc_safetypay_panel(date,text,text,text,boolean,integer,integer,date,date) TO authenticated;
NOTIFY pgrst,'reload schema';
'@
$safetyPatch = "BEGIN;`n$safetyQueries`n$safetyAcl`n" + $safetySql.Substring($safetyGenerator) + "`nCOMMIT;"
$safetyPatch
```

Revisar el resultado e instalarlo mediante el procedimiento habitual del entorno elegido. Ejecutar con el propietario de las funciones o el rol de migración autorizado; conservar ese propietario y los atributos `SECURITY DEFINER` / `search_path` del archivo. Un error debe dejar toda la transacción sin aplicar; hacer `ROLLBACK` antes de intentar otra instalación. El `NOTIFY` recarga PostgREST al confirmar la transacción.

El `SELECT` final es un **generador informativo** de tres sentencias DROP con argumentos de identidad. No ejecutar esas sentencias para una actualización normal con `CREATE OR REPLACE`; no usar `CASCADE`. No incluye funciones de escritura ni las de 54.

## Verificación posterior por el responsable de instalación

Con sesiones reales separadas y autorizadas, comprobar que dos ATC de la misma sede no se ven mutuamente en filas, búsquedas, ranking ni Excel; que ambos conservan la meta agregada de sede; y que buscar el PAN o sus dígitos ocultos no encuentra operaciones por tarjeta. Verificar sede de Jefatura y alcance global de administración, así como denegación para perfiles no autorizados y acceso directo a helpers privados.

No se ha ejecutado esa verificación en remoto. Tampoco se prueba aquí la descarga XLSX real, el rendimiento con volúmenes productivos ni los contratos de edición/eliminación de 54. Una RPC de detalle distinta de los campos de fila de este panel requiere su propia auditoría; este parche no redefine endpoints externos al archivo 53.
