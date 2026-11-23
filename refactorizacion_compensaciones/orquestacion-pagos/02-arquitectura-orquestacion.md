# 02 · Arquitectura de orquestación

Mismo modelo que [Facturación](../orquestacion-facturacion/02-arquitectura-orquestacion.md). Aquí solo el delta.

## 1. Agentes

| Agente | Rol | Entrega |
| --- | --- | --- |
| Orquestador | Ola 0, pedidos, integración, Ola 2 | Fundaciones, tablero, `informes/cierre.md` |
| Carril A | Control de Pagos: Actividad, vista Jefe Superior, vocabulario | `informes/carril-a.md` |
| Carril B | Auditoría de Pagos, Abandono Comercial, Incidencias de lectura | `informes/carril-b.md` |
| Carril C | Dashboard, Centro de Trabajo, verificación de páginas compartidas | `informes/carril-c.md` |
| Carril D | SQL 140 Actividad + datos de prueba | `informes/carril-d.md` |

## 2. Olas

| Ola | Qué | Quién | Paralelo |
| --- | --- | --- | --- |
| 0 | Política, guarda, mapa de Origen, menú, snapshot | Orquestador | No |
| 1 | A, B, C y D | Agentes | Sí; A3 (Actividad real) espera a D2 |
| 2 | Integración, QA con datos, 1366 px, modo oscuro | Orquestador | No |
| 3 | Refinación y cierre; el usuario decide el commit | Orquestador | No |

## 3. Protocolo (sin cambios)

- Un agente solo edita lo que posee ([01](01-matriz-rutas-perfil.md)). Lo demás se pide en `pedidos/<carril>-<n>.md` (qué archivo, qué cambio, por qué, perfiles afectados).
- Cada carril escribe su informe al terminar y marca su fila en [08](08-seguimiento.md).
- Nadie hace commit, push ni ramas.

## 4. Archivos congelados (solo el orquestador)

`shared/compensacion-estados.ts`, `shared/compensacion-origen.ts`, `shared/*-route-policy.ts`, `shared/compensacion-route-guard.tsx`, `shared/compensaciones-navigation.ts`, `shared/compensacion-destinos.ts`, `components/shared/data-table.tsx`, `bonos-descuentos/bonos-descuentos-page.tsx`, `resumen/compensaciones-resumen-page.tsx`, `evidencias/evidencias-content.tsx`, `evidencias/referido-filtros.tsx`.

## 5. Reglas de oro (lecciones de Facturación)

1. Páginas compartidas: se prueba con todos los perfiles que la usan; nunca ramificar por perfil dentro de una página compartida sin pedirlo.
2. Probar con datos reales, no con tablas vacías.
3. Filtros de estado: `opcionesEstado` / `opcionesGrupoEstado`; nunca etiquetas repetidas.
4. Columnas: glosario; `minWidth` por columna para 1366 px.
5. Un carril no declara "cumplido" sin verlo en el navegador con el usuario Pagos.
6. Lectura de Operaciones: solo `SELECT` desde una función de Compensaciones; ningún cambio bajo `/operaciones/*`.
