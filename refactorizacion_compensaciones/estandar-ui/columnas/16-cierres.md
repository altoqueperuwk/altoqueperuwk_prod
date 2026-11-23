# 16 · Cierres

Ruta: `/compensaciones/cierres`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `cierres/cierres-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Versión | `version` | Versión | ya es común |
| Estado | `status` | Estado | ya es común |
| Colaboradores | `collaborators` | Colaboradores | ya es común |
| Total | `total` | **Total a pagar** | G16 |
| Pagado | `paid` | Pagado | ya es común |
| Pendiente | `pending` | **Saldo pendiente** | G16 |
| Fecha | `date` | Fecha | ya es común |
| Colaborador | `person` | Colaborador | ya es común |
| Concepto | `concept` | Concepto | ya es común |
| Naturaleza | `nature` | **Tipo** | G11 |
| Monto | `amount` | **Monto** | G12 |
| Solicitado | `date` | **Fecha de registro** | G7 |

## `cierres/cierre-detail-modal.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Colaborador | — | Colaborador | ya es común |
| Saldo pendiente | — | Saldo pendiente | ya es común |
| Total a pagar | — | Total a pagar | ya es común |
| Pagado | — | Pagado | ya es común |

