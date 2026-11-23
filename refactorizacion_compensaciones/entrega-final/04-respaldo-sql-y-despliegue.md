# 04 · Respaldo de SQL y despliegue a producción

## 1. Problema

`backend/backend_implementacion/` tiene 136 archivos de Compensaciones, incrementales y superpuestos: una función puede estar definida en 5–10 archivos y solo la última versión vive en la base. Desplegar a producción ejecutando esos archivos en orden es frágil y arrastraría lo retirado. El orden numérico tampoco es un orden de dependencias (hay prefijos repetidos: 29, 35).

## 2. Solución

1. **Respaldo:** todos los `.sql` de Compensaciones se mueven a una carpeta de respaldo, con sus nombres, para conservar la historia.
2. **Baseline consolidado:** se genera, desde la base de desarrollo ya limpia, un conjunto corto de scripts numerados que crea exactamente lo que se entrega.
3. **Despliegue:** producción recibe solo el baseline, nunca los archivos incrementales.

## 3. Carpetas

| Carpeta | Uso |
| --- | --- |
| `archivo-historico/sql-compensaciones-pre-entrega/` | Respaldo: los 136 archivos movidos con `git mv`, más `MANIFEST.md` (nombre original, suma SHA-256, clasificación A/B/C/D del [documento 03](03-base-de-datos-plan.md)) |
| `backend/backend_despliegue/compensaciones/` | Baseline: scripts numerados por capa y `LEEME.md` con el orden |
| `backend/backend_implementacion/` | Queda con Core, Operaciones, Pago Deuda, POS, Link, Cajas y reportes; y los archivos de Compensaciones vigentes que sigan siendo fuente (ver sección 6) |

`AGENTS.md` ya indica que `archivo-historico/` no se lee por defecto, así que el respaldo no contamina el contexto de trabajo. Los nombres de carpetas respetan kebab-case donde lo permite el proyecto.

## 4. Estructura del baseline

| Script | Contenido |
| --- | --- |
| `01_tablas_y_catalogos.sql` | Tablas de Compensaciones (sin las retiradas) con historiales, restricciones e índices |
| `02_semillas_catalogo.sql` | Cargos, conceptos, reglas con los montos del ESQUEMA 12, tipos de evento, penalidades, menús y permisos de las 26 opciones |
| `03_funciones_privadas.sql` | Motor de bonos y penalidades y helpers `f_private_*` |
| `04_funciones_lectura.sql` | `f_get_*` por pantalla |
| `05_funciones_escritura.sql` | `f_set_*` / `f_create_*` por pantalla, incluidas las de Bonos del mes |
| `06_permisos_acl.sql` | `REVOKE/GRANT` por función y políticas |
| `99_verificacion.sql` | Consultas de solo lectura: conteos, firmas, ACL, funciones huérfanas |

## 5. Cómo se genera el baseline

1. Con la base de desarrollo ya limpia (Fase 2), se extrae el esquema de lo entregado (`pg_dump --schema-only` filtrado a objetos de Compensaciones, y cuerpos de funciones desde `pg_proc`).
2. Se ordena por dependencias, no por número de archivo.
3. Cada función conserva firma, contexto/ACL y autorización, como exige `AGENTS.md`.
4. Se aplica el baseline en una **base vacía** (local o rama de Supabase) con los scripts de Core y Operaciones previos, y se compara contra desarrollo: mismas tablas, columnas, funciones y ACL. La diferencia debe ser cero.
5. Las semillas se generan desde el catálogo de desarrollo, no a mano, y se contrastan con el Excel de montos.

## 6. Qué pasa con los archivos de `backend_implementacion/`

- Los archivos de las clases A y B salen de la carpeta (van al respaldo).
- Los de las clases C y D pueden quedar como referencia de lectura, pero **dejan de ser fuente de despliegue**; la fuente es el baseline. Para no tener dos verdades, la recomendación es moverlos también al respaldo y que el índice `00.indice_backend_implementacion.md` apunte al baseline. Decisión pendiente del usuario.
- Los archivos de pruebas (`backend/backend_pruebas/`) que prueban lo retirado se mueven al respaldo; los demás se actualizan al baseline.

## 7. Despliegue a producción (independiente)

Producción no recibe nada hasta que haya preflight y autorización explícita del usuario. Pasos previstos:

1. **Preflight de solo lectura en producción:** ¿existen ya tablas `tb_compensacion_*`? ¿versión de Core y Operaciones? ¿hay datos?
2. **Respaldo de producción** antes de cualquier cambio (a cargo de quien administra el proyecto de Supabase).
3. **Orden:** migraciones de Core/Operaciones que falten → baseline `01` a `06` → `99_verificacion.sql`.
4. **Cada script en una transacción**, con guarda de entorno (no ejecutar en desarrollo por error, ni al revés).
5. **Aceptación:** una persona por perfil recorre sus opciones; el administrador genera y confirma un reporte de prueba del mes.
6. **Reversa:** el plan de reversa por script (DROP de lo creado en orden inverso) se escribe antes del despliegue. Como Compensaciones no está en producción, la reversa es borrar lo creado.

Si el preflight muestra que producción ya tiene Compensaciones instalado, este plan cambia a una migración de baja (script 152 adaptado) y se vuelve a diseñar este apartado.

## 8. Lo que no se hace

- No se ejecutan scripts históricos ni de limpieza global (`07.limpieza_operaciones_*`).
- No se aplica nada a producción por haber terminado en desarrollo.
- No se tocan archivos de `/operaciones/*`.
