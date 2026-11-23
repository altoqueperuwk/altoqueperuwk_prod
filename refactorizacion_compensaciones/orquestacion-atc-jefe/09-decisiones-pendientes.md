# 09 · Decisiones pendientes del usuario

Cada una trae recomendación. **D1 a D4 aprobadas por el usuario el 17/11/2026 con la recomendación indicada** (ver el registro al final). Si el usuario no responde, el orquestador aplica la recomendación y la registra en el seguimiento. D1 a D4 se necesitan **antes** de la Ola 1; las demás pueden esperar.

## Antes de la Ola 1

### D1 · Identidad marino y dorado (`atk-brand`) ¿dónde se activa?

Hoy solo Registro Nuevo y Referidos la tienen; el resto sigue en morado (confirmado en pantalla en Asistencia).

| Opción | Efecto |
| --- | --- |
| **A. Global en todo `/compensaciones/*` (recomendada)** | Un solo punto de activación (layout común); toda la zona cambia a la vez; se ve y se ajusta en una pasada. Evita mezclar dos colorimetrías. |
| B. Solo rutas de ATC y Jefe | Dos colorimetrías conviviendo en Compensaciones (las rutas de Pagos, Liquidaciones, Cierres, etc. seguirían en morado). |
| C. Ruta por ruta con aprobación | La más lenta; es lo que hizo perder tiempo. |

Riesgo de A: rutas administrativas no revisadas visualmente quedan con la nueva paleta. Mitigación: contraste ya definido en `atk-brand.css`; revisión en Ola 3.

### D2 · Vocabulario de tarjetas y filtros de Registro Nuevo

Hoy: En Seguimiento / Elegibles / No Cumple / Esperando operación. Recomendación: renombrar solo la **etiqueta visible** con el diccionario (p. ej. "En espera", "Elegible", "No cumple") y mantener las claves del backend. Sin ticket SQL.

### D3 · Uniforme e Indisciplina del Jefe

SQL110 rechaza estos tipos para Jefe ("El tipo de incidencia no corresponde a Jefatura") y SQL126 (quita la exigencia de enlace) está sin instalar. Las reglas cerradas dicen que viven en "Incidencias del equipo" y que las vistas por concepto están retiradas.

| Opción | Efecto |
| --- | --- |
| **A. No tocar ahora (recomendada)** | La refactorización no depende de esto; queda documentado como bloqueo conocido y el formulario mantiene lo actual. |
| B. Habilitar para el Jefe | Requiere ticket SQL que modifique la autorización de SQL110 e instalar 126; es cambio de permisos → decisión de negocio explícita. |

### D4 · `LegacyAtencionesPage` y código sin consumidores

Recomendación: **eliminar** `LegacyAtencionesPage`, `incidencia-popup.tsx` (si el inventario confirma que no se usa) y las pruebas viejas que ya fallaban (`incidencia-formulario.test.tsx`), previa verificación de que ningún rol actual las alcanza.

## Durante la ola

### D5 · Cabecera fija de tabla
El estándar ya incluye `stickyHeader` opt-in en `DataTable`. Recomendación: activarlo en tablas largas de las rutas de ATC/Jefe (Registro Nuevo, Referidos, Llamadas, Incidencias del equipo) y no en las cortas.

### D6 · Modal de información por ruta
Recomendación: añadir el botón de información (icono junto al título) solo en rutas con un concepto que paga o condiciona (Registro Nuevo, TikTok, Referidos, Llamadas, Tarjetas, Calificaciones, Chats por DNI, SafetyPay, Innovación, Incidencias del equipo). **Cada cifra se toma de una regla documentada o del SQL**; si no es trazable, el modal de esa ruta no se publica y se pregunta al usuario.

### D7 · Tablas con `<table>` propia
Recomendación: migrar a `DataTable` las de asistencia, resumen, cierre-detail, liquidacion-detail y configuracion-operativa **solo si** la versión estándar mantiene la información que hoy muestran; si una tabla es una matriz especial (calendario, comparativa), dejarla y documentar la excepción.

### D8 · Cierre de rutas con bloqueo de acceso
Abandono Comercial (requiere Pagos) y Mis Bonos y Descuentos (URL restringida/retirada) siguen 🔄 por bloqueo. Recomendación: no forman parte de esta refactorización (no son rutas de ATC/Jefe, salvo la redirección de Mis Bonos a Resumen); queda como pendiente aparte.

## Registro de respuestas

| Decisión | Respuesta | Fecha |
| --- | --- | --- |
| D1 | Aprobada la recomendación: activación global en `/compensaciones/*` (opción A) | 17/11/2026 |
| D2 | Aprobada la recomendación: renombrar solo etiquetas visibles, sin tocar claves del backend | 17/11/2026 |
| D3 | Aprobada la recomendación: no tocar ahora (opción A); sigue como bloqueo conocido | 17/11/2026 |
| D4 | Aprobada la recomendación: eliminar `LegacyAtencionesPage`, `incidencia-popup.tsx` y pruebas viejas, previa verificación de que ningún rol actual las alcanza | 17/11/2026 |
| D5 | Aplicar recomendación: cabecera fija solo en tablas largas (Registro Nuevo, Referidos, Llamadas e Incidencias del Equipo) | 17/11/2026 |
| D6 | Aplicar recomendación: botón de información en rutas con conceptos económicos, solo con datos trazables a reglas/SQL; si falta trazabilidad, no publicar y pedir definición | 17/11/2026 |
| D7 | Aplicar recomendación: migrar las cinco tablas propias a DataTable si conserva toda su información; matrices especiales quedan documentadas | 17/11/2026 |
| D8 | Aplicar recomendación: Abandono Comercial y Mis Bonos no entran en este alcance; Mis Bonos conserva su redirección a Resumen | 17/11/2026 |
