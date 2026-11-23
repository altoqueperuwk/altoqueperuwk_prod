# 03 · Ola 0 · Fundaciones (orquestador, secuencial)

Objetivo: dejar el terreno compartido **estable y congelado** para que los carriles trabajen en paralelo sin pedirse nada cada cinco minutos. Meta: una sesión corta.

## Entradas

- `estandar-ui/00-contexto-maestro.md` y `00-alcance-y-contrato.md` de este paquete.
- Decisiones D1–D4 de [09-decisiones-pendientes.md](09-decisiones-pendientes.md).

## Tareas

### 0.1 Foto inicial
`git status --short` y `git diff --stat` a `orquestacion-atc-jefe/estado-inicial.txt` y `diff-inicial.txt`. `npx tsc --noEmit` y `npx vitest run src/features/compensaciones src/components`: anotar la **línea base** (cuántas pruebas pasan, cuáles fallan ya antes). Los fallos preexistentes no se atribuyen a ningún carril.

### 0.2 Completar lo compartido que los carriles van a necesitar
Hacer ahora, una sola vez, lo que de otro modo pedirían todos los carriles:

1. **Diccionario de estados** (`shared/compensacion-estados.ts`): cubrir TODOS los dominios de las rutas ATC/Jefe: operación, aprobación, pago, asistencia, incidencia/consecuencia, meta de sede, calificación, referido (válida/liberada), llamada, innovación (borrador/enviada/aprobada/implementada), chats DNI (registrado/anulado/certificado), liderazgo (elegible/no elegible/por evaluar). Cada valor crudo → `{label, tone}`; valor desconocido → ámbar "Pendiente". Prueba unitaria por dominio. Presentar al usuario solo los dominios **nuevos** con valores no vistos antes.
2. **Celdas y formato** (`compensacion-cells.tsx`, `compensacion-formato.ts`): `NombreCell`, `MontoCell`, `VenceCell`, `FechaHoraCell`, `serviceLabel`, `titleCaseSiMayusculas`, `DniCell`. Verificar que estén exportadas y probadas.
3. **Filtros**: un `CompensacionFiltros` (o la composición recomendada) con título "Filtros de Búsqueda", slots y botón Limpiar. Si ya existe un patrón maduro en Referidos, extraerlo en lugar de inventar otro.
4. **Modal de información**: `CompensacionInfoDialog` ya existe; añadir un helper `infoPorRuta` con un registro de datos por ruta (concepto/tipo/monto/observación/pasos/nota) para que los carriles solo **declaren datos**. Cada cifra con su fuente en un comentario (regla/SQL). Si una cifra no es trazable, `TODO-confirmar` y no se publica el modal de esa ruta.
5. **DataTable**: confirmar opciones vigentes (`align`, `rowAccent`, `density`, `wrapText`, `stickyHeader`, `maxBodyHeight`, `minColumnWidth`, `toolbar`, `hidePagination`). Si falta algo que se sabe que se necesitará (p. ej. fila expandible, selección múltiple tipada), añadirlo ahora como opt-in.
6. **Chrome de pantalla**: `CompensacionHeading` + botón de información + `AlertProvider` en un componente `CompensacionPagina` (opcional) que cada página envuelve, para que el estándar de encabezado y avisos no se repita.
7. **Identidad**: según D1 (ver [09](09-decisiones-pendientes.md)), o `useAtkBrand()` en un layout común de `/compensaciones/*` o por ruta. Esto es del carril C8, pero la **decisión** se toma aquí.

### 0.3 Congelar
Anunciar la lista de archivos congelados (02 §4). A partir de aquí solo el orquestador los edita.

### 0.4 Inventarios de solo lectura (en paralelo, subagentes lectores)
Un lector por carril produce `informes/<carril>-inventario.md` de media página:
- avisos actuales (archivo, mensaje, tipo propuesto),
- estados y columnas con valor crudo → texto → tono (solo lo que falte en el diccionario),
- tablas (`<table>` propias, columnas candidatas a unificar o eliminar),
- modales sin cabecera estándar,
- código muerto/duplicado,
- pruebas que se romperán por cambios de texto,
- tickets de backend sugeridos (RPC que no devuelven lo necesario, búsquedas por DNI, etc.).

El orquestador consolida los tickets de backend en [05-backend.md](05-backend.md) §3 y las decisiones nuevas en [09](09-decisiones-pendientes.md).

## Salida (puerta de la Ola 1)

- [ ] `tsc` limpio y línea base anotada.
- [ ] Diccionario de estados completo con pruebas.
- [ ] Celdas, filtros, info-dialog y `CompensacionPagina` disponibles.
- [ ] Decisiones D1–D4 respondidas.
- [ ] Inventarios de los 8 carriles entregados.
- [ ] Archivos congelados anunciados.

Solo entonces se lanzan los carriles de [04](04-ola-1-carriles-frontend.md).
