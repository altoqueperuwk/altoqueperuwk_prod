# 00 · Alcance y contrato

## 1. Perfil y fuentes de verdad

| Dato | Valor |
| --- | --- |
| Perfil | Facturación, rol 5 (`isFacturacion` en `shared/compensacion-perfil.ts`); cargo `FACTURACION`, sueldo S/ 1,500 |
| Política de rutas | `src/features/compensaciones/shared/facturacion-route-policy.ts` (solo restringe; nunca concede) |
| Definición cerrada | `../perfiles-facturacion-pagos-marketing/facturacion/` (`01` estado actual, `02` definición, `03` decisiones) |
| Reglas del esquema | Esquema 12, sección 3 (Área de Facturación) |
| Catálogo servidor | `f_private_compensacion_mis_bonos_catalogo(5)`: 10 conceptos, ya completos |

## 2. Menú objetivo

| Grupo | Opción | Ruta |
| --- | --- | --- |
| General | Centro de Trabajo | `/compensaciones/resumen?vista=centro` |
| General | Dashboard | `/compensaciones/resumen` |
| Personal | Asistencia | `/compensaciones/asistencia` |
| Personal | **Mi ficha** (hoy "Colaboradores") | `/compensaciones/colaboradores` |
| Registros | Referidos | `/compensaciones/referidos` |
| Bonos | Puntualidad y Disciplina | `/compensaciones/otros-bonos/bono_puntualidad` |
| Bonos | Propuesta de Innovación | `/compensaciones/otros-bonos/propuesta_innovacion` |
| Control | Auditoría de Pagos | `/compensaciones/auditoria-activa` |
| Control | Incidencias del equipo | `/compensaciones/incidencias` |
| Operaciones (no se toca) | Bancos, SafetyPay, Cierre de Caja | `/operaciones/*`, `/reportes/cierre-caja` |

**Se retiran:** Mis Bonos y Penalidades (`mis-bonos-descuentos`) y Evidencias (`evidencias`), tanto del menú como de la política (la URL directa también debe quedar denegada; `mis-bonos-descuentos` ya redirige al Dashboard para asesores por `advisorRouteRedirect`; verificar el mismo comportamiento para Facturación).

## 3. Reglas cerradas que NO pueden cambiar

1. Importes y tarifas salen de configuración del servidor, nunca de constantes visuales. (`facturacionConcepts` en `facturacion-page.tsx` es solo referencia de borrador y se elimina con la vista antigua.)
2. **Dashboard solo informativo:** no abre modales ni edita. Cada fila lleva Origen y una flecha "Ver en <opción>". Editar o cambiar de estado se hace en la opción de origen.
3. **Estados de aprobación:** solo Pendiente, Aprobado y Rechazado. Otros estados (pago, periodo, operación) son datos propios del sistema, no estados de acción.
4. **Vocabulario:** Monto (lo que el colaborador gana o pierde), Monto efectivizado (dinero de la operación del cliente), Monto previsto. Nunca "Importe" en pantalla.
5. **Gerencia = Administración:** el validador de Detección de Error de Pago y Operación Extra se muestra como "Gerencia" (Esquema 12), pero el revisor real en el sistema es el rol Administrador. No cambia permisos.
6. **Liquidado:** un reporte pagado muestra Estado Aprobado más la marca "Liquidación" (Sí/No). No es un cuarto estado y el filtro Aprobado incluye los liquidados.
7. Error con Solución y Error sin Solución las aplica Gerencia: Facturación las **ve** en Incidencias del equipo, no las registra.
8. Menú ≠ autorización: cada RPC valida usuario, estado y versión. Ningún cambio de UI abre una acción que el servidor niega.
9. No cambiar tarifas, cálculos ni facultades de otros perfiles. Cada página compartida se prueba también con Administrador, ATC y Jefe.

## 4. Qué significa "terminado" por ruta

- [ ] Avisos con el sistema único (`useAlert`).
- [ ] Estados con `StatusBadge` y el diccionario `shared/compensacion-estados.ts`; solo Pendiente/Aprobado/Rechazado en acciones.
- [ ] Tabla con `CompensacionDataTable`, cabeceras del glosario común, sin scroll vertical interno.
- [ ] Filtros estándar y sin opciones repetidas.
- [ ] Sin la palabra "Importe"; sin código muerto ni duplicados; archivos > 500 líneas divididos solo si reduce riesgo.
- [ ] `npx tsc --noEmit -p tsconfig.app.json` limpio y pruebas de su carpeta en verde (con el perfil Facturación y con Administrador).
- [ ] Verificada en el navegador con el usuario Facturación de desarrollo.
- [ ] Informe de media página en `informes/<carril>.md`: qué se verificó de verdad y qué no.

## 5. Estado de partida (19/11/2026)

- Menú real de Facturación: BCP, BBVA, Scotiabank, BanBif, Interbank, SafetyPay, Centro de Trabajo, Dashboard, Asistencia, Colaboradores, Referidos, Puntualidad, Innovación, Mis Bonos y Penalidades, Auditoría de Pagos, Incidencias del equipo, Evidencias, Cierre de Caja.
- Dashboard ya tiene columna Origen y flecha, pero con un mapa que solo conoce ATC y Jefe: en Facturación todas las filas salen con "—".
- Auditoría de Pagos: 684 líneas; filtro de Estado incluye Liquidado; columna "Estado de operación".
- `FacturacionPage` ("Matriz pendiente de publicación", importes de borrador) solo es alcanzable por `?vista=responsabilidades`.
- Backend: SQL hasta el 138 en desarrollo. Sin cambios previstos.
- El árbol tiene ~300 cambios sin commit en `src/features/compensaciones`.
