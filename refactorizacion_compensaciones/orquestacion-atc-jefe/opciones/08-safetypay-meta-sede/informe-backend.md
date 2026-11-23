# Informe backend · SafetyPay (Meta de Sede)

Fecha: 18/11/2026  
Entorno: desarrollo únicamente

## Implementación

Se agregó un lector exclusivo para los filtros separados, sin reemplazar el lector anterior ni tocar operaciones de escritura:

- DNI exacto normalizado.
- Nombre de cliente parcial, sin distinguir mayúsculas.
- Colaborador por nombre parcial o DNI exacto.
- Banco, código, riesgo, rango de fechas, periodo y paginación conservados.

La consulta reutiliza el contexto y la función privada existentes. Los KPI, meta, revisión, bancos, códigos y ranking siguen calculándose en servidor desde la base autorizada; únicamente `items` y `total` se restringen por los filtros. No se cambió cuota diaria, revisión, reglas económicas, ACL ni cálculos.

## B2 / B5 / B6

- B2: ✔ filtros separados y combinables, con coincidencia exacta de documento y coincidencia parcial de nombres.
- B5: ✔ paginación en servidor (`p_pagina`, `p_tamano`) y total filtrado; no hay paginación en cliente.
- B6: ✔ KPI y distribuciones provienen de la respuesta RPC y no se recalculan en React.
- Seguridad: ✔ `SECURITY DEFINER`, `search_path` fijo, `anon` revocado y `authenticated` concedido.
- Alcance: ✔ ATC queda limitado a su sede; Jefe y Administración conservan su alcance del contexto existente.

| Checklist | Evidencia |
| --- | --- |
| B-a · Estados | ✔ Estado operativo, estado del bono y revisión se conservan como claves del RPC; no se inventan etiquetas en SQL. |
| B-b · Búsqueda | ✔ DNI, Nombre Cliente y Colaborador son parámetros independientes y combinables. |
| B-c · KPI | ✔ Resumen, meta, ranking y distribuciones se calculan en servidor antes de la página. |
| B-d · Servicio | ✔ `safetypay-panel.service.ts` envía los once parámetros del lector nuevo y conserva la forma de respuesta. |
| B-e · Integridad | ✔ Cuota, revisión, cálculos, ACL y permisos no cambian; la ejecución reversible y la prueba de seguridad no escriben filas. |

## Verificación ejecutada

Script: `refactorizacion_compensaciones/scripts/verificar-safetypay-filtros-separados.cjs`

- PREPARE/ROLLBACK: ✔ 3 perfiles (rol 1 Administración, rol 3 Jefatura y rol 4 ATC), B2/B5/B6 correctos.
- Instalación en desarrollo (`--apply`): ✔ misma matriz de casos.
- Acceso anónimo: ✔ denegado.
- Filas de negocio escritas: ✔ ninguna (`businessRowsWritten: false`).
- Prueba aislada heredada `safetypay-panel-seguridad.test.mjs`: ✔ 12/12 con PGlite instalado temporalmente fuera del repositorio; ACL, PAN, alcance, paginación y generador DROP verificados.

## SQL instalado

[136.compensaciones_safetypay_filtros_separados.sql](../../../../backend/backend_implementacion/136.compensaciones_safetypay_filtros_separados.sql)
- `f_get_compensacion_atc_safetypay_panel_filtros`

Se añadió el lector separado, revocación/concesión ACL, `NOTIFY pgrst` y el generador de `DROP FUNCTION` exigido. El lector SQL53 anterior permanece intacto. No hay `ALTER TABLE`, `DROP COLUMN` ni cambios bajo `/operaciones/*`.

Estado de backend: ✔ cerrado. La revisión visual por perfil y las capturas persistentes siguen fuera de este informe backend y mantienen el estado global 🔄.
