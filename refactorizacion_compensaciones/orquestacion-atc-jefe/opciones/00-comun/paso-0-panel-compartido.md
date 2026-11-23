# Paso 0 · Cabecera con línea en el componente compartido (hacer ANTES de las opciones)

## Hallazgo (18/11/2026)
`src/features/compensaciones/shared/compensacion-panel.tsx` renderiza el título "detrás" y el contenido en una segunda tarjeta redondeada encima (`pt-3 pb-5`, `-mt-2 rounded-xl`). Ese es el estilo **en capas** que se ve en Referidos y Calificaciones. El modelo `/compensaciones/atenciones` usa el estilo **cabecera con línea** (franja `bg-secondary` + `border-b`). Mientras `CompensacionPanel` no cambie, ninguna opción que lo use puede cumplir el modelo, por mucho que su agente "aplique el estándar". `CompensacionPanel` lo usan ~40 archivos (Referidos, Calificaciones, Resumen, Asistencia, Colaboradores, Incidencias, Admin, etc.) y además `features/atencion/mi-enlace-qr/mi-enlace-qr-panel.tsx`.

Hay también cabeceras en capas escritas a mano (`pt-3 pb-5`): `asistencia-solicitudes-table.tsx`, `configuracion-operativa.tsx`, `configuracion-section-heading.tsx`, `evidencia-detail-modal.tsx`, `safetypay-registro.tsx`, `colaborador-popup.tsx`, `asistencia-page.tsx`.

## Qué hacer (una sola vez, por el orquestador; es archivo congelado)
1. En `compensacion-panel.tsx` mantener la API (`title`, `children`, `trailing`, `toolbar`) y cambiar el render a:
```tsx
<section className={toolbar ? "-mx-3 -my-2.5 min-w-0 rounded-t-2xl bg-primary" : "min-w-0 overflow-hidden rounded-2xl border border-secondary bg-primary shadow-xs"}>
    <div className={`flex items-center justify-between gap-3 border-b border-secondary bg-secondary py-3 ${toolbar ? "rounded-t-2xl px-3" : "px-4"}`}>
        <h2 className="text-xs font-medium text-tertiary">{title}</h2>
        {trailing}
    </div>
    <div className={toolbar ? "px-3 py-3" : "p-4"}>{children}</div>
</section>
```
   El comportamiento anterior queda disponible como `variant="layered"` solo por si una pantalla ajena lo necesita; el valor por defecto es la línea.
2. Reemplazar los `<h2>`/`<div>` en capas escritos a mano (lista de arriba) por `CompensacionPanel` o por la cabecera estándar.
3. Revisar `mi-enlace-qr-panel.tsx` (también lo usa Atención al Cliente): conservar su apariencia allí si no es de Compensaciones, usando la opción `variant` o una prop, sin tocar `/operaciones/*`.
4. Actualizar pruebas de `compensacion-panel` y de los paneles afectados; `npx tsc --noEmit` y `npx vitest run src/features/compensaciones src/components`.
5. Verificación en pantalla: abrir `/compensaciones/atenciones`, `/referidos`, `/calificaciones`, `/asistencia`, `/resumen`, `/incidencias` en claro y oscuro; la franja de título debe tener línea y fondo propio en todas. Capturas al informe `informes/paso-0.md`.

## Mini prompt (pegar primero, antes de cualquier opción)
```text
Ejecuta el Paso 0 de refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/00-comun/paso-0-panel-compartido.md: cambia CompensacionPanel (src/features/compensaciones/shared/compensacion-panel.tsx) del estilo en capas al estilo cabecera con línea del modelo /compensaciones/atenciones, reemplaza las cabeceras en capas escritas a mano que lista el documento, cuida mi-enlace-qr-panel (lo comparte Atención al Cliente), actualiza pruebas, corre tsc y vitest de src/features/compensaciones y src/components, y verifica en pantalla (inicia sesión tú con refactorizacion_compensaciones/scripts/credenciales-dev.local, solo localhost, sin copiar credenciales) las rutas atenciones, referidos, calificaciones, asistencia, resumen e incidencias en claro y oscuro. Escribe informes/paso-0.md con capturas. Sin commit, nada en /operaciones/*.
```
