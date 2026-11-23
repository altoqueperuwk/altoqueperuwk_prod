# CONFIG-SIMPLE-09 — bloqueos, cierre/reporte y móvil

2026-10-04 (Lima). Exclusivamente desarrollo y frontend de Compensaciones. No se modifican producción, `tb_usuario`, tablas ni componentes compartidos.

## Cambios backend

SQL 27:

- `f_private_compensacion_evento_validar_alcance`: valida el contexto antes de bloquear y toma el periodo existente antes del evento, en el mismo orden que Cierres. Relee el evento bajo bloqueo y rechaza si cambió su periodo mientras esperaba. Los controles de alcance y las firmas se conservan.
- `f_post_tb_compensacion_evento_resolver`: para META_SEDE_SAFETYPAY toma un advisory lock transaccional por beneficiario, mes y concepto antes de consultar duplicados. Eventos diferentes comparten la misma exclusión; el lock se libera al commit/rollback.

La serialización está diseñada para el aislamiento READ COMMITTED habitual de las RPC. Este bloque no certifica todos los niveles de aislamiento, conflictos con todos los escritores de metas ni todas las fuentes de bonos equivalentes.

## Pruebas

[Aplicación: 205 comprobaciones aprobadas](ejecuciones/CONFIG-SIMPLE-09-2026-10-05T02-56-16-356Z/resultado.json), COMMIT exclusivo de dos definiciones. Los fixtures se revierten antes del COMMIT; el cierre y pago de prueba no permanecen en desarrollo.

- Dos conexiones PostgreSQL: después de aprobar el bono en la primera transacción, la segunda no puede tomar la misma clave; espera y recibe lock_timeout. Tras revertir el fixture vuelve a adquirirla. Esto acredita exclusión real entre sesiones del lock utilizado por el resolver, **no una carrera de dos RPC completas sobre fixtures confirmados**. El duplicado se prueba secuencialmente en la suite 08.
- Recorrido ficticio completo: bono aprobado → liquidación persistida → segundo actor aprueba → pago total registrado → prevalidación de cierre → cierre real mediante RPC → verificación de integridad → reporte financiero desde cierre.
- Reporte abierto y cerrado concilian total a pagar y pagos. Alterar una meta dentro de la transacción de prueba no cambia el reporte congelado. El periodo queda CERRADO y rechaza recalcular.
- No se evaden las prevalidaciones de cierre, no se excluyen colaboradores ajenos ni se cambia el estado de sus asignaciones para hacer pasar el fixture.
- Regresiones de los bloques 02, 04–08 y B2-01 incluidas. Runner `scripts/aplicar-configuracion-simple-09.cjs`; casos en `scripts/pruebas-configuracion-simple-09.cjs`, reutilizando 08 mediante hooks opcionales.
- 111 pruebas frontend de Compensaciones, en 18 archivos, aprobadas. TypeScript sin errores mediante `npx tsc --noEmit -p tsconfig.app.json`. Sin build completo.

## Frontend y DOM móvil

- Barra de guardado de Administración más compacta en móvil: estado breve y botón Guardar; mantiene nombre accesible Guardar parámetros y la presentación completa en escritorio.
- Selectores de Evidencias e Incidencias con placeholder en español, sin modificar el componente compartido.
- Navegación de lectura en las nueve pantallas a 390×844. Ancho de página 390 en todas, sin desbordamiento horizontal global ni alertas visibles en el muestreo. Las tablas amplias permanecen en contenedores de scroll.
- Sueldos por cargo: contenedor 325 px, contenido 1050 px; desplazamiento horizontal con teclado verificado, scrollLeft 59.
- Nueva meta: diálogo dentro del viewport. Nueva evidencia: diálogo dentro del viewport con cuerpo desplazable, 976 px de contenido dentro de 566 px visibles. Nuevo reporte de Incidencias es formulario en línea, no modal.
- Se abrieron/cerraron formularios sin guardar, aprobar, pagar o cambiar permisos desde el navegador. Restaurado el viewport original y regreso a Configuración. La navegación móvil es smoke visual, no envío integral de todos los formularios.
- [Resultados de las nueve pantallas](../archivo-historico/refactorizacion_compensaciones/capturas/config-simple-09-movil-validacion.json), [Administración móvil](../archivo-historico/refactorizacion_compensaciones/capturas/config-simple-09-movil-administracion.jpg), [meta mensual](../archivo-historico/refactorizacion_compensaciones/capturas/config-simple-09-movil-meta.jpg), [evidencia](../archivo-historico/refactorizacion_compensaciones/capturas/config-simple-09-movil-evidencia-modal.jpg), [tabla de cargos](../archivo-historico/refactorizacion_compensaciones/capturas/config-simple-09-movil-tabla-cargos.jpg). Las demás capturas del bloque están en esa carpeta.

## Migración y recuperación

1. Requiere CONFIG-SIMPLE-08 instalado y dependencias anteriores de metas/cálculo/cierre/reporte.
2. Respaldar definiciones y ACL. Reemplazar primero el helper privado y después el resolver del SQL 27, dentro de una transacción.
3. Conservar permisos existentes; no abrir EXECUTE del helper a authenticated. Recargar esquema PostgREST.
4. Aplicar los cambios frontend exclusivos del módulo. No reejecutar semillas ni el SQL completo para sustituir dos funciones.

Baseline y rollback del estado previo al bloque en `ejecuciones/CONFIG-SIMPLE-09-2026-10-05T02-56-16-356Z/`. El runner admite exclusivamente hashes del bloque 08 o del código actual; aborta ante cambios ajenos. La consulta DROP al final del SQL 27 enumera solo las dos funciones afectadas y genera texto: no se ejecutaron DROP ni ALTER.

## Pendientes de aceptación

- Carrera de dos RPC completas y carrera aprobación/cierre en sesiones independientes con fixtures confirmados; stress y distintos aislamientos.
- Conciliación con operaciones reales, sincronización tardía y familias multinivel; casos de todas las fuentes monetarias.
- Envío funcional de formularios y permisos desde DOM con cuentas de prueba, selección semántica de tipos en Incidencias y pruebas a otros anchos.
- Controles simples de condiciones complejas que siguen preservadas internamente, manual breve y checklist productivo.

No declarar certificación productiva ni cobertura integral de concurrencia únicamente por haber pasado el lock entre dos conexiones.
