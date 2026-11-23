# 04 · Ola 1 · Carriles de frontend (paralelo)

Cada carril usa el **prompt base** de [07](07-prompts-orquestador-y-agentes.md) §2 más su **bloque específico** de abajo. Todos leen `estandar-ui/00-contexto-maestro.md`, `00-alcance-y-contrato.md` y su inventario de Ola 0.

Plantilla de trabajo común a todo carril (en este orden, sin parar entre pasos):

1. Avisos → `useAlert` (+ `AlertProvider`/`CompensacionPagina`).
2. Estados → `StatusBadge` + diccionario.
3. Tabla → `DataTable` + celdas estándar; eliminar columnas redundantes **solo si el inventario/usuario ya lo aprobó**.
4. Filtros → patrón estándar.
5. Modales → cabecera con X; modal de información si hay datos trazables.
6. Estructura → dividir páginas > 500 líneas en piezas, eliminar código muerto y duplicados.
7. Pruebas → actualizar; `tsc` limpio.
8. Navegador → una pasada por ruta y perfil.
9. Informe del carril.

---

## C1 · Captación (Registro Nuevo + TikTok Live)

**Archivos:** `atenciones/*`, `evidencias/tiktok-clientes*`.
**Punto de partida:** es el piloto, ya está al estándar. Trabajo real:
- Tarjetas KPI y filtro "Todos los estados" con vocabulario viejo (En Seguimiento / Elegibles / No Cumple / Esperando operación). Renombrar etiquetas **sin cambiar las claves del backend** (mapa clave→etiqueta en el front). Si el backend debe devolver otra cosa, ticket B.
- `LegacyAtencionesPage` (3 `<p role="alert">`): decidir con el inventario si se elimina (roles actuales no la usan) o se migra. Si se elimina, borrar también sus pruebas.
- Dividir `clientes-nuevos-page.tsx` (646 líneas): columnas a `clientes-nuevos-columns.tsx`, filtros a `clientes-nuevos-filtros.tsx`, tarjetas a `clientes-nuevos-kpis.tsx`.
- Jefe: cobra solo clientes que él registra (verifica que la columna "Registrado por" y el filtro de colaborador funcionen con su alcance).
**Perfiles a probar:** ATC, Jefe, Administrador (solo lectura).

## C2 · Registros (Referidos, Llamadas, Tarjetas Erróneas)

**Archivos:** `evidencias/referido*`, `referidos*`, `llamada*`, `llamadas-filtros.tsx`, `tarjeta*`.
- Referidos ya es modelo (identidad activa): usarlo como patrón de las otras dos. Revisar estados "Válida/Liberada" (decisión del usuario: se conservan).
- Llamadas y Tarjetas: aplicar estándar completo; paleta según D1.
- Tarjetas Erróneas: **solo ATC y Administrador** (retirada para Jefe). No abrirla por menú ni por `jefatura-route-policy`.
- Formularios: validación en una oración (`validation`), `isInvalid` tras primer intento.
**Perfiles:** ATC, Jefe (Referidos, Llamadas), Administrador.

## C3 · Atención Calificada y Chats por DNI

**Archivos:** `evidencias/calificacion*`, `calificaciones*`, `chats-dni/*`.
- `calificaciones-page.tsx` (477 líneas): separar enlace/QR, gráfico, tabla y acciones en piezas. QR: enlace truncado con copiar/renovar; iconos ver/copiar/descargar; popup al pulsar QR u ojo; paneles de distribución/QR con altura simétrica (ya aprobado; **conservar**).
- Aviso de acciones por `useAlert`. Sin input de conversación Pancake.
- Chats por DNI: DNI único por mes, no crea clientes; mes certificado/adjudicado bloquea registro. Estados: registrado/anulado/certificado en el diccionario.
- "Periodo" con `MonthPicker hideLabel`.
**Perfiles:** ATC, Jefe (Calificaciones), Administrador (certifica Chats por DNI).

## C4 · Meta de Sede e Innovación

**Archivos:** `evidencias/safetypay*`, `meta-sede-*`, `calidad-diaria-panel.tsx`, `innovacion-*`, `otros-bonos-page.tsx`.
- `safetypay-meta-page.tsx` (587 líneas): separar captura, listado, solicitud de revisión/resultado y panel de calidad diaria.
- Estados: reporte pendiente = En revisión; confirmado = No aplica (según regla). Un solo abandono aprobado anula el bono de Meta de Sede del Jefe; mostrar con claridad pero **no** calcular nada en el front.
- Edición/eliminación solo en estado pendiente, **según el servidor**; la UI refleja, no decide.
- Innovación: título/descripción obligatorios, fecha con hora automática, usuario implícito, borrador→enviar/editar/eliminar con confirmación; importe del Jefe lo fija Administración (campo solo visible al Administrador con beneficiario Jefe).
- Cuota diaria "por definir" cuando no hay cuota configurada.
**Perfiles:** ATC, Jefe, Administrador (revisión e importe).

