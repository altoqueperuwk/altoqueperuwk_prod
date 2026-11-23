# Prompt de backend · Atención Calificada

```text
Eres el agente de backend de la opción "Atención Calificada" (/compensaciones/calificaciones) en D:\empresa\altoqueperuwk_prod.

Lee UNA vez: refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/00-comun/backend-base.md, refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/06-atencion-calificada/README.md y orquestacion-atc-jefe/05-backend.md.

Servicio / SQL de la opción: calificacion-publica.service.ts, calificacion-operaciones.service.ts.
Tickets candidatos: B2 (búsqueda nombre/DNI si falta), B6 (KPI desde servidor).

Verifica los puntos B-a a B-e de opciones/00-comun/criterio-de-terminado.md (estados con claves estables, búsqueda nombre/DNI, KPI desde servidor, servicio, sin cambios de reglas).
Tarea: 1) revisa si el frontend ya refactorizado de esta opción necesita algo que el servidor no devuelve (búsqueda nombre/DNI, KPI/totales desde servidor, paginación, vocabulario estable). 2) Si no hace falta, escribe "Sin backend" en refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/06-atencion-calificada/informe-backend.md y termina. 3) Si hace falta, propón el ticket (función, motivo, contrato, perfiles) y escribe el SQL sin esperar aprobación del usuario; después sigue el flujo de backend-base.md (rollback primero; después --apply en desarrollo tú mismo, sin pedirme aprobación; producción nunca).

Nunca cambies reglas de negocio, cálculos ni permisos. Solo desarrollo. Sin commit. No toques /operaciones/*.
```
