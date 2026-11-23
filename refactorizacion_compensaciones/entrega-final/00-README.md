# Entrega final · Plan de refactorización

Corte: 22/11/2026. Estado: **plan, sin ejecutar**. No se ha cambiado código, base de datos ni archivos `.sql`.

## Objetivo

Entregar un producto de **bonos y penalidades** conectado a operaciones, bancos, pago deuda, POS, link de pago y base de clientes, con su backend y su frontend. Todo lo de sueldos, asistencia, puntualidad y tardanza sale: lo resuelve el legacy.

## Documentos

| N° | Documento | Contenido |
| --- | --- | --- |
| 01 | [Alcance y decisiones](01-alcance-y-decisiones.md) | Qué entra, qué sale, decisiones tomadas y preguntas abiertas |
| 02 | [Frontend: retiro y ajustes](02-frontend-retiro-y-ajustes.md) | Carpetas y archivos a borrar, editar o mantener |
| 03 | [Plan de base de datos](03-base-de-datos-plan.md) | Objetos que salen, riesgo del motor, clasificación de los `.sql` |
| 04 | [Respaldo de SQL y despliegue](04-respaldo-sql-y-despliegue.md) | Carpeta de respaldo, baseline consolidado, mapa de despliegue a producción |
| 05 | [Pantalla Bonos del mes](05-pantalla-bonos-del-mes.md) | Diseño de la única pieza nueva |
| 06 | [Fases, pruebas y riesgos](06-fases-pruebas-y-riesgos.md) | Orden de ejecución, criterios de cierre y riesgos |
| 07 | [Fase 0: resultados](07-fase-0-resultados.md) | Dependencias reales en desarrollo y cambios al plan |

## Fuentes aprobadas

- [Entregable_Final_Opciones.xlsx](../Entregable_Final_Opciones.xlsx): 26 opciones, roles y conceptos del ESQUEMA 12 que se entregan.
- [Retiro_Opciones_Sistema_Web.xlsx](../Retiro_Opciones_Sistema_Web.xlsx): lo que sale, se modifica o se construye.
- [Mapeo_Esquema12_vs_Sistemas.xlsx](../Mapeo_Esquema12_vs_Sistemas.xlsx): detalle concepto × perfil con montos, nuevo sistema y legacy.

## Cómo leerlo

El orden de lectura es 01 → 06. Quien ejecute una fase lee solo su documento y el 06.

## Regla que se mantiene

Esta entrega no incluye producción: el despliegue tiene su propio preflight, respaldo y aceptación (documento 04). Ningún cierre en desarrollo equivale a autorización productiva. Nada se hace bajo `/operaciones/*`.
