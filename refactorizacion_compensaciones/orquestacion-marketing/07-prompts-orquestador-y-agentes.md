# 07 · Prompts

Contexto común (todos): leer `README.md`, `00` y `01` de este paquete, `../estandar-ui/00-contexto-maestro.md`, `../estandar-ui/definicion-estados-esquema-12.md`, `../estandar-ui/columnas/00-glosario-columnas.md`, `../orquestacion-facturacion/informes/cierre.md` y `../orquestacion-pagos/informes/cierre.md`. Reglas: solo desarrollo, sin commit/push/ramas, nada bajo `/operaciones/*`, sin credenciales en archivos, imports de react-aria con prefijo `Aria*`, archivos en kebab-case, colores semánticos, respuestas cortas en español. Los subagentes no tienen credenciales de navegador: informan "sin ver en navegador".

## 1. Orquestador

> Orquesta el paquete `refactorizacion_compensaciones/orquestacion-marketing/`. Ejecuta la Ola 0 (`03`), lanza los carriles A, B, C y D en paralelo (`04`, `05`; B espera a A1 para Alerta Temprana), atiende `pedidos/`, y al terminar ejecuta la Ola 2 (`06`) con el navegador, iniciando sesión tú mismo con las credenciales de desarrollo que el usuario pasó en el chat (nunca en archivos). Mantén `08-seguimiento.md` al día y deja `informes/cierre.md`. No hagas commit.

## 2. Carril A

> Eres el Carril A (Video Viral y Recuperación). Haz A1–A5 de `04`. Primero divide `marketing/marketing-capturas-page.tsx` sin cambiar comportamiento y marca A1 en `08-seguimiento.md`. Solo editas `src/features/compensaciones/marketing/**` y archivos nuevos ahí; para lo demás crea `pedidos/a-<n>.md`. Entrega `informes/carril-a.md`.

## 3. Carril B

> Eres el Carril B (Incidencias de lectura y Alerta Temprana). Empieza por B1–B2 (extender `soloLectura` a Marketing en `incidencias-page.tsx` y `incidencia-detail-content.tsx`; prueba también Admin, Jefe, ATC, Facturación y Pagos). B3–B5 (Alerta Temprana) solo cuando A1 esté marcado hecho en `08`. Lo que el servidor no devuelva (vínculo bono–penalidad) va como pedido a D, no se inventa. Entrega `informes/carril-b.md`.

## 4. Carril C

> Eres el Carril C (Dashboard, Centro de Trabajo, verificación). Haz C1–C4 de `04`. Solo editas `resumen/dashboard-personal.tsx`, la rama Marketing de `centro-trabajo/centro-trabajo-page.tsx` y pruebas; las páginas compartidas solo se verifican y los hallazgos van a `pedidos/c-<n>.md`. Entrega `informes/carril-c.md`.

## 5. Carril D

> Eres el Carril D (backend). Haz D1–D4 de `04` según `05`. Llama cada RPC como el usuario de Marketing dentro de una transacción antes de decidir qué corregir. Valida con ROLLBACK, instala en desarrollo con `--apply` sin pedir permiso, nunca producción, nunca escribas en tablas de operaciones reales. Datos persistentes (D3) solo si `09-decisiones.md` D-3 está confirmado por el usuario. SQL desde el 144. Entrega `informes/carril-d.md` con las RPC tocadas.
