# Auditoría de Facturación — SQL67

Archivos propios:

- `backend/backend_implementacion/67.compensaciones_facturacion_auditoria.sql`
- `src/features/compensaciones/evidencias/facturacion-auditoria-page.tsx`
- `src/features/compensaciones/evidencias/facturacion-auditoria.service.ts`
- Pruebas: `facturacion-auditoria-page.test.tsx`, `facturacion-auditoria.service.test.ts` y `backend/backend_pruebas/67.facturacion_auditoria.test.mjs`.

La página exporta `FacturacionAuditoriaPage` (export nombrado). El wrapper integra `/compensaciones/auditoria-activa` para Facturación y administración, incluida `?vista=facturacion`. No requiere selector de beneficiario. SQL20 autoriza AUDITORIA PROPIO para rol 5 y GLOBAL para administración. La asignación activa de cargo FACTURACION proporciona la sede; no se exige sede en el usuario. Administración incluye rol 1 o `es_super_admin` resuelto por SQL20.

## RPC públicos

```sql
f_get_compensacion_facturacion_auditoria_contexto() RETURNS jsonb
-- es_admin, puede_registrar, id_usuario, id_colaborador, alcance, id_asignacion

f_get_compensacion_facturacion_auditoria_operaciones(p_dni varchar) RETURNS jsonb
-- {dni, items:[{id,id_cliente,dni,cliente,codigo,monto,estado,pagada,fecha_registro,fecha_pago,servicio}], limite:100}

f_get_compensacion_facturacion_auditoria(
  p_desde date, p_hasta date, p_estado varchar DEFAULT NULL,
  p_dni varchar DEFAULT NULL, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20
) RETURNS jsonb
-- {items:[evento + tipo,beneficiario,cliente,revisiones],total,pendientes,aprobado}
-- KPI con los mismos filtros y alcance de toda la consulta; no solo de la pagina.

f_post_compensacion_facturacion_auditoria_guardar(
  p_tipo varchar, p_dni varchar, p_codigo_externo varchar, p_evidencia varchar,
  p_descripcion text, p_error varchar DEFAULT NULL, p_id_operacion bigint DEFAULT NULL,
  p_id bigint DEFAULT NULL, p_clave uuid DEFAULT NULL
) RETURNS jsonb -- evento completo

f_post_compensacion_facturacion_auditoria_resolver(
  p_id bigint, p_decision varchar, p_comentario text
) RETURNS jsonb -- evento completo
```

`p_tipo`: `DETECCION_ERROR_PAGO` / `OPERACION_EXTRA`. `p_error`: `MONTO` / `CUENTA` para detección; `NULL` para extra. `p_decision`: `APROBADO` / `RECHAZADO`; comentario obligatorio. Alta: `p_id=NULL`, UUID estable por solicitud. Edición/asociación: `p_id` del reporte pendiente. Identidad, evidencia, código y tipo son inmutables; la operación vinculada no puede sustituirse. Administración puede asociar y revisar, sin modificar la declaración del reportante.

EXTRA se crea sin operación. Se rechaza si ya existe una operación real con ese DNI y código. El código externo debe ser el que se ingresará en `codigo_operacion_deposito_cliente`; no se admite otro identificador de voucher. Comparación normalizada: sin espacios y en mayúsculas, conservando puntuación y ceros. En asociación y aprobación se exige ese código y `operacion.fecha_registro >= evento.fecha_registro`. Detección exige operación real pagada o pendiente y congela su estado al reportar. Se excluyen solicitudes, retornos, filas intermedias, eliminadas y cuotas/planes.

Importes: helper de SQL27 congela `REGISTRO_V1`; aprobación usa una unidad de su regla efectiva FIJO/POR_UNIDAD, con rango y tope. No hay importes suministrados por frontend ni sanciones derivadas. La aprobación no ejecuta pagos.

## Funciones privadas

```sql
f_private_compensacion_facturacion_auditoria_contexto(p_accion varchar) RETURNS jsonb
f_private_compensacion_facturacion_auditoria_codigo(p_codigo text) RETURNS text
f_private_compensacion_facturacion_auditoria_operacion(p_id bigint,p_dni varchar) RETURNS jsonb
f_private_compensacion_facturacion_auditoria_bloquear(p_id bigint) RETURNS public.tb_compensacion_evento
f_private_compensacion_facturacion_auditoria_detalles(p_id_periodo bigint,p_id_colaborador bigint) RETURNS SETOF jsonb
```

El último helper devuelve líneas con el contrato de SQL30: `id_concepto`, `concepto_codigo`, `id_regla`, `id_asignacion`, `id_plan_version`, `tipo_origen=EVENTO`, `clave_origen=EVENTO:<id>`, `id_evento`, `id_operacion`, `importe`, `tarifa`, `cantidad`, snapshots y `datos_origen.id_evento`. Solo eventos APROBADOS del flujo propio. Main30 debe hacer UNION ALL de estas líneas y mantener excluida AUDITORIA_PAGO en el origen genérico para evitar duplicados.

ACL: las cinco RPC públicas son ejecutables por authenticated; anon/PUBLIC revocados. Los cinco helpers privados tienen EXECUTE revocado también a authenticated. SQL67 termina con consulta generadora de DROP para sus diez funciones. No crea tablas ni realiza cambios de estructura.

## Validación local

```powershell
npx tsc -b --pretty false
npx vitest run src/features/compensaciones/evidencias/facturacion-auditoria.service.test.ts src/features/compensaciones/evidencias/facturacion-auditoria-page.test.tsx

# Motor opcional aislado en memoria; no usa URL ni credenciales de base.
npm install --prefix "$env:TEMP/codex-facturacion-auditoria-test" --no-audit --no-fund @electric-sql/pglite
# El harness resuelve automaticamente ese runtime temporal; override opcional:
# $env:PGLITE_MODULE="$env:TEMP/codex-facturacion-auditoria-test/node_modules/@electric-sql/pglite/dist/index.js"
node --test backend/backend_pruebas/67.facturacion_auditoria.test.mjs
```

El harness usa columnas del esquema del proyecto, helpers reales de SQL27/57 y fixtures propios. Sustituye SQL20 y el selector de reglas por stubs para aislar el subflujo; no valida permisos completos de navegación ni integración real de Main30. Verificación final: 15 pruebas de interfaz/servicio y 7 escenarios PostgreSQL. Sin conexión a la base del proyecto, instalación SQL ni publicación. Sin revisión visual en navegador.
