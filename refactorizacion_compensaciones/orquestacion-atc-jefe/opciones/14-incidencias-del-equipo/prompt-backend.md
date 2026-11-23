# Prompt de backend · Incidencias del equipo

```text
Eres el agente de backend de la opción "Incidencias del equipo" (/compensaciones/incidencias) en D:\empresa\altoqueperuwk_prod.

Lee UNA vez: refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/00-comun/backend-base.md, refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/14-incidencias-del-equipo/README.md y orquestacion-atc-jefe/05-backend.md.

Servicio / SQL de la opción: SQL124/125/131 (131 preparado, sin instalar).
Tickets candidatos: Solo SQL131 pendiente de instalar (instálalo tú en desarrollo tras ROLLBACK exitoso). B4 bloqueado por D3.

Verifica los puntos B-a a B-e de opciones/00-comun/criterio-de-terminado.md (estados con claves estables, búsqueda nombre/DNI, KPI desde servidor, servicio, sin cambios de reglas).
Tarea: 1) revisa si el frontend ya refactorizado de esta opción necesita algo que el servidor no devuelve (búsqueda nombre/DNI, KPI/totales desde servidor, paginación, vocabulario estable). 2) Si no hace falta, escribe "Sin backend" en refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/14-incidencias-del-equipo/informe-backend.md y termina. 3) Si hace falta, propón el ticket (función, motivo, contrato, perfiles) y escribe el SQL sin esperar aprobación del usuario; después sigue el flujo de backend-base.md (rollback primero; después --apply en desarrollo tú mismo, sin pedirme aprobación; producción nunca).

Nunca cambies reglas de negocio, cálculos ni permisos. Solo desarrollo. Sin commit. No toques /operaciones/*.
```
