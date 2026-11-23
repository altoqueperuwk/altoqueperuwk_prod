# 01 · Matriz de rutas por perfil y carril

Rutas, archivos y servicios según el código a 17/11/2026 (`atc-route-policy.ts`, `jefatura-route-policy.ts`, `compensaciones-navigation.ts`, carpetas de `src/features/compensaciones`). **Cada agente verifica la columna "Archivos" antes de empezar**: varias rutas `otros-bonos/*` comparten componente y los nombres pueden haber cambiado.

Leyenda perfiles: **A** = ATC · **J** = Jefe de Sede · **Adm** = Administrador (misma página, otro alcance, debe probarse).

## Carriles (propiedad de archivos)

| Carril | Rutas | Perfiles | Archivos propios (solo este carril los edita) | Riesgo |
| --- | --- | --- | --- | --- |
| **C1 Captación** | Registro Nuevo (`/atenciones`), TikTok Live (`/otros-bonos/tiktok_live`) | A, J, Adm | `atenciones/*`, `evidencias/tiktok-clientes*` | Medio |
| **C2 Registros** | Referidos, Llamadas, Tarjetas Erróneas | A, J (Llamadas, Referidos), Adm | `evidencias/referido*`, `referidos*`, `llamada*`, `llamadas-filtros.tsx`, `tarjeta*`, `tarjetas-*` | Medio |
| **C3 Calificación y chats** | Atención Calificada, Chats por DNI | A, J, Adm | `evidencias/calificacion*`, `calificaciones*`, `chats-dni/*` | Medio |
| **C4 Meta e innovación** | SafetyPay (Meta de Sede), Propuesta de Innovación | A, J, Adm | `evidencias/safetypay*`, `meta-sede-*`, `calidad-diaria-panel.tsx`, `innovacion-*`, parte de `otros-bonos-page.tsx` (innovación) | Alto (Meta de Sede de Jefe: cuota, revisión) |
| **C5 Dashboard y Centro** | Dashboard/Resumen (incluye pestañas Resumen/Bonos/Comisiones/Penalidades del Jefe, Liderazgo, Mis Observaciones y Consecuencias), Centro de Trabajo, Mis Bonos y Descuentos | A, J, Adm | `resumen/*`, `centro-trabajo/*`, `bonos-descuentos/*` | Alto (muestra dinero) |
| **C6 Personal** | Asistencia, Colaboradores (Jefe: solo consulta, sin ficha) | A (asistencia), J, Adm | `asistencia/*`, `colaboradores/*` | Alto (formularios largos y tabla `<table>` propia) |
| **C7 Incidencias del equipo** | Incidencias del equipo, Mal Flujo SafetyPay, Conversación al Aire, Error en Registro o Código | J, Adm (A recibe) | `incidencias/*` | Alto (flujo económico por consecuencia) |
| **C8 Navegación y chrome** | Menú, breadcrumb, Centro (accesos), redirecciones, identidad global | A, J, Adm | `shared/compensaciones-navigation.ts`, `compensacion-destinos.ts`, `components/application/breadcrumb.tsx`, `use-atk-brand`, `atk-brand.css` | Medio (afecta a todos) |
| **B Backend** | Tickets de [05-backend.md](05-backend.md) | todos | `backend/backend_implementacion/13x+*.sql` y scripts de prueba | Alto |
| **QA** | Integración Ola 2 | todos | solo pruebas y capturas | — |

Un archivo pertenece a **un** carril. Si dos carriles necesitan el mismo archivo, lo edita el carril dueño o el orquestador; el otro pide el cambio por el protocolo de [02](02-arquitectura-orquestacion.md) §5.

## Detalle por ruta

### Registros (ATC y Jefe)

| Ruta | Perfiles | Archivos (verificar) | Servicio / RPC | Notas cerradas relevantes |
| --- | --- | --- | --- | --- |
| `/compensaciones/atenciones` | A, J, Adm (solo lectura) | `atenciones/atenciones-page.tsx` (`LegacyAtencionesPage` para roles sin acceso: decidir), `clientes-nuevos-page.tsx`, `cliente-nuevo-form.tsx`, `captacion-*-dialog.tsx` | `clientes-nuevos.service.ts` (6 RPC), SQL127 | **Piloto**. Pendiente: tarjetas y filtro de estado con vocabulario viejo (En Seguimiento / Elegibles / No Cumple). Valores atados a claves del backend. |
| `/compensaciones/otros-bonos/tiktok_live` | A, J, Adm | reutiliza `ClientesNuevosPage tiktok` | `tiktok-clientes.service.ts` | Captura LIVE obligatoria; Jefe cobra solo clientes que registra. |
| `/compensaciones/referidos` | A, J, Adm | `evidencias/referidos-page.tsx`, `referido-*.tsx` | `referidos.service.ts` (11 RPC), SQL128 | ✅ identidad ya activa. Modelo de referencia. |
| `/compensaciones/llamadas` | A, J, Adm | `evidencias/` (`llamada-form`, `llamada-actions`, `llamadas-filtros`) | SQL129 | ATC no recibe RPC administrativas de edición/anulación. |
| `/compensaciones/tarjetas-erroneas` | A, Adm | `tarjeta-tercero-form`, `tarjeta-adjuntar-popup` | `tarjetas-evidence.service.ts`, SQL130 | Evidencia privada adjunta + URL histórica. **Retirada para Jefe.** |
| `/compensaciones/calificaciones` | A, J, Adm | `calificaciones-page.tsx` (477 líneas), `calificacion-*` | `calificacion-publica.service.ts`, `calificacion-operaciones.service.ts` | QR/enlace integrado; ATC vincula operaciones del mismo DNI; sin input Pancake. |
| `/compensaciones/chats-dni` | A, Adm | `chats-dni/chats-dni-page.tsx` | `chats-dni.service.ts` (5 RPC), SQL122 | DNI único por mes; no crea clientes. Solo si el mes no tiene Pancake. |

