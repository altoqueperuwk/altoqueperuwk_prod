# Referidos: pruebas con datos visibles en desarrollo

Fecha: 10/10/2026. Destino: desarrollo. No se modificaron clientes ni operaciones reales.

## Pruebas automatizadas

- `referidos.test.tsx` + `referido-operaciones.test.tsx`: 26 pruebas correctas.
- `scripts/referidos-declaracion.cjs`: 18 comprobaciones correctas, con ROLLBACK.
- `scripts/referidos-roles.cjs`: 12 comprobaciones correctas, con ROLLBACK.

## Datos persistentes autorizados para visualizar la tabla

Se crearon tres clientes ficticios mediante `f_post_tb_cliente`. Sus referidos se registraron desde el formulario real del navegador, sin insertarlos directamente en las tablas de compensaciones.

| DNI ficticio | Nombre | Registrado por | Banco declarado | Monto declarado |
| --- | --- | --- | --- | --- |
| 99061001 | QA REFERIDO ATC PENDIENTE | atc_ivonne | BBVA | S/ 5,500.00 |
| 99061002 | QA REFERIDO ATC RECHAZO | atc_ivonne | BCP | S/ 3,804.00 |
| 99061003 | QA REFERIDO JEFATURA | jefe_lince | Interbank | S/ 7,000.00 |

Todas las notas identifican explícitamente los registros como QA y ficticios. No se crearon operaciones pagadas ni se generaron bonos. Los montos son declaraciones, no operaciones acreditadas. ATC y Jefatura solo muestran Historial, sin aprobación.

## Revisión del administrador en DOM

- Inició sesión administrador@atk.com sin cambiar permisos.
- Abrió Rechazar desde la fila 99061002: motivo en ventana modal, no en línea.
- El intento sin motivo no cerró el modal ni cambió el estado.
- Confirmó con motivo explícito de QA: la fila pasó a Rechazado y el contador pendiente descendió de 3 a 2.
- Estado final: 99061001 pendiente, 99061002 rechazado, 99061003 pendiente.
- Comisión validada: S/ 0.00. No se aprueban declaraciones sin operación real elegible.

Las pruebas persistentes no se revierten para que el usuario pueda ver información en la tabla. No usar estos clientes en operaciones reales.
