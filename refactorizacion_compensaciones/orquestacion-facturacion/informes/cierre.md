# Informe de cierre · Facturación (Ola 2)

Fecha: 19/11/2026. Entorno: desarrollo (localhost:5173), con los usuarios de desarrollo de cada perfil. Mes en pantalla: noviembre 2026, sin registros para Facturación, por lo que las tablas se vieron **vacías**.

## Verificación técnica

| Paso | Resultado |
| --- | --- |
| `npx tsc --noEmit -p tsconfig.app.json` | Sin errores |
| `npx vitest run src/features/compensaciones` (timeout 30 s) | Verde; con el timeout por defecto hay timeouts aislados por carga |
| `npx vitest run src/components` | Verde |
| Prettier sobre archivos tocados | Corregidos 3 archivos |

## Navegador

**Facturación (visto de verdad)**
- Menú: Centro de Trabajo, Dashboard, Asistencia, Mi ficha, Referidos, Puntualidad y Disciplina, Propuesta de Innovación, Auditoría de Pagos, Incidencias del equipo, más bancos y Cierre de Caja. Coincide con la definición; sin Mis Bonos ni Evidencias.
- URL directa: `mis-bonos-descuentos` redirige al Dashboard; `evidencias` y `liquidaciones` dan 403.
- Las 9 rutas cargan. Centro de Trabajo muestra 8 opciones, entre ellas Mi ficha e Incidencias del equipo.
- Auditoría de Pagos: filtro Pendiente/Aprobado/Rechazado, columna Liquidación, "Monto efectivizado", "Valida: Gerencia".
- Incidencias del equipo: solo lectura (sin formulario), "Penalidades Aprobadas", filtro de tres estados, cabecera "Colaborador".
- **No visto:** filas con datos (flecha de Origen con datos reales, registro liquidado en Auditoría), ancho laptop, modo oscuro.

**Otros perfiles (sesión iniciada y pantalla principal vista)**
- Administrador: Colaboradores, Evidencias, Auditoría de Pagos (con "Registrado por") e Incidencias (con formulario) sin cambios.
- ATC: menú y Dashboard sin cambios (su menú no incluye Colaboradores, como antes).
- Jefe de Sede: "Colaboradores" e Incidencias con formulario sin cambios.
- Pagos y Marketing: menú y Dashboard sin cambios.

## Hallazgos abiertos

1. **(Etiquetas repetidas: corregido; queda el mapeo a tres estados)** Filtro de Estado con etiquetas repetidas o fuera del vocabulario, causado por el diccionario `compensacion-estados.ts` (congelado):
   - Dashboard (todos los perfiles): Pendiente repetido, Cumple, Pago parcial, Pagado, Sin operación, etc. Es el punto 2 del pedido C-2; la RPC `f_get_compensacion_mis_dashboard` filtra por códigos de seguimiento y no por Aprobado/Rechazado.
   - Referidos (Rechazado ×2), Puntualidad (Pendiente ×3), Propuesta de Innovación (Pendiente ×2, Rechazado ×2, Liquidado).
2. Los carriles dieron por cumplidas Puntualidad, Innovación y Referidos en el punto anterior; el navegador muestra que no lo estaban.
3. Texto "importes" en el Dashboard: corregido a "montos" durante esta ola.
4. Pendientes por confirmar: validadores de uniforme, indisciplina y referido (no se muestran).
5. "Mi ficha" se aplicó también como título de página para ATC (antes "Mi Ficha").

## Corrección de filtros (19/11/2026, después del cierre)

Nuevo `opcionesEstado` en `compensacion-estados.ts`: un filtro no repite etiquetas y conserva la primera clave del servidor. Aplicado en Referidos, Puntualidad, Propuesta de Innovación (y demás listas de `evidencias-content.tsx`) y Dashboard. Visto en el navegador:
- Referidos: Pendiente, Aprobado, Rechazado.
- Puntualidad: Conserva, No cumple, Pendiente, No aplica (el filtro compara por etiqueta, así que cubre todas las claves que se ven "Pendiente").
- Propuesta de Innovación: Pendiente, Aprobado, Rechazado, Liquidado.
- Dashboard: Pendiente, Cumple, Aprobado, Pago parcial, Pagado, Sin operación, Provisional, En implementación.

Límites conocidos: en Referidos, Innovación y Dashboard el filtro lo resuelve el servidor por clave exacta, así que los registros con la clave oculta (Anulado, Borrador, Operación pendiente, En revisión) solo aparecen con "Todos los estados". Innovación conserva "Liquidado" y el Dashboard conserva los estados de seguimiento; reducirlos a tres estados requiere decidir el mapeo en SQL (pedido C-2, punto 2, sigue abierto).

## Siguiente

Ola 3 de refinación: resolver el hallazgo 1 (decidir si el filtro de estado se mapea en SQL o solo en la pantalla), probar con datos reales (octubre u otro mes con registros), laptop y modo oscuro. Ningún commit.

## Ola 3 · datos reales (19/11/2026)

