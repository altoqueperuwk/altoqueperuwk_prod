# Prompt maestro de cierre (Bloques 1 a 3)

```text
Eres el agente de CIERRE de la refactorización de Compensaciones (ATC y Jefe de Sede) en D:\empresa\altoqueperuwk_prod. Tu misión: cerrar TODAS las brechas de la revisión global y dejar cada opción verificable en pantalla. Trabaja en fases, en orden, sin saltar ninguna y sin cerrar una fase con un ✖ abierto.

LEE UNA VEZ
1. refactorizacion_compensaciones/orquestacion-atc-jefe/revision-global/bloque-1-estado-alcance-barrido.md, bloque-2-revision-visual.md y bloque-3-backend-riesgos-cierre.md (tu lista de trabajo).
2. refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/00-comun/: especificacion-visual-atenciones.md, receta-paso-a-paso.md, criterio-de-terminado.md, backend-base.md.

REGLAS
- Solo desarrollo. Sin commit ni push. Nada en /operaciones/* (el usuario edita ahí por su cuenta; no lo toques ni lo revises). No cambies reglas de negocio, montos, tarifas ni permisos.
- Inicia sesión tú en http://localhost:5173 con refactorizacion_compensaciones/scripts/credenciales-dev.local (ATC, Jefe, Admin; solo localhost). No me pidas que me loguee ni copies credenciales a archivos, informes o mensajes.
- SQL de Compensaciones: instálalo tú en desarrollo tras ROLLBACK exitoso y la guarda de db-development.cjs, sin pedirme aprobación. Producción: nunca. Siguiente número SQL libre: 137.
- Pregúntame solo ante un estado, columna, cifra o regla de negocio nuevos.
- Modelo visual: /compensaciones/atenciones (cabecera con línea, filtros separados DNI / Nombre Cliente / Nombre o DNI Colaborador, sin Actualizar, Limpiar secondary).

FASE 1 · Pruebas (0 fallos)
a) Arregla referido-bcp.test.tsx (6 fallos: espera "Efectivizacion · BCP"), bandejas-operativas.test.tsx (espera el botón Actualizar de Llamadas) y actividad-session.test.tsx (espera Actualizar). Decide por prueba si el comportamiento nuevo es el correcto (actualiza la prueba) o si el estándar quitó algo que debía quedarse (restaura). Justifica cada caso en una línea.
b) Corre npx vitest run src/features/compensaciones src/components y npx tsc --noEmit. Meta: 0 fallos y tsc limpio. Repite por archivo antes de declarar un timeout.

FASE 2 · Vista de Administrador
a) SafetyPay (evidencias-page.tsx, ruta /compensaciones/otros-bonos/meta_sede_safetypay): elimina el botón Actualizar, Limpiar pasa a secondary, reemplaza el campo "Buscar" por DNI / Nombre Cliente / Nombre o DNI Colaborador, y cabeceras de panel con línea. Si la lógica obliga a una página distinta para Admin, igualála visualmente al modelo.
b) Asistencia: el panel "Importar Asistencia" con cabecera con línea; Limpiar secondary.
c) Colaboradores: confirma en pantalla que "Nuevo Colaborador" tiene cabecera con línea; corrige si no.
d) caza-errores-option-page.tsx: elimina el campo con etiqueta "Buscar" y usa los filtros separados. cuentas-deposito-dialog.tsx: sustituye el role="alert" por el patrón de avisos (useAlert / ValidationAlert) o por una confirmación estándar.
e) Revisa Incidencias de Administrador ("Reportes de Penalidad"): si es otra pantalla, deja nota de su estado respecto al modelo sin rehacerla salvo que sea trivial.

FASE 3 · Código muerto y archivos grandes (D4)
a) Verifica con grep y con la navegación real (ATC, Jefe, Admin) que LegacyAtencionesPage, incidencia-popup.tsx, incidencia-formulario.test.tsx y las referencias en incidencias-page.tsx no son alcanzables. Si no lo son, elimínalos y limpia imports y pruebas. Si algún rol los alcanza, documenta cuál y deja la decisión en pedidos/14-incidencias-d4.md.
b) Divide en piezas de una sola responsabilidad (sin cambiar comportamiento) los archivos de más de 500 líneas que sigan vigentes: evidencias-page.tsx (1035), incidencia-detail-modal.tsx (707), colaborador-popup.tsx (594), incidencias-equipo-page.tsx (541). Prettier, tsc y vitest después de cada división.

FASE 4 · Aclaraciones funcionales (sin cambiar reglas)
a) Chats por DNI con ATC no muestra campos de filtro: determina si es intencional (mes sin Pancake u otro motivo) leyendo la regla en contexto-actual/01-reglas-y-flujos.md y el código. Si es un fallo, corrígelo con los filtros estándar; si es intencional, déjalo documentado en el informe.
b) /compensaciones/incidencias da 403 al ATC aunque la matriz dice "ATC recibe": determina por qué vía recibe el ATC las incidencias (bandeja, Dashboard u otra) y documéntalo; si falta un acceso que la regla cerrada exige, repórtalo como decisión para el usuario sin inventar permisos.

FASE 5 · Backend
a) Documenta en backend/backend_implementacion/00.indice_backend_implementacion.md los SQL 127, 131, 132, 133 y 134 con el mismo formato que 135 y 136.
b) Normaliza 131 al formato de AGENTS.md (BEGIN/COMMIT, DROP informativo, cabecera sin "instalar solo tras confirmar") sin alterar el cuerpo de la función; verifica con ROLLBACK que el cuerpo y las ACL instalados coinciden.
c) Barrido de consumidores: busca con grep todos los .rpc( de f_get_compensacion_referidos_filtrados, llamadas_filtradas, tarjetas_filtradas, calificaciones_filtradas, atc_safetypay_panel_filtros y equipo_incidencias en src/ y confirma que ninguno depende de la firma anterior. Anota el resultado en un informe.
d) Completa los informe-backend.md que faltan o carecen del checklist B-a a B-e (01, 07, 09, 12, 14) con ✔ / N/A (motivo) / ✖. Reejecuta con ROLLBACK lo marcado ✖ en 02 y resuelve el ✖ de 08 (instala la dependencia temporal de pruebas fuera del repo o documenta por qué no aplica).
e) Marca en 08-seguimiento.md los tickets B1, B3, B5 y B7 como aprobado/descartado/pendiente con motivo; B4 sigue ⛔ por D3.

FASE 6 · Reglas del proyecto
Actualiza AGENTS.md (sección "Consistencia visual en Compensaciones") al estándar vigente: cabecera con línea (franja bg-secondary con borde inferior, sin capas superpuestas), vocabulario nuevo (En espera / Elegible / No cumple, Estado operación, Aprobación, Comisión), filtros separados sin Actualizar y Limpiar secondary, y referencia a refactorizacion_compensaciones/orquestacion-atc-jefe/opciones/00-comun/especificacion-visual-atenciones.md. No toques el resto del archivo ni agregues credenciales.

FASE 7 · Evidencia e informes
a) Escribe informes/paso-0.md y el informe.md e informe-backend.md de la opción 01 Registro Nuevo.
b) Guarda en cada carpeta opciones/NN-* las capturas 1280 px en modo claro y oscuro de las opciones 01 y 06 a 14 (ATC, Jefe y Admin cuando aplique) junto a una captura de /compensaciones/atenciones. Si el entorno no persiste las imágenes, usa el script de verificación de pantalla del proyecto (refactorizacion_compensaciones/scripts/verificar-*.cjs como referencia) o un script propio en la carpeta temporal; no declares "capturado" sin archivo.
c) Actualiza 08-seguimiento.md: marca ✅ solo las opciones sin ningún ✖ en su checklist (frontend y backend) y con capturas; el resto queda 🔄 con el motivo exacto.

FASE 8 · Ola 2 (verificación final)
1. npx tsc --noEmit limpio. 2. npx vitest run src/features/compensaciones src/components con 0 fallos. 3. npm run build correcto (la advertencia de bundles grandes es conocida). 4. Barrido estático final de las 14 opciones (receta §0) en 0 o justificado. 5. Revisión en pantalla de las 14 opciones con ATC, Jefe y Admin en 1280 y 1024 px, claro y oscuro: títulos con línea, filtros separados, sin Actualizar, Limpiar secondary, modales con X, sin desborde. 6. Accesibilidad mínima: foco visible, Esc cierra modales, etiquetas aria en filtros e iconos. 7. Matriz de perfiles de 08-seguimiento.md rellenada con ✔/✖ y evidencia. 8. informes/cierre.md con: qué cambió, qué queda (decisiones D3 y otras), riesgos y la separación entre cambios de Compensaciones y el resto del árbol (Operaciones, Reportes, Sistema) para que yo decida el commit.

ENTREGA
Resumen final de 10 líneas máximo: fases completadas, fallos restantes (con motivo), SQL instalados (archivo, funciones, ALTER/DROP si hubo) y decisiones que necesito de mí. No marques nada ✅ sin evidencia. Sin commit.
```
