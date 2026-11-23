# 00 · Alcance y contrato

## 1. Perfil y fuentes de verdad

| Dato | Valor |
| --- | --- |
| Perfil | Marketing, rol 6 (`isMarketing`). Cargo Diseño y Marketing (S/ 1,500). Sin Tardanza. Sin Sistema, Reportes ni Dashboard de Operaciones |
| Política de rutas | `src/features/compensaciones/shared/marketing-route-policy.ts` (solo restringe; nunca concede) |
| Definición cerrada | `../perfiles-facturacion-pagos-marketing/marketing/` (`01` estado, `02` definición, `03` decisiones) |
| Reglas del esquema | Esquema 12, sección Diseño y Marketing |
| Catálogo servidor | 9 conceptos, todos ya existen |

## 2. Menú objetivo

| Grupo | Opción | Ruta |
| --- | --- | --- |
| General | Centro de Trabajo | `/compensaciones/resumen?vista=centro` |
| General | Dashboard | `/compensaciones/resumen` |
| Personal | Asistencia | `/compensaciones/asistencia` |
| Personal | **Incidencias** (nuevo, solo lectura, solo propias) | `/compensaciones/incidencias` |
| Registros | Referidos | `/compensaciones/referidos` |
| Registros | TikTok Live | `/compensaciones/otros-bonos/tiktok_live` |
| Registros | **Video Viral** (separado) | `/compensaciones/otros-bonos/video_viral` |
| Registros | **Recuperación** (separado) | `/compensaciones/otros-bonos/recuperacion_cliente` |
| Registros | Alerta Temprana | `/compensaciones/otros-bonos/alerta_temprana` |
| Bonos | **Puntualidad y Disciplina** (nuevo) | `/compensaciones/otros-bonos/bono_puntualidad` |
| Bonos | Propuesta de Innovación | `/compensaciones/otros-bonos/propuesta_innovacion` |

Hoy Campañas de Marketing es una sola entrada con tres formularios (Registrar Campaña, Registrar Video, Clientes Recuperados). **Se retira de la política:** `mis-bonos-descuentos` (ya fuera del menú; la guarda redirige al Dashboard).

## 3. Reglas cerradas que NO pueden cambiar

1. Montos y tarifas salen de la configuración del servidor, nunca de constantes visuales.
2. **Dashboard solo informativo:** Origen + flecha "Ver en <opción>"; editar o cambiar de estado se hace en la opción de origen.
3. **Un solo estado de acción:** Pendiente, Aprobado, Rechazado. Salen "Estado de validación" y "Liquidado" del filtro; las métricas (vistas, likes, comentarios) son datos de la fila.
4. **Vocabulario:** Monto; nunca "Importe".
5. **Video Viral:** métricas cargadas a mano con evidencia (10,000 vistas, 500 likes, 5 comentarios; S/ 50). Sin API de redes sociales.
6. **Recuperación:** Marketing registra al cliente con evidencia de la campaña; el sistema verifica los 60 días de inactividad con las operaciones; **valida el Jefe de Tienda**; S/ 5 por cliente.
7. **Alerta Temprana:** **aprueba el Jefe de Tienda**; de su aprobación nacen el bono de Marketing (S/ 0.50) y la penalidad del asesor responsable. La contrapartida es visible: el Dashboard del asesor muestra la penalidad ligada y el de Marketing el bono, enlazados a la misma alerta. El monto se descuenta al asesor.
8. **TikTok Live:** pantalla compartida con la regla de Marketing (S/ 1.00).
9. **Uniforme e Indisciplina:** vista de lectura de Incidencias con solo las propias; la flecha del Dashboard lleva ahí.
10. Marketing **no tiene Tardanza como penalidad**: sin tarifa ni descuento por minuto. La Asistencia puede mostrar los minutos tarde como dato informativo de la marcación (decisión del orquestador, pedido c-3).
11. Menú ≠ autorización: cada RPC valida usuario, estado y versión.
12. No cambiar tarifas, cálculos ni facultades de otros perfiles. Toda página compartida se prueba también con Administrador, ATC, Jefe, Facturación y Pagos.

## 4. Qué significa "terminado" por ruta

- [ ] Avisos con `useAlert`; estados con `StatusBadge` y `compensacion-estados.ts`.
- [ ] Tabla con `CompensacionDataTable`, cabeceras del glosario, sin scroll vertical interno y sin desborde a 1366 px (`minWidth` por columna si hace falta).
- [ ] Filtros de estado sin opciones repetidas (`opcionesEstado`).
- [ ] Sin "Importe"; sin código muerto.
- [ ] `npx tsc --noEmit -p tsconfig.app.json` limpio y pruebas de su carpeta en verde (con Marketing y con Administrador).
- [ ] Vista en el navegador con el usuario Marketing de desarrollo, **con datos** (ver [05](05-backend.md) §3). La hace el orquestador en la Ola 2.
- [ ] Informe de media página en `informes/<carril>.md`.

## 5. Estado de partida (19/11/2026)

- Menú real: Centro de Trabajo, Dashboard, Asistencia, Referidos, Propuesta de Innovación, TikTok Live, Campañas de Marketing, Alerta Temprana. Faltan Puntualidad e Incidencias; Campañas está sin separar.
- `marketing-route-policy.ts` lista `mis-bonos-descuentos` y no lista `otros-bonos/bono_puntualidad` ni `incidencias`.
- El mapa de Origen conoce Puntualidad, Innovación, Referido y TikTok Live. **Faltan 5:** `BONO_VIDEO_VIRAL`, `BONO_RECUPERACION`, `COMISION_ALERTA_TEMPRANA`, `MKT_UNIFORME`, `MKT_INDISCIPLINA`. Existe una prueba en `compensacion-origen.test.ts` que hoy espera `null` para `MKT_UNIFORME` y `BONO_VIDEO_VIRAL`: se actualiza en la Ola 0.
- Campañas: `marketing/marketing-capturas-page.tsx` (742 líneas) con filtro de Estado repetido y "Liquidado"; columna "Estado de validación".
- La guarda ya redirige `mis-bonos-descuentos` al Dashboard para Marketing; `CompensacionRouteGuard` solo bloquea con 403 rutas fuera de la política.
- Backend: SQL hasta el 143. Lección de Pagos: la lista blanca del servidor por rol (`f_private_compensacion_*_ruta_permitida`) y el contexto de Incidencias pueden rechazar al rol; se revisa en el carril D antes de la QA.
- Lecciones de Pagos/Facturación: sembrar datos antes de la QA; la guarda debe redirigir antes de dar 403; renombrar etiquetas de menú que digan "del equipo"; el Dashboard ya agrupa estados en tres.
