# Informe backend · Incidencias del equipo

## Checklist B-a…B-e

| Punto | Evidencia |
| --- | --- |
| B-a · Estados | ✔ El contrato de `f_get_compensacion_equipo_incidencias` conserva claves estables y el frontend usa el diccionario visual vigente. |
| B-b · Búsqueda | ✔ DNI exacto para colaborador/cliente; nombre y código conservan sus búsquedas parciales. |
| B-c · KPI | ✔ Resumen y totales provienen del RPC antes de paginar; la página no recalcula importes. |
| B-d · Servicio | ✔ Firma, ACL y alcance de Jefe/Administración/recepción ATC se mantienen; el consumidor envía `p_dni` y `p_codigo`. |
| B-e · Integridad | ✔ No se tocaron montos, penalidades, bonos, permisos ni condiciones de aprobación. |

## SQL131

`verificar-incidencias-equipo-ui.cjs` se ejecutó contra el ambiente de desarrollo:

- Verificación con transacción reversible: 21 casos, consulta preparada, contrato preservado y rollback confirmado; una segunda comprobación confirmó cuerpo y ACL (`authenticated/service_role` sí, `anon` no).
- Instalación `--apply` posterior: función persistida en desarrollo, contrato preservado y cero filas de negocio escritas.
- Producción no fue consultada.

[131.compensaciones_incidencias_equipo_documento_exacto.sql](../../../../backend/backend_implementacion/131.compensaciones_incidencias_equipo_documento_exacto.sql)

- `f_get_compensacion_equipo_incidencias`
  Se exige coincidencia exacta para documentos de colaborador y cliente (con `btrim`), se conserva la búsqueda parcial por nombre y código, y se mantiene la ACL, la paginación, los KPI y las reglas de visibilidad existentes. El archivo incluye la consulta informativa `DROP FUNCTION IF EXISTS` requerida y BEGIN/COMMIT.
