# Chats por DNI · informe backend · 18/11/2026 · 🔄

## Resultado

No fue necesario modificar ni instalar SQL para esta refactorización. El frontend consume el contrato vigente de `122.compensaciones_chats_dni.sql` y se verificó que las reglas de negocio ya están en el servidor.

## Checklist backend

| Punto | Evidencia |
| --- | --- |
| B-a · Estados | ✔ `ACTIVO` y `ANULADO` llegan desde el RPC y se presentan con el diccionario visual compartido. |
| B-b · Búsqueda B2 | N/A (motivo: el lector no requiere nombre/DNI; el alta usa DNI exacto y el listado usa período/colaborador). |
| B-c · KPI | ✔ `total`, `resumen`, `usa_pancake`, `certificada`, `adjudicado` y `editable` siguen viniendo del servidor; no se calculan importes en el navegador. |
| B-d · Servicio | ✔ Se conserva `chatsDniService` y sus llamadas a listar, registrar, anular, certificar y reabrir. |
| B-e · Integridad | ✔ Se preservan cliente existente/activo, DNI único por mes, bloqueo por Pancake, certificación, adjudicación y ACL ATC/Administración. |

## Verificación

- Suite dirigida de Chats por DNI: **7 pruebas correctas**.
- TypeScript de la aplicación: **sin errores**.
- No hubo migración, `ALTER TABLE`, `DROP FUNCTION` ni cambio de funciones SQL.

## Decisiones y límites

No se abrió ticket B2 porque no hay una necesidad funcional de búsqueda combinada en esta opción. No se cambiaron permisos; la exclusión de Jefe se mantiene en la política de rutas y en la guardia de la página. Las capturas backend no aplican; la limitación de PNG corresponde únicamente a la captura visual del frontend.
