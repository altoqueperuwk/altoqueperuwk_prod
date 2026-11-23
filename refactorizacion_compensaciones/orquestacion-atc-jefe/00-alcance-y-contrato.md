# 00 · Alcance y contrato de la refactorización

## 1. Perfiles y fuentes de verdad

| Perfil | Rol (`compensacion-perfil.ts`) | Política de rutas | Fuente de reglas |
| --- | --- | --- | --- |
| Atención al Cliente (ATC) | 4 (`isAdvisor`) | `src/features/compensaciones/shared/atc-route-policy.ts` | `contexto-actual/01-reglas-y-flujos.md`, `05-cobertura-pdf-legacy.md` |
| Jefe de Sede | 3 (`isStoreManager`) | `shared/jefatura-route-policy.ts` | `contexto-actual/01` (alcance PDF 09/11, Caza de Errores 12/11, SQL115) y `plan-trabajo/01-jefe-de-tienda-y-atc.md` (paquetes A–K) |

Las políticas de ruta son la fuente de verdad del alcance: **si una ruta no está en esas listas, no es parte de esta refactorización** (salvo las comunes de apoyo listadas en el punto 3).

Administración, Pagos, Facturación y Marketing **no** son el objetivo, pero **comparten componentes** con ATC y Jefe (mismas páginas con distinto alcance). Cada carril debe probar también el perfil Administrador en las páginas compartidas, porque es quien aprueba lo que ATC y Jefe registran.

## 2. Rutas dentro del alcance

**ATC (11):** resumen, asistencia, calificaciones, llamadas, atenciones, chats-dni, referidos, tarjetas-erroneas, otros-bonos/meta_sede_safetypay, otros-bonos/propuesta_innovacion, otros-bonos/tiktok_live.

**Jefe (13 + Centro de Trabajo):** resumen, colaboradores, asistencia, calificaciones, llamadas, atenciones, referidos, mal-flujo-safetypay, conversacion-al-aire, error-registro-codigo, incidencias ("Incidencias del equipo"), otros-bonos/meta_sede_safetypay, propuesta_innovacion, tiktok_live.

**Comunes de apoyo (necesarias para que ambos perfiles funcionen):** Centro de Trabajo (`/compensaciones/resumen?vista=centro`), redirecciones de compatibilidad (`advisorRouteRedirect`, `mis-bonos-descuentos`), breadcrumb y navegación (`compensaciones-navigation.ts`, `compensacion-destinos.ts`).

Detalle por ruta en [01-matriz-rutas-perfil.md](01-matriz-rutas-perfil.md).

## 3. Reglas cerradas que NO pueden cambiar (resumen; texto completo en las fuentes)

1. Los importes, tarifas y requisitos salen de configuración vigente del servidor, nunca de constantes visuales. Registrar, cumplir, aprobar y pagar son etapas distintas.
2. Registro Nuevo y TikTok Live: conceptos y decisiones independientes. Referido: efectivización elegible al 1 %, cliente/banco/monto/plazo de 168 h, ambigüedad protegida. Pago Deuda exige su etapa final.
3. Jefatura supervisa su equipo vigente por sede. Sus penalidades se consultan en Dashboard/Resumen; Administración las gestiona. **El Jefe no aprueba**: da conformidad o descargo; aprueba siempre Administración.
4. Un hallazgo puede acumular penalidad ATC + comisión Jefe + penalidad Jefe; no se compensan ni fusionan. Administración resuelve por consecuencia.
5. Caza de Errores: tres rutas independientes; Evidencia retirada de las tres capturas; Fecha al final; reportante implícito.
6. Uniforme e Indisciplina del Jefe viven dentro de "Incidencias del equipo"; las vistas por concepto están retiradas para Jefatura. Hoy SQL110 bloquea estos tipos para Jefe y SQL126 está sin instalar: **no resolverlo por inferencia** (ver [09](09-decisiones-pendientes.md)).
7. Periodo mensual automático por reloj de Lima; nunca reabrir ni modificar periodos existentes. Periodos cerrados/liquidados no se modifican desde la UI.
8. Menú ≠ autorización: cada RPC valida usuario, sede, estado y versión. Ningún cambio de UI puede abrir una acción que el servidor niega.
9. No cambiar tarifas, cálculos ni facultades de otros perfiles.

## 4. Qué significa "terminado" por ruta

Una ruta está terminada solo si cumple **todo**:

- [ ] Avisos con el sistema único (`useAlert`); cero toasts y cajas de error propias.
- [ ] Estados con `StatusBadge` y el diccionario `shared/compensacion-estados.ts`; sin vocabulario viejo.
- [ ] Tabla con `DataTable` + celdas estándar (`compensacion-cells.tsx`, `compensacion-formato.ts`); cifras a la derecha, resto a la izquierda; sin `<table>` propia salvo justificación.
- [ ] Filtros estándar: placeholders reales, "Periodo nov. 2026", limpieza.
- [ ] Modales con `CompensacionDialogHeader` (X) y, si la ruta tiene botón de información, el modal reutilizable `CompensacionInfoDialog` con datos trazables a una regla.
- [ ] Identidad aplicada según la decisión global de [09](09-decisiones-pendientes.md) (D1).
- [ ] Página sin código muerto ni componentes duplicados; archivos > 500 líneas divididos en piezas con una sola responsabilidad cuando eso reduzca riesgo, no por estética.
- [ ] `tsc` limpio y pruebas de su carpeta en verde (con ambos perfiles cuando la página es compartida).
- [ ] Verificada en el navegador con al menos un usuario ATC o Jefe real de desarrollo y con Administrador (el usuario inicia sesión y avisa).
- [ ] Informe de media página en `orquestacion-atc-jefe/informes/<carril>.md` con qué se verificó de verdad y qué no.

## 5. Estado de partida (auditoría del 17/11/2026)

- Estándar aplicado en 31 de 34 rutas de Compensaciones con la paleta anterior; 84 archivos usan `useAlert`; 18 usan `StatusBadge`; cero colores crudos.
- `atk-brand` (marino/dorado) activo solo en Registro Nuevo y Referidos.
- Modal de información reutilizable existe pero solo lo usan Registro Nuevo y TikTok Live.
- Pendientes de la auditoría: "Mes evaluado" sin formato Periodo en Colaborador del Mes; 5 tablas con `<table>` propia (asistencia, cierre-detail, liquidacion-detail, configuracion-operativa, resumen); solo 2 tablas con línea dorada y 1 con cabecera fija; vocabulario "En Seguimiento" en tarjetas de Registro Nuevo, Mis Bonos y Descuentos y Auditoría de Pagos.
- Backend: SQL hasta el 131 en desarrollo. SQL126 sin instalar (bloqueado por SQL110).
