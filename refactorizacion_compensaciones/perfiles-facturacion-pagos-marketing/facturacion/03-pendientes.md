# Facturación · decisiones

Estado: **cerrado a nivel de definición** (19/11/2026). Listo para orquestar cuando se defina la ola de los tres perfiles.

## Decididas por el usuario

| # | Tema | Decisión |
|---|---|---|
| 1 | Mis Bonos y Penalidades | **Se retira** del menú de Facturación; el Dashboard cubre lo mismo |
| 2 | Colaboradores y Evidencias | Evidencias se retira. **Colaboradores se mantiene como "Mi ficha"** (es la ficha propia, no una lista del equipo); corregido el 19/11/2026 |
| 3 | Estados de Auditoría de Pagos | **Solo Pendiente, Aprobado y Rechazado.** Se quita "Liquidado" del filtro de aprobación y "Estado de operación" deja de ser un estado: la operación vinculada se muestra como dato (Monto efectivizado) |
| 4 | Validador de Detección de Error de Pago y Operación Extra | **Gerencia** |

## Asumida con la recomendación

| # | Tema | Decisión asumida |
|---|---|---|
| 5 | Orden del menú | Mismo patrón que ATC y Jefe (Personal, Registros, Bonos, Control) |

## Menú resultante de Facturación

| Grupo | Opciones |
|---|---|
| General | Centro de Trabajo, Dashboard |
| Personal | Asistencia, Mi ficha |
| Registros | Referidos |
| Bonos | Puntualidad y Disciplina, Propuesta de Innovación |
| Control | Auditoría de Pagos, Incidencias del equipo |
| Operaciones (no se toca) | Bancos, SafetyPay, Cierre de Caja |

Quedan fuera del menú: Mis Bonos y Penalidades y Evidencias. "Colaboradores" pasa a llamarse "Mi ficha". Las rutas siguen existiendo para otros perfiles; solo cambia lo permitido a Facturación (`facturacion-route-policy.ts`). Una ruta retirada del menú también debe dejar de estar permitida por URL directa.

## Qué queda para la orquestación

- Frontend: ajustar la política de rutas y el menú, completar el mapa de Origen de Facturación, quitar "Liquidado" y "Estado de operación" como estado en Auditoría de Pagos, mostrar el validador (Gerencia) como ayuda del concepto, cambiar cualquier "Importe" restante por "Monto".
- Backend: ninguno previsto. Si "Liquidado" se quita solo del filtro visual no hay cambio de servidor.
- Nada de esto está ejecutado.
