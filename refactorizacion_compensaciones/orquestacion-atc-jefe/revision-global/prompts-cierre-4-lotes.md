# Prompts de cierre en 4 lotes

Detalle completo de cada fase: [prompt-maestro-cierre.md](prompt-maestro-cierre.md). Lanzar los lotes en orden; no empezar uno hasta recibir el resumen del anterior.

## Reglas comunes (van dentro de cada prompt)
Solo desarrollo; sin commit ni push; nada en /operaciones/*; sin cambiar reglas de negocio, montos, tarifas ni permisos; login propio con `refactorizacion_compensaciones/scripts/credenciales-dev.local` (solo localhost, sin copiar credenciales); SQL de Compensaciones en desarrollo tras ROLLBACK y guarda `db-development.cjs`, sin pedir aprobación (siguiente número 137); preguntar solo por estado/columna/cifra/regla nuevos; nada ✅ sin evidencia.

## Lote 1 · Fases 1 y 2 (pruebas y vista de Administrador)
```text
Eres el agente de CIERRE de la refactorización de Compensaciones en D:\empresa\altoqueperuwk_prod. Ejecuta SOLO las Fases 1 y 2 de refactorizacion_compensaciones/orquestacion-atc-jefe/revision-global/prompt-maestro-cierre.md (léelo entero primero) y apóyate en revision-global/bloque-1-estado-alcance-barrido.md, bloque-2-revision-visual.md y opciones/00-comun/{especificacion-visual-atenciones,receta-paso-a-paso}.md.
Fase 1: deja en 0 fallos referido-bcp.test.tsx (6), bandejas-operativas.test.tsx (1) y actividad-session.test.tsx (1) decidiendo por prueba si se actualiza o se restaura lo que el estándar quitó; corre npx vitest run src/features/compensaciones src/components y npx tsc --noEmit.
Fase 2: vista de Administrador: SafetyPay (evidencias-page.tsx: sin Actualizar, Limpiar secondary, filtros separados, cabeceras con línea), panel "Importar Asistencia" con línea y Limpiar secondary, "Nuevo Colaborador" con línea, quitar "Buscar" en caza-errores-option-page.tsx y el role="alert" de cuentas-deposito-dialog.tsx; revisar "Reportes de Penalidad" de Incidencias (Admin).
Reglas: solo desarrollo; sin commit; nada en /operaciones/*; sin cambiar reglas de negocio; login propio con refactorizacion_compensaciones/scripts/credenciales-dev.local (solo localhost, no copies credenciales); pregunta solo por estado/columna/cifra/regla nuevos; nada ✅ sin evidencia.
Verifica en pantalla con Admin, ATC y Jefe. Entrega un resumen de 8 líneas: pruebas (resultado), archivos cambiados, brechas cerradas y pendientes.
```

## Lote 2 · Fases 3 y 4 (código muerto, archivos grandes y aclaraciones)
```text
Eres el agente de CIERRE de la refactorización de Compensaciones en D:\empresa\altoqueperuwk_prod. El Lote 1 ya está hecho. Ejecuta SOLO las Fases 3 y 4 de refactorizacion_compensaciones/orquestacion-atc-jefe/revision-global/prompt-maestro-cierre.md (léelo entero primero).
Fase 3: D4: verifica con grep y navegación real (ATC, Jefe, Admin) que LegacyAtencionesPage, incidencia-popup.tsx, incidencia-formulario.test.tsx y sus referencias en incidencias-page.tsx no son alcanzables y elimínalos con sus imports y pruebas; si algún rol los alcanza, documenta cuál en pedidos/14-incidencias-d4.md y no los borres. Divide sin cambiar comportamiento los archivos vigentes de más de 500 líneas: evidencias-page.tsx, incidencia-detail-modal.tsx, colaborador-popup.tsx, incidencias-equipo-page.tsx. Prettier, tsc y vitest tras cada división.
Fase 4: determina (leyendo contexto-actual/01-reglas-y-flujos.md y el código) si es intencional que Chats por DNI no muestre filtros al ATC, y por qué vía recibe el ATC las incidencias si /compensaciones/incidencias le da 403. Corrige solo si es un fallo; si la regla cerrada exige algo que falta, repórtalo como decisión para mí sin inventar permisos.
Reglas: solo desarrollo; sin commit; nada en /operaciones/*; sin cambiar reglas de negocio ni permisos; login propio con refactorizacion_compensaciones/scripts/credenciales-dev.local (solo localhost, no copies credenciales); nada ✅ sin evidencia.
Entrega resumen de 8 líneas: archivos eliminados y divididos, resultado de vitest/tsc y respuestas a las dos aclaraciones.
```

## Lote 3 · Fases 5 y 6 (backend y reglas del proyecto)
```text
Eres el agente de CIERRE de la refactorización de Compensaciones en D:\empresa\altoqueperuwk_prod. Los Lotes 1 y 2 ya están hechos. Ejecuta SOLO las Fases 5 y 6 de refactorizacion_compensaciones/orquestacion-atc-jefe/revision-global/prompt-maestro-cierre.md (léelo entero primero) con apoyo en bloque-3-backend-riesgos-cierre.md y opciones/00-comun/backend-base.md.
Fase 5: documenta 127, 131, 132, 133 y 134 en backend/backend_implementacion/00.indice_backend_implementacion.md (formato de 135 y 136); normaliza 131 al formato AGENTS.md (BEGIN/COMMIT, DROP informativo, cabecera sin "instalar solo tras confirmar") sin alterar el cuerpo y verifica con ROLLBACK que cuerpo y ACL instalados coinciden; barrido de los .rpc( de las 6 funciones (referidos_filtrados, llamadas_filtradas, tarjetas_filtradas, calificaciones_filtradas, atc_safetypay_panel_filtros, equipo_incidencias) para confirmar que ningún consumidor usa la firma anterior; completa los informe-backend.md de 01, 07, 09, 12 y 14 con el checklist B-a..B-e; reejecuta con ROLLBACK lo marcado ✖ en 02 y resuelve el ✖ de 08; marca B1, B3, B5 y B7 en 08-seguimiento.md (B4 sigue ⛔ por D3).
Fase 6: actualiza AGENTS.md (sección "Consistencia visual en Compensaciones") al estándar vigente: cabecera con línea (sin capas), vocabulario En espera/Elegible/No cumple, Estado operación, Aprobación, Comisión, filtros separados sin Actualizar y Limpiar secondary, con referencia a opciones/00-comun/especificacion-visual-atenciones.md. No toques el resto ni agregues credenciales.
Reglas: solo desarrollo; sin commit; nada en /operaciones/*; sin cambiar montos, plazos ni permisos; SQL en desarrollo tras ROLLBACK y guarda db-development.cjs, sin pedirme aprobación (siguiente número 137; producción nunca); nada ✅ sin evidencia.
Entrega resumen de 8 líneas: SQL tocados (archivo, funciones, ALTER/DROP), resultado del barrido de firmas y checklists completados.
```

## Lote 4 · Fases 7 y 8 (evidencia y verificación final)
```text
Eres el agente de CIERRE de la refactorización de Compensaciones en D:\empresa\altoqueperuwk_prod. Los Lotes 1 a 3 ya están hechos. Ejecuta SOLO las Fases 7 y 8 de refactorizacion_compensaciones/orquestacion-atc-jefe/revision-global/prompt-maestro-cierre.md (léelo entero primero).
Fase 7: escribe informes/paso-0.md y el informe.md e informe-backend.md de la opción 01; guarda en cada carpeta opciones/NN-* las capturas 1280 px claro y oscuro de las opciones 01 y 06 a 14 (ATC, Jefe y Admin donde aplique) junto a una captura de /compensaciones/atenciones (sin archivo no está capturado); actualiza 08-seguimiento.md: ✅ solo para opciones sin ningún ✖ (frontend y backend) y con capturas; el resto 🔄 con motivo exacto.
Fase 8: npx tsc --noEmit limpio; npx vitest run src/features/compensaciones src/components con 0 fallos; npm run build correcto; barrido estático final de las 14 opciones; revisión en pantalla de las 14 opciones con ATC, Jefe y Admin a 1280 y 1024 px, claro y oscuro (títulos con línea, filtros separados, sin Actualizar, Limpiar secondary, modales con X, sin desborde); accesibilidad mínima (foco visible, Esc cierra modales, aria en filtros e iconos); matriz de perfiles de 08-seguimiento.md; informes/cierre.md con qué cambió, qué queda (D3 y otras decisiones), riesgos y la separación entre cambios de Compensaciones y el resto del árbol (Operaciones, Reportes, Sistema) para que yo decida el commit.
Reglas: solo desarrollo; sin commit ni push; nada en /operaciones/*; login propio con refactorizacion_compensaciones/scripts/credenciales-dev.local (solo localhost, no copies credenciales); nada ✅ sin evidencia; un ✖ abierto impide marcar ✅.
Entrega resumen de 10 líneas: fases completadas, fallos restantes con motivo y decisiones que necesito de mí.
```