## C5 · Dashboard, Centro de Trabajo y Mis Bonos

**Archivos:** `resumen/*`, `centro-trabajo/*`, `bonos-descuentos/*`.
- `compensaciones-resumen-page.tsx` y otras con `<table>` propia → `DataTable`.
- Tarjetas con vocabulario "En Seguimiento" (Mis Bonos): renombrar según diccionario manteniendo claves.
- Jefe: pestañas Resumen / Bonos / Comisiones / Penalidades (solo consulta); Liderazgo; Mis Observaciones y Consecuencias; aviso de Tolerancia Cero Digital. **Cantidad de tardanza = minutos con unidad visible.**
- Centro de Trabajo: accesos a las mismas rutas autorizadas, Dashboard primero y Asistencia después; Jefe: 13 opciones. Verificar que cada acceso aparece solo si el perfil lo tiene.
- Dinero siempre con `MontoCell`/formato `es-PE`; "—" cuando la consulta falló, nunca "0" engañoso.
**Perfiles:** ATC, Jefe, Administrador.

## C6 · Personal (Asistencia y Colaboradores)

**Archivos:** `asistencia/*`, `colaboradores/*`.
- Asistencia: `<table>` propia → `DataTable`; `asistencia-status-badge.tsx` reconciliado con el diccionario; solicitudes y justificación del Jefe al Administrador.
- Colaboradores: **Jefe = KPIs + datatable, sin ficha**; Administrador conserva ficha/popup/cuentas. Nombre completo (dos palabras sin username), color estable por cargo/sede. Popups con `CompensacionDialogHeader`/`Footer`.
- Conservar decisiones ya cerradas de Colaboradores (usuario vinculado inmutable al editar; cuentas por popup con borrador; baja lógica con confirmación; ficha en cuatro columnas sin CCI).
**Perfiles:** ATC (asistencia), Jefe, Administrador.

## C7 · Incidencias del equipo y Caza de Errores

**Archivos:** `incidencias/*`.
- `incidencias-equipo-page.tsx` (551 líneas): separar tabla/filtros/tarjetas del formulario y del diálogo de operaciones.
- Una tabla con filtro **Recibidas / Enviadas**; modal de registro siempre visible; 7 tipos; DNI → nombre; "Adjuntar operación" (efectivización y pago de deuda reducidos a su raíz).
- El Jefe en "Recibidas": conformidad o descargo con motivo, **nunca aprueba**. Estados de consecuencia en el diccionario (pendiente/aprobada/rechazada).
- Las tres Caza de Errores: extraer un `caza-errores-checkbox-group` común (máx. 2 checkbox por columna, exclusivos donde aplique) y un `caza-errores-shell`. **Conservar al pie de la letra** las opciones y textos cerrados (ver `contexto-actual/08` "Caza de Errores"): no reconstruir desde capturas antiguas.
- Uniforme/Indisciplina del Jefe: **no implementar** hasta la decisión D3; dejar el código tal como está y documentarlo.
- Código muerto: `incidencia-popup.tsx` frente al formulario nuevo y pruebas `incidencia-formulario.test.tsx` (ya fallaban): decidir eliminar o actualizar con el inventario.
**Perfiles:** Jefe, Administrador, ATC (recibe).

## C8 · Navegación y chrome

**Archivos:** `shared/compensaciones-navigation.ts`, `compensacion-destinos.ts`, `breadcrumb.tsx`, `use-atk-brand.ts`, `atk-brand.css`.
- Aplicar D1 (identidad): activación global o por ruta.
- Menú: Jefe con **una** opción "Incidencias del equipo" (grupo Incidencias) en lugar de las tres; breadcrumb coherente ("Incidencias del equipo", no "Reportes de Penalidad").
- Contraste del check de checkbox/radio sobre dorado (pendiente conocido): ajustar en `atk-brand.css` con tokens.
- Verificar claro/oscuro y que el dorado nunca sea texto sobre blanco.
- **No** tocar políticas de ruta (congeladas) salvo pedido aprobado del usuario.
**Perfiles:** todos.
