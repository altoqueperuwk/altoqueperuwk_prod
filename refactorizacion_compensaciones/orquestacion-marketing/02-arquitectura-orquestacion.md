# 02 · Arquitectura de orquestación

Mismo modelo que [Facturación](../orquestacion-facturacion/02-arquitectura-orquestacion.md) y [Pagos](../orquestacion-pagos/02-arquitectura-orquestacion.md). Aquí solo el delta.

## 1. Agentes

| Agente | Rol | Entrega |
| --- | --- | --- |
| Orquestador | Ola 0, pedidos, verificación visual, integración, Ola 2 | Fundaciones, tablero, `informes/cierre.md` |
| Carril A | Video Viral y Recuperación (división de la página de Campañas) | `informes/carril-a.md` |
| Carril B | Alerta Temprana con contrapartida, Incidencias de lectura | `informes/carril-b.md` |
| Carril C | Dashboard, Centro de Trabajo, verificación de páginas compartidas | `informes/carril-c.md` |
| Carril D | Revisión de permisos/validadores y datos de prueba (SQL 144+) | `informes/carril-d.md` |

## 2. Olas

| Ola | Qué | Quién | Paralelo |
| --- | --- | --- | --- |
| 0 | Política, guarda, Origen, menú, snapshot | Orquestador | No |
| 1 | A, B, C y D | Agentes | Sí; B3 (Alerta) espera a A1 |
| 2 | Integración, QA con datos en el navegador, 1366 px, modo oscuro | Orquestador | No |
| 3 | Refinación y cierre; el usuario decide el commit | Orquestador | No |

## 3. Protocolo (sin cambios)

- Un agente solo edita lo que posee ([01](01-matriz-rutas-perfil.md)). Lo demás se pide en `pedidos/<carril>-<n>.md` (qué archivo, qué cambio, por qué, perfiles afectados).
- Cada carril escribe su informe al terminar y marca su fila en [08](08-seguimiento.md).
- Nadie hace commit, push ni ramas.
- Los subagentes no tienen credenciales de navegador: dicen "sin ver en navegador" y el orquestador lo verifica en la Ola 2.

## 4. Archivos congelados (solo el orquestador)

`shared/compensacion-estados.ts`, `shared/compensacion-origen.ts`, `shared/*-route-policy.ts`, `shared/compensacion-route-guard.tsx`, `shared/compensaciones-navigation.ts`, `shared/compensacion-destinos.ts`, `components/shared/data-table.tsx`, `bonos-descuentos/bonos-descuentos-page.tsx`, `resumen/compensaciones-resumen-page.tsx`, `evidencias/evidencias-content.tsx`, `evidencias/referido-filtros.tsx`.

## 5. Reglas de oro (lecciones acumuladas)

1. Páginas compartidas: se prueba con todos los perfiles que las usan; nunca ramificar por perfil sin pedirlo.
2. Probar con datos reales, no con tablas vacías.
3. Filtros de estado: `opcionesEstado` / `opcionesGrupoEstado`; nunca etiquetas repetidas.
4. Columnas: glosario; `minWidth` por columna para 1366 px.
5. Un carril no declara "cumplido" sin verlo en el navegador; si no puede, lo dice y queda para la Ola 2.
6. La guarda redirige antes de dar 403.
7. Etiquetas del menú que digan "del equipo" se renombran para perfiles que solo ven lo propio.
8. Cada RPC que un perfil nuevo empiece a llamar se prueba con ese rol en el servidor (lista blanca de rutas, contexto del recurso).
9. Al dividir una página grande, no cambiar comportamiento; las pruebas existentes deben seguir en verde.