Datos de prueba en desarrollo (Facturación, noviembre 2026): reportes de Auditoría 216 y 218 (pendientes), 217 (rechazado) y 219 (error de pago aprobado, S/ 20.00, vinculado a una operación). Son datos de prueba; se pueden borrar.

Visto con datos:
- Auditoría de Pagos: Aprobado, Pendiente y Rechazado con su Liquidación "No", "Sin vincular", "Por confirmar" y Monto efectivizado S/ 1,500.00 en el aprobado. Sin scroll interno ni horizontal en 1366 px; modo oscuro correcto.
- Dashboard: filas con Origen "Auditoría de Pagos" y flecha a `/compensaciones/auditoria-activa`; ayuda del concepto con "Valida: Gerencia". El filtro por grupo (SQL 139 instalado) responde sin error.

Hallazgos:
1. El reporte aprobado (219) aparece en el Dashboard como **Pendiente** porque el motor lo marca PROVISIONAL (monto aún no consolidado) y el mapeo acordado agrupa Provisional como Pendiente. Contradice el "Aprobado" de Auditoría. Decisión: tratar PROVISIONAL como Aprobado cuando el registro ya está aprobado, o mantenerlo.
2. El reporte rechazado (217) no aparece en el Dashboard (el motor lo excluye); el grupo Rechazado queda vacío en la práctica.
3. En Auditoría la columna Acciones queda pegada al borde derecho a 1366 px.
4. Pendiente: validadores de uniforme, indisciplina y referido; "Liquidado" en el filtro de Innovación.

**Ajuste aplicado:** Provisional y En implementación con `pendiente=false` (monto ya calculado) cuentan como Aprobado (SQL 139 actualizado e instalado en desarrollo; espejo `grupoDeEstado(valor, pendiente)`). Verificado: el reporte 219 aparece Aprobado en el Dashboard y el filtro por grupo reparte Facturación 2 Pendiente / 1 Aprobado, ATC 6/3.

## Pendientes menores cerrados

- Validadores: Uniforme e Indisciplina de Facturación muestran "Valida: Gerencia" (la definición dice que son penalidades que aplica Gerencia). Referido no se toca: es un concepto compartido con ATC y Jefe y no tiene validador distinto.
- "Liquidado" en el filtro de Innovación: se conserva. Es un estado que la pantalla ya muestra y el servidor filtra por clave exacta; quitarlo dejaría esos registros sin filtro propio.
- Columna Acciones en Auditoría: `ColumnDef` admite `minWidth`; Estado (110) y Liquidación (100) lo usan. A 1366 px la tabla ya no se desborda.

## Ola 4 · Plan de pendientes (19/11/2026, ejecutado de punta a punta)

Plan: `../plan-trabajo/pendientes-facturacion-pagos-marketing.md`. Sin commit. tsc limpio; 1897 pruebas en verde (suite de compensaciones y components).

Backend instalado en desarrollo: SQL 149 (Asistente Virtual sin Tardanza en el filtro del Dashboard), 150 (lista de Error en datos manuales de Pagos), 151 (Puntualidad para Pagos y Marketing en el contexto del servidor).

Frontend:
- Dashboard (todos los perfiles): la advertencia EVENTO_PENDIENTE ya no oculta los KPI (los pendientes se cuentan aparte y no se suman). Si una fuente aprobada queda en revisión, el KPI dice "Por revisar: una fuente aprobada está en revisión" en vez de solo "—".
- Dashboard: la primera falta de Uniforme o Indisciplina del mes (monto 0) muestra "Pierde Puntualidad" en vez de "−S/ 0.00".
- Puntualidad: las tablas de Uniforme e Indisciplina agrupan el estado como el Dashboard (PROVISIONAL con monto = Aprobado). Marketing no ve monto de Tardanza (solo minutos informativos).
- Incidencias de solo lectura (Facturación, Pagos, Marketing): abre en "Todos", sin bandejas; Facturación se llama "Incidencias" (título y menú).
- Jefe de Tienda: la ruta de Recuperación abre la pantalla de Marketing con revisión (antes caía en la pantalla genérica).
- `grupoDeEstado`: corregida la expresión regular de espacios (`/s+/`).

Navegador (1366 px, oscuro), con los usuarios de desarrollo: Pagos Operador (Dashboard con KPI S/ 2.00 y S/ 58.00, tooltip "Monto de tu cargo", Auditoría con 2 registros, Control de Pagos, Asistencia 15 jornadas, Puntualidad, Incidencias), Marketing (Dashboard con "Pierde Puntualidad", Puntualidad), Jefe de sede (Alerta y Recuperación con "Revisar registro"; Video Viral 403; aprobar Recuperación de prueba lo frena el servidor por regla de campaña), Facturación (Dashboard, Auditoría 216–219, Incidencias, Puntualidad), ATC y Administrador sin regresión. Sin desborde horizontal.

Datos: `pagos-registros-prueba.cjs` recargado (eventos 378–382; las operaciones 807/808 ahora llevan monto de depósito para que la fuente sea vigente).
