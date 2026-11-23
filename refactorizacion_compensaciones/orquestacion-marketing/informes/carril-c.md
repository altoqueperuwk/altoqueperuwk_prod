# Informe Carril C · Marketing (19/11/2026)

## Hecho
- **C1 Dashboard:** el mapa de Origen (Ola 0) cubre los 9 conceptos; `DashboardPersonal` muestra Origen, flecha "Ver en <opción>", ayuda (regla y "Valida: Jefe de Tienda" en Recuperación y Alerta Temprana) y filtro por grupo Pendiente/Aprobado/Rechazado. Sin cambios en `dashboard-personal.tsx`.
- **C2 Centro (rama Marketing):** `getCompensationDestinations(..., separateCampaigns = profile.isMarketing)`; tarjetas Dashboard, Asistencia, Puntualidad y Disciplina (tras Asistencia, sin mención a tardanzas), Incidencias (consulta propia, grupo Consultar Resultados), Referidos, TikTok Live, Video Viral, Recuperación, Alerta Temprana e Innovación; sin vistas `?concepto=`, sin Mis Bonos/Colaboradores/Liquidaciones. Solo salen si el servidor concede la ruta. Otros perfiles sin cambio (Recuperación sigue oculta con Video Viral fuera de Marketing).
- **C3 Verificación (lectura de código):**
  - Referidos, TikTok Live e Innovación: `evidencias-content`/`evidencia-popup` ya tratan a Marketing como vista personal (`isAdvisor` incluye `isMarketing`; `advisorCanRegisterBonus` permite TikTok e Innovación). `referidos-page` no ramifica por perfil (alcance lo define el servidor; confirmar en Ola 2).
  - Asistencia: vista personal para Marketing, pero muestra columna "Min. tarde" y tarjeta "Tardanzas" (sin tarifa ni penalidad). Ver pedido c-3.
  - Puntualidad: **abre la vista de gestión con Marketing** y la tabla de descuentos no acepta `MKT_*`. Ver pedido c-2.
- **C4 Pruebas:** `dashboard-personal.test.tsx` (+4 con Marketing), `centro-trabajo-page.test.tsx` (+3, 1 ajustado: Marketing ahora ve Incidencias).

## Verificación
- `vitest` (timeout 30 s, 3 workers) en centro-trabajo, resumen y shared: 692 en verde, 1 omitida.
- `tsc`: único error en `marketing/marketing-capturas-page.tsx(216)` (Carril A, edición en curso); nada en mis archivos.
- Prettier aplicado.
- **No visto en navegador** (sin credenciales): falta ver con datos, 1366 px y oscuro (Ola 2).

## Pedidos
- `pedidos/c-1.md`: etiquetas y descripciones de Video Viral y Recuperación en `compensacion-destinos.ts` (hoy ambas "Campañas de Marketing"; el Centro muestra dos tarjetas con el mismo título hasta aplicarlo).
- `pedidos/c-2.md`: `puntualidad-page.tsx` y `descuento-personal-table.tsx` para Marketing con `MKT_UNIFORME` / `MKT_INDISCIPLINA`; D1 debe confirmar que la RPC los devuelve al rol 6. Decidir además si lleva `valida: "Gerencia"` (pendiente heredado).
- `pedidos/c-3.md`: Tardanza visible en Asistencia para Marketing (regla 10).