### Bonos

| Ruta | Perfiles | Archivos | Notas |
| --- | --- | --- | --- |
| `/compensaciones/otros-bonos/meta_sede_safetypay` | A, J, Adm | `safetypay-meta-page.tsx` (587 líneas), `safetypay-registro*`, `meta-sede-revision-*`, `calidad-diaria-panel.tsx` | Captura registra en Interbank/SafetyPay; ATC ve su sede; edición/eliminación solo pendiente. Cuota diaria por sede en Configuración (SQL116). |
| `/compensaciones/otros-bonos/propuesta_innovacion` | A, J, Adm | `otros-bonos-page.tsx`, `innovacion-propuesta-dialog.tsx` | Título y descripción obligatorios; borrador/enviar/editar/eliminar con confirmación; Jefe: importe lo fija Administración (SQL120). |

### Personal y General

| Ruta | Perfiles | Archivos | Notas |
| --- | --- | --- | --- |
| `/compensaciones/resumen` | A, J, Adm | `resumen/compensaciones-resumen-page.tsx` (`<table>` propia), `dashboard-personal.tsx`, `jefatura-page.tsx` | Resumen personal por concepto. Jefe: Liderazgo, Mis Observaciones y Consecuencias, pestañas Resumen/Bonos/Comisiones/Penalidades. Tolerancia Cero Digital como aviso. |
| `/compensaciones/resumen?vista=centro` | A, J | `centro-trabajo/centro-trabajo-page.tsx` | Accesos rápidos a las mismas rutas autorizadas; Dashboard primero, Asistencia después. 13 opciones para Jefe. |
| `/compensaciones/mis-bonos-descuentos` | A→resumen | `bonos-descuentos/bonos-descuentos-page.tsx` (654 líneas) | Redirección para ATC; el componente es compartido. |
| `/compensaciones/asistencia` | A, J, Adm | `asistencia/asistencia-page.tsx` (552 líneas, `<table>` propia), `asistencia-status-badge.tsx` | El Jefe envía justificación al Administrador. |
| `/compensaciones/colaboradores` | J, Adm | `colaboradores/colaboradores-page.tsx` (489 líneas) | **Jefe: solo KPIs y datatable de su equipo, sin ficha.** Nombre completo para todos. |

### Control (Jefe)

| Ruta | Perfiles | Archivos | Notas |
| --- | --- | --- | --- |
| `/compensaciones/incidencias` ("Incidencias del equipo") | J, Adm; A recibe | `incidencias-equipo-page.tsx` (551 líneas), `incidencia-equipo-form.tsx`, `operaciones-adjuntar-dialog.tsx` | Una tabla Recibidas/Enviadas; formulario siempre visible; 7 tipos; adjuntar operación por DNI/código (SQL124/125/131). |
| `/compensaciones/mal-flujo-safetypay` | J, Adm | `caza-errores-option-page.tsx`, `caza-errores-form.tsx` | Observaciones: Monto vacío/erróneo, Código vacío. |
| `/compensaciones/conversacion-al-aire` | J, Adm | `conversacion-proceso-form.tsx` | Abandono de chat / Proceso al aire; observaciones siempre visibles; máx. 2 checkbox por columna. |
| `/compensaciones/error-registro-codigo` | J, Adm | `error-registro-form.tsx` | Error de datos / Registro Manual / Códigos; selector del dato errado. |

## Código muerto y duplicados a resolver (candidatos)

- `LegacyAtencionesPage` en `atenciones/atenciones-page.tsx`: 3 `<p role="alert">` viejos; usado solo por roles sin acceso actual.
- `incidencia-popup.tsx` (panel anterior) frente a `incidencia-equipo-form.tsx`; pruebas viejas `incidencia-formulario.test.tsx` (ver `plan-trabajo/01` Paquete K, límite 7).
- Tres formularios de Caza de Errores con lógica repetida de checkboxes y observaciones.
- `colaborador-detail-drawer.tsx` ya eliminado: confirmar que no quedan imports.
- Funciones de formato duplicadas entre páginas (usar `compensacion-formato.ts`).
