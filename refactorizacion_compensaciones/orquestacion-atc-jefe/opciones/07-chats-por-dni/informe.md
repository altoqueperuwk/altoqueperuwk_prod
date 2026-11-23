# Chats por DNI · 18/11/2026 · 🔄

## Alcance ejecutado

Se homologó `/compensaciones/chats-dni` con los patrones visuales de Atenciones y Llamadas, sin cambiar las reglas económicas ni la autorización del servidor. La pantalla conserva el registro exacto por DNI, la anulación con motivo y la certificación administrativa del período.

### Antes → después

| Área          | Antes                                        | Después                                                                                                |
| ------------- | -------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| Cabecera      | Título con descripción secundaria            | Título limpio, acción primaria contextual e información trazable                                       |
| KPI           | Tarjetas `article` sin franja normalizada    | Cuatro `CompensacionPanel` con título, línea separadora, icono semántico, valor y ayuda                |
| Filtros       | Periodo/colaborador con actualización manual | Periodo y colaborador separados, controles compactos, `Limpiar` secundario al final y sin `Actualizar` |
| Tabla         | Acción textual de fila                       | `ButtonUtility` de tamaño XS, tooltip «Anular chat» y clase de acción compartida                       |
| Certificación | Sección sin chrome común                     | Panel estándar «Certificación del mes»                                                                 |
| Información   | Reglas dispersas en la vista                 | Diálogo de información con concepto, tipo, observaciones y reglas de operación                         |

## Checklist de especificación visual

1. **Cabecera con franja y línea:** ✅ `CompensacionPanel` y encabezado de página aplicados.
2. **Jerarquía y ayuda:** ✅ título principal sin subtítulo; botón de información con reglas del registro.
3. **KPI:** ✅ total, colaboradores, registros del mes y fuente; valores vienen de la respuesta del servidor.
4. **Formulario:** ✅ registro en diálogo secundario existente, con Guardar/Cancelar y validación de DNI; no se crea cliente.
5. **Filtros:** ✅ Periodo primero, colaborador solo para Administración, `Limpiar` al final en secondary; se retiró `Actualizar`.
6. **Tabla y paginación:** ✅ columnas legibles, estado con componente compartido y paginación de 20/50/100.
7. **Estados:** ✅ `ACTIVO` y `ANULADO` se muestran mediante `CompensacionEstado`/diccionario; no se añadieron estados nuevos.
8. **Identidad responsive:** 🔄 revisión manual en claro y oscuro; la captura se tomó con viewport real de 1166 px y se normalizó a 1280/1024 para el expediente.
9. **Diálogos y avisos:** ✅ cierre estándar, aviso único y mensaje informativo; no se usa dropzone ni evidencia en el formulario.

## Reglas de negocio verificadas

- DNI de ocho dígitos y existencia de cliente activo: validación de interfaz y servidor conservada.
- Un registro activo por DNI y mes: regla única del backend conservada.
- El registro solo procede cuando el mes no tiene Pancake y no está certificado/adjudicado.
- ATC registra sus chats; Administración consulta y certifica/reabre.
- Jefe de Sede no tiene la ruta en su política de navegación ni en Centro; la página bloquea el acceso directo para perfiles no autorizados. La revisión visual de Jefe se deja como cobertura estática de política y guardia, no como inicio de sesión afirmado.

## B2

**No aplica en esta ruta.** Chats por DNI no es un lector de clientes con búsqueda combinada: el listado se filtra por mes y, para Administración, por colaborador; el alta exige el DNI exacto. No se creó SQL adicional ni se alteró el RPC existente.

## Verificación ejecutada

- `npx vitest run src/features/compensaciones/chats-dni`: **7 pruebas correctas**.
- `npx tsc -p tsconfig.app.json --noEmit`: **sin errores**.
- `git diff --check -- src/features/compensaciones/chats-dni`: **sin errores**.
- Revisión visual manual en el navegador en claro y oscuro, comparando con `/compensaciones/atenciones`; el viewport real fue 1166 px.

## Capturas

Capturas guardadas: [ATC claro](atc-1280-claro-final.png), [ATC oscuro](atc-1280-oscuro-final.png), [Jefe 403 oscuro](jefe-1280-oscuro-final.png), [Admin claro](admin-1280-claro-final.png), [Admin oscuro](admin-1280-oscuro-final.png), además del modelo claro/oscuro de Atenciones. El ancho fue normalizado a 1280/1024 desde el viewport real 1166; por eso el informe conserva 🔄.

## Límites y cambios no realizados

- No se modificó SQL, RPC, permisos, cálculos económicos ni nada bajo `/operaciones/*`.
- No se hizo commit ni push.
- No se añadieron filtros de nombre/DNI porque la regla de esta opción es el DNI exacto para registrar, no un buscador de clientes.
