# 08 · Inventario completo de rutas de Compensaciones

Alcance: **todas** las rutas bajo `/compensaciones/*`, tal como las define `src/features/compensaciones/shared/compensaciones-navigation.ts` (única fuente de nombres, grupos y orden). Quedan **fuera** los demás módulos del menú (Operaciones, Sistema, Reportes generales, Atención al Cliente) y cualquier cosa bajo `/operaciones/*`.

Este archivo es la lista autoritativa para el prompt `06-aplicar-por-ruta.md`: cada fila es una pantalla a migrar, de a una. La columna "Archivos" indica dónde empezar a buscar; verifica la ruta real en el enrutador y en la navegación antes de empezar, porque varias rutas `otros-bonos/*` comparten componente.

Estado: ✅ migrada · 🔄 en curso · ⬜ pendiente. Actualiza esta columna al cerrar cada ruta.

## General

| Estado | Ruta                                              | Menú              | Archivos                                                                               |
| ------ | ------------------------------------------------- | ----------------- | -------------------------------------------------------------------------------------- |
| ✅     | `/compensaciones/resumen?vista=centro`            | Centro de Trabajo | `centro-trabajo/centro-trabajo-page.tsx`                                               |
| ✅     | `/compensaciones/resumen`                         | Dashboard         | `resumen/compensaciones-resumen-page.tsx`, `jefatura-page.tsx`, `facturacion-page.tsx` |
| ✅     | Control de Pagos (`compensationPagosControlHref`) | Control de Pagos  | `pagos/pagos-control-page.tsx`                                                         |

## Personal

| Estado | Ruta                             | Menú                | Archivos                                                              |
| ------ | -------------------------------- | ------------------- | --------------------------------------------------------------------- |
| ✅     | `/compensaciones/asistencia`     | Asistencia          | `asistencia/asistencia-page.tsx`, `asistencia-status-badge.tsx`       |
| ✅     | `/compensaciones/colaboradores`  | Colaboradores       | `colaboradores/colaboradores-page.tsx` y popups                       |
| ✅     | `/compensaciones/calificaciones` | Atención Calificada | `evidencias/calificaciones-page.tsx`, `calificacion-publica-page.tsx` |

## Registros

| Estado | Ruta                                               | Menú                  | Archivos                                                                                 |
| ------ | -------------------------------------------------- | --------------------- | ---------------------------------------------------------------------------------------- |
| ✅     | `/compensaciones/otros-bonos/meta_sede_safetypay`  | SafetyPay             | `evidencias/safetypay-meta-page.tsx`                                                     |
| ✅     | `/compensaciones/referidos`                        | Referidos             | `evidencias/referidos-page.tsx` (ver `06-referidos-verificacion.md`)                     |
| ✅     | `/compensaciones/llamadas`                         | Llamadas              | frontend verificado y SQL129 instalado en desarrollo (ver `06-llamadas-verificacion.md`) |
| ✅     | `/compensaciones/tarjetas-erroneas`                | Tarjetas Erróneas     | frontend verificado y SQL130 instalado en desarrollo (ver `06-tarjetas-verificacion.md`) |
| ✅     | `/compensaciones/atenciones`                       | Registro Nuevo        | piloto: `atenciones/clientes-nuevos-page.tsx`                                            |
| ✅     | `/compensaciones/otros-bonos/recuperacion_cliente` | Campañas de Marketing | `marketing/marketing-capturas-page.tsx`, `evidencias/otros-bonos-page.tsx`               |
| 🔄     | `/compensaciones/otros-bonos/reporte_abandono`     | Abandono Comercial    | bloqueado visual: requiere Pagos; rama Pagos homologada y probada                        |

## Bonos

| Estado | Ruta                                                     | Menú                                | Archivos                                                                                    |
| ------ | -------------------------------------------------------- | ----------------------------------- | ------------------------------------------------------------------------------------------- |
| ✅     | `/compensaciones/otros-bonos/bono_puntualidad`           | Puntualidad y Disciplina            | `evidencias/puntualidad-page.tsx`, `tardanza-personal-page.tsx`, `bono-automatico-page.tsx` |
| ✅     | `/compensaciones/otros-bonos/propuesta_innovacion`       | Propuesta de Innovación             | `evidencias/otros-bonos-page.tsx`                                                           |
| ✅     | `/compensaciones/otros-bonos/tiktok_live`                | TikTok Live                         | comparte `ClientesNuevosPage` (`atenciones/`) vía `evidencias/tiktok-clientes-page`         |
| 🔄     | `/compensaciones/mis-bonos-descuentos`                   | Mis Bonos y Descuentos              | bloqueado: URL restringida/retirada; componente compartido homologado y probado             |
| ✅     | `/compensaciones/otros-bonos/liderazgo_subordinado`      | Bono Liderazgo                      | `evidencias/liderazgo-page.tsx`, `liderazgo-detail-dialog.tsx`                              |
| ✅     | `/compensaciones/otros-bonos/colaborador_mes_atenciones` | Colaborador del Mes                 | `evidencias/bono-mes-admin-page.tsx`, `colaborador-mes-personal-page.tsx`                   |
| ✅     | `/compensaciones/otros-bonos/video_viral`                | Campañas de Marketing (video viral) | `evidencias/otros-bonos-page.tsx`, `marketing/`                                             |

## Control

