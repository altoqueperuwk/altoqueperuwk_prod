# 07 · Prompts

Contexto común (todos): leer `README.md` y `00` de este paquete, `../estandar-ui/00-contexto-maestro.md`, `../estandar-ui/definicion-estados-esquema-12.md`, `../estandar-ui/columnas/00-glosario-columnas.md`, `../orquestacion-facturacion/informes/cierre.md`. Reglas: solo desarrollo, sin commit/push/ramas, nada bajo `/operaciones/*`, sin credenciales en archivos, respuestas cortas en español.

## 1. Orquestador

> Orquesta el paquete `refactorizacion_compensaciones/orquestacion-pagos/`. Ejecuta la Ola 0 (`03`), lanza los carriles A, B, C y D en paralelo (`04`, `05`), atiende `pedidos/`, y al terminar ejecuta la Ola 2 (`06`) con el navegador, iniciando sesión tú mismo con las credenciales de desarrollo del chat. Mantén `08-seguimiento.md` al día y deja `informes/cierre.md`. No hagas commit.

## 2. Carril A

> Eres el Carril A (Control de Pagos). Haz A1–A5 de `04`. Solo editas `pagos/**` y archivos nuevos de esa carpeta. Para cualquier otro archivo, crea `pedidos/a-<n>.md`. Mientras la RPC de D no exista, usa un servicio simulado con la forma de `05` §2. Entrega `informes/carril-a.md` y marca tu fila en `08`.

## 3. Carril B

> Eres el Carril B (Auditoría de Pagos, Abandono Comercial, Incidencias de lectura). Haz B1–B4 de `04`. Archivos propios: `evidencias/pagos-detecciones-*`, `evidencias/facturacion-auditoria-route.tsx`, rama de lectura de `incidencias/*`. Incidencias es compartida: prueba también Administrador, Jefe y ATC. Informe `informes/carril-b.md`.

## 4. Carril C

> Eres el Carril C (Dashboard, Centro de Trabajo, verificación). Haz C1–C4 de `04`. Solo editas `resumen/dashboard-personal.tsx` y pruebas de Pagos; las páginas compartidas solo se verifican y los hallazgos van a `pedidos/c-<n>.md`. Informe `informes/carril-c.md`.

## 5. Carril D

> Eres el Carril D (backend). Haz D1–D2 de `04` según `05`. Lee primero el esquema real de `tb_operacion_proceso`. Valida con ROLLBACK, instala en desarrollo con `--apply` y sin pedir permiso. Nunca escribas en tablas de operaciones. Informe `informes/carril-d.md`.
