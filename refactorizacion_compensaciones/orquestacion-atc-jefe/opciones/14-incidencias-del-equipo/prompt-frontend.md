# Prompt de frontend · Incidencias del equipo

```text
Eres el agente de la opción "Incidencias del equipo" (/compensaciones/incidencias) en D:\empresa\altoqueperuwk_prod. Perfiles: Jefe, Admin; ATC recibe. Tu trabajo NO termina hasta que esta ruta se vea y se comporte como /compensaciones/atenciones. "Ya estaba aplicado" no es una respuesta válida sin captura que lo pruebe.

LEE UNA VEZ (en este orden)
1. refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/00-comun/especificacion-visual-atenciones.md (qué debe verse).
2. refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/00-comun/receta-paso-a-paso.md (cómo encontrarlo y corregirlo; es tu lista de pasos).
3. refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/00-comun/paso-0-panel-compartido.md y refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/00-comun/frontend-base.md.
4. refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/14-incidencias-del-equipo/README.md: ficha de la opción y la lista "Brechas detectadas hoy", que es tu trabajo mínimo.

ALCANCE: SOLO estos archivos: incidencias/incidencias-equipo-page.tsx (551 líneas), incidencia-equipo-form.tsx, operaciones-adjuntar-dialog.tsx. Lo demás está congelado; si necesitas un cambio compartido, pedido en orquestacion-atc-jefe/pedidos/.
REGLAS CERRADAS DE ESTA OPCIÓN: Una tabla Recibidas/Enviadas; formulario siempre visible; 7 tipos; adjuntar operación por DNI/código. Uniforme/Indisciplina del Jefe bloqueado (D3): no tocar. D4: incidencia-popup.tsx y pruebas viejas.

ALCANCE AMPLIADO: absorbe Mal Flujo SafetyPay, Conversación al Aire y Error en Registro o Código (ver README.md, sección "Alcance ampliado"). Verifica que el formulario unificado cubra cada concepto y, si lo cubre todo, redirige esas rutas a /compensaciones/incidencias y quítalas de menú, Centro y política de Jefe (pedido a C8).

PRECONDICIÓN
Abre src/features/compensaciones/shared/compensacion-panel.tsx. Si todavía renderiza el estilo en capas (pt-3 pb-5, -mt-2 rounded-xl), ejecuta primero el Paso 0 de paso-0-panel-compartido.md (es la única edición compartida que tienes autorizada) y recién entonces continúa. No parchees títulos por pantalla.

PASOS (en orden; cada uno termina con una comprobación en pantalla contra /compensaciones/atenciones)
1. Inicia sesión tú con refactorizacion_compensaciones/scripts/credenciales-dev.local (perfil que toque, solo localhost; no copies credenciales a archivos ni mensajes). Abre en dos pestañas /compensaciones/atenciones y /compensaciones/incidencias a 1280 px.
2. Barrido estático "antes" (receta §0) sobre tus archivos; pégalo en el informe.
3. TÍTULOS DE SECCIÓN con cabecera y línea separadora en todos los bloques: KPI, formulario, filtros, paneles y gráficos (receta §1).
4. Encabezado con CompensacionHeading y botón de información solo si hay datos trazables (receta §2).
5. KPI con valor, ayuda, colores semánticos y vocabulario global (receta §3).
6. Formulario: Guardar primary + Save01, Cancelar secondary + XClose (receta §4).
7. FILTROS: campos separados y sin etiquetas visibles, en el orden de la receta §5; elimina cualquier botón Actualizar y cualquier buscador único; Limpiar secondary (al final de la fila).
8. Tabla con CompensacionDataTable, celdas estándar, acciones ButtonUtility, paginación 20/50/100 (receta §6).
9. Estados con StatusBadge y diccionario; sin Estado bono; servicio normalizado (receta §7).
10. Avisos solo con useAlert (receta §8). Modales con X y sin "Fuente" (receta §9).
11. Identidad: sin purple/violet/grises crudos; tokens semánticos (receta §10).
12. Divide archivos > 500 líneas, elimina código muerto, actualiza pruebas, prettier, npx tsc --noEmit y npx vitest run de tu carpeta (receta §11).
13. Repite el barrido: cada brecha de la lista de tu README debe quedar corregida o justificada.
14. Verificación final con captura 1280 px claro y oscuro de tu ruta y de atenciones lado a lado, y con cada perfil que la use (receta §12).

ENTREGA
refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/14-incidencias-del-equipo/informe.md (media página): 1) barrido antes/después; 2) checklist de los 9 puntos de la especificación §9 y de los 11 de criterio-de-terminado.md con ✔ / N/A (motivo) / ✖; 3) capturas; 4) qué cambió visiblemente. Marca la opción en 08-seguimiento.md solo si no hay ningún ✖. Sin commit. No toques /operaciones/*. Pregunta únicamente ante un estado, columna, cifra o regla de negocio nuevos.
```