| Estado | Ruta                                                | Menú                           | Archivos                                                                  |
| ------ | --------------------------------------------------- | ------------------------------ | ------------------------------------------------------------------------- |
| ✅     | `/compensaciones/auditoria-activa`                  | Auditoría de Pagos             | `evidencias/facturacion-auditoria-page.tsx`, `pagos-detecciones-page.tsx` |
| ✅     | `/compensaciones/mal-flujo-safetypay`               | Mal Flujo SafetyPay            | `incidencias/caza-errores-option-page.tsx`                                |
| ✅     | `/compensaciones/conversacion-al-aire`              | Conversación al Aire           | `incidencias/caza-errores-option-page.tsx`                                |
| ✅     | `/compensaciones/error-registro-codigo`             | Error en Registro o Código     | `incidencias/caza-errores-option-page.tsx`                                |
| ✅     | `/compensaciones/incidencias`                       | Reportes de Penalidad          | `incidencias/incidencias-page.tsx`, `incidencias-equipo-page.tsx`         |
| ✅     | `/compensaciones/incidencias?concepto=uniforme`     | Falta de Uniforme Completo     | vista administrativa homologada; acceso de Jefatura retirado              |
| ✅     | `/compensaciones/incidencias?concepto=indisciplina` | Indisciplina Recurrente Activa | vista administrativa homologada; acceso de Jefatura retirado              |
| ✅     | `/compensaciones/evidencias`                        | Evidencias                     | `evidencias/evidencias-page.tsx`, `evidencia-detail-modal.tsx`            |
| ✅     | `/compensaciones/otros-bonos/alerta_temprana`       | Alerta Temprana                | `marketing/marketing-capturas-page.tsx`                                   |

## Liquidaciones

| Estado | Ruta                            | Menú           | Archivos                                                               |
| ------ | ------------------------------- | -------------- | ---------------------------------------------------------------------- |
| ✅     | `/compensaciones/liquidaciones` | Sueldos        | `liquidaciones/liquidaciones-page.tsx`, `liquidacion-detail-modal.tsx` |
| ✅     | `/compensaciones/cierres`       | Cierre Mensual | `cierres/cierres-page.tsx`, `cierre-detail-modal.tsx`                  |

## Gestión de Bonos

| Estado | Ruta                            | Menú                         | Archivos                                               |
| ------ | ------------------------------- | ---------------------------- | ------------------------------------------------------ |
| ✅     | `/compensaciones/configuracion` | Administración               | `configuracion/configuracion-page.tsx` y sub-secciones |
| ✅     | `/compensaciones/reportes`      | Reportes (de Compensaciones) | `reportes/reportes-page.tsx`                           |

## Fuera del menú pero dentro de Compensaciones

Revisar y decidir con el usuario si entran al estándar: `administracion/admin-centro-page.tsx`, `admin-dashboard-page.tsx`, `chats-dni/chats-dni-page.tsx`, `pancake-adjudicacion/pancake-adjudicacion-page.tsx`, y diálogos compartidos (`shared/compensacion-panel.tsx`, `compensacion-registro.tsx`).

## Reglas de uso

- Ejecución actualizada por el usuario: lotes en paralelo con escritores separados por carpeta/componentes compartidos. Lote 1 Registros/Bonos; lote 2 Control; lote 3 Personal/General/Liquidaciones/Gestión. Sin cambios económicos ni de permisos.
- Una ruta se marca ✅ solo con las pruebas de su carpeta en verde, revisión en navegador con al menos un perfil que la vea y el informe de verificación guardado en esta carpeta (`06-<ruta>-verificacion.md`).
- Verificación por lote: tipos globales, Vitest de Compensaciones y componentes, Prettier una vez y una pasada/captura por ruta accesible. Documentar perfiles sin revisar y bloqueos; usar únicamente las cuentas locales de desarrollo autorizadas en la conversación, sin persistir credenciales. Un informe corto por ruta, sin repetir reportes previos.
- No tocar `/operaciones/*` ni módulos externos a Compensaciones.

## Lote 1: cerrado

Cinco entradas con código y pasada visual terminados y marcados ✅; global 1784 correctas, cero fallos, 14 omitidas; tipos limpios. Abandono Comercial: código Pagos homologado y probado; bloqueado visual por falta de sesión de Pagos, Administración monta otra rama. Mis Bonos y Descuentos: componente homologado y probado; URL administrativa sin acceso y ATC redirige al Dashboard (verificar integración en Lote 3). SQL131 continúa preparado, sin instalar, reservado al lote Control.

## Lote 2: cerrado en presentación

Las nueve entradas de Control quedaron homologadas y revisadas visualmente con los perfiles disponibles. La ejecución global obtuvo 1780 pruebas correctas y cinco fallos: tres se corrigieron y el control dirigido posterior cerró 14/14; el fallo de Pagos se trasladó al Lote 3 y SafetyPay conserva una intermitencia conocida. SQL131 sigue preparado, sin instalar: mejora la búsqueda exacta por documento, pero no bloquea el cierre visual.

## Lote 3: cerrado

Personal, General, Liquidaciones y Gestión de Bonos quedaron homologados, formateados y revisados en navegador a 1280 px sin desborde. Los tres frentes dirigidos sumaron 485 pruebas correctas y cinco omitidas; el barrido global final cerró con 1804 correctas, cero fallos y 14 omitidas. Tipos limpios. `/compensaciones` redirige según perfil, por lo que Centro de Trabajo se registra con su ruta efectiva `resumen?vista=centro`.
