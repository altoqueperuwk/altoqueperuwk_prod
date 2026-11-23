# 00 · Alcance y contrato

## 1. Perfil y fuentes de verdad

| Dato | Valor |
| --- | --- |
| Perfil | Pagos, rol 2 (`isPagos`). Cargos: `JEFE_SUPERIOR_PAGOS`, `OPERADOR_ALTA_DEMANDA`, `ENCARGADO_CARTERA_MEDIA` (2 personas), `ASISTENTE_VIRTUAL_PAGOS`. Requiere asignación laboral activa y única |
| Política de rutas | `src/features/compensaciones/shared/pagos-route-policy.ts` (solo restringe; nunca concede) |
| Definición cerrada | `../perfiles-facturacion-pagos-marketing/pagos/` (`01` estado, `02` definición, `03` decisiones, `04` volumen) |
| Reglas del esquema | Esquema 12, área de Pagos |
| Catálogo servidor | `f_private_compensacion_mis_bonos_catalogo(2)`: 16 conceptos, ya completos |

## 2. Menú objetivo

| Grupo | Opción | Ruta |
| --- | --- | --- |
| General | Centro de Trabajo | `/compensaciones/resumen?vista=centro` |
| General | Dashboard | `/compensaciones/resumen` |
| General | **Control de Pagos** (con Actividad y vista del Jefe Superior) | `/compensaciones/resumen?vista=control-pagos` |
| Personal | Asistencia | `/compensaciones/asistencia` |
| Personal | Atención Calificada | `/compensaciones/calificaciones` |
| Registros | Referidos, Registro Nuevo, Abandono Comercial | `referidos`, `atenciones`, `otros-bonos/reporte_abandono` |
| Bonos | **Puntualidad y Disciplina** (nuevo), Propuesta de Innovación, TikTok Live | `otros-bonos/bono_puntualidad`, `propuesta_innovacion`, `tiktok_live` |
| Control | Auditoría de Pagos, **Incidencias** (nuevo, solo lectura) | `auditoria-activa`, `incidencias` |
| Operaciones (no se toca) | BCP, POS, Pago Deuda, Cierre de Caja, Métricas Bancarias | `/operaciones/*`, `/reportes/*` |

**Se retira de la política:** `mis-bonos-descuentos`. Ya está fuera del menú y redirige al Dashboard (guarda), pero la política todavía la lista.

## 3. Reglas cerradas que NO pueden cambiar

1. Montos y tarifas salen de la configuración del servidor, nunca de constantes visuales. Los montos por cargo se muestran en la ayuda del concepto, leídos de la configuración.
2. **Dashboard solo informativo:** Origen + flecha "Ver en <opción>"; editar o cambiar de estado se hace en la opción de origen.
3. **Estados de acción:** Pendiente, Aprobado, Rechazado. Los estados de cierre y voucher (por revisar, validado, observado) son datos del flujo de Pagos, no estados de acción.
4. **Vocabulario:** Monto, Monto efectivizado, Monto previsto. Nunca "Importe" (hoy queda "Importe pendiente de conciliación" en Control de Pagos).
5. **Volumen solo informa:** Actividad no crea bono ni penalidad.
6. **Un solo reloj de 48 horas** desde el pago para cierre y voucher.
7. **El cargo condiciona qué se muestra, no la pantalla:** el Asistente Virtual no ve Tardanza por minuto.
8. **Jefe Superior = vista de lectura del equipo** (cierres, vouchers, actividad de todos los cargos de Pagos); no reasigna carteras. Compensaciones solo refleja lo que Operaciones decide.
9. **Uniforme, Indisciplina y Error en cuadro de comisiones:** vista de lectura de Incidencias con solo las propias; la flecha del Dashboard lleva ahí.
10. **Asistente Virtual:** bono de cumplimiento y disciplina S/ 50, provisional; Administración lo confirma antes de producción (es configuración, no código).
11. Menú ≠ autorización: cada RPC valida usuario, estado y versión.
12. No cambiar tarifas, cálculos ni facultades de otros perfiles. Toda página compartida se prueba también con Administrador, ATC, Jefe y Facturación.

## 4. Qué significa "terminado" por ruta

- [ ] Avisos con `useAlert`; estados con `StatusBadge` y `compensacion-estados.ts`.
- [ ] Tabla con `CompensacionDataTable`, cabeceras del glosario, sin scroll vertical interno y sin desborde a 1366 px (`minWidth` por columna si hace falta).
- [ ] Filtros de estado sin opciones repetidas (`opcionesEstado`).
- [ ] Sin "Importe"; sin código muerto.
- [ ] `npx tsc --noEmit -p tsconfig.app.json` limpio y pruebas de su carpeta en verde (con Pagos y con Administrador).
- [ ] Vista en el navegador con el usuario Pagos de desarrollo, **con datos** (ver [05](05-backend.md) §3).
- [ ] Informe de media página en `informes/<carril>.md`.

## 5. Estado de partida (19/11/2026)

- Menú real de Pagos: BCP, POS, Pago Deuda, Centro de Trabajo, Dashboard, Control de Pagos, Asistencia, Atención Calificada, Referidos, Registro Nuevo, Abandono Comercial, Propuesta de Innovación, TikTok Live, Auditoría de Pagos. Faltan Puntualidad e Incidencias.
- El mapa de Origen (`shared/compensacion-origen.ts`) conoce 7 de los 16 conceptos de Pagos. **Faltan 10:** `BONO_CUADRE_PERFECTO`, `BONO_DETECCION_ERROR_MANUAL`, `BONO_REPORTE_ABANDONO`, `PAG_CIERRE_INCOMPLETO`, `PAG_RETRASO_VOUCHER`, `PAG_DESCUADRE`, `PAG_ERROR_PAGO_CRITICO`, `PAG_UNIFORME`, `PAG_INDISCIPLINA`, `PAG_ERROR_CUADRO`.
- `pagos-route-policy.ts` lista `mis-bonos-descuentos` y no lista `otros-bonos/bono_puntualidad` ni `incidencias`.
- Control de Pagos (`pagos/pagos-control-page.tsx`, 466 líneas) dice "Importe pendiente de conciliación".
- Auditoría de Pagos para Pagos = `evidencias/pagos-detecciones-page.tsx` (448 líneas, tipo `DETECCION_ERROR_MANUAL`); Abandono Comercial = el mismo componente con tipo `REPORTE_ABANDONO`.
- Backend: SQL hasta el 139 en desarrollo; Pagos necesita el 140 solo para Actividad.
- Lecciones de Facturación: las pantallas se ven vacías sin datos (sembrar datos antes de la Ola 2); los filtros de estado repiten etiquetas si no se usa `opcionesEstado`; el Dashboard ya agrupa estados en Pendiente/Aprobado/Rechazado (SQL 139 instalado).
