# CONFIG-SIMPLE-08 — Administración simple y revisión de jefatura

2026-10-04. Backend aplicado exclusivamente en desarrollo. Frontend modificado dentro de `src/features/compensaciones`. Sin cambios en producción, `tb_usuario` ni componentes compartidos.

## Experiencia implementada

- Configuración muestra Administración: pagos, bonos, metas, sueldos por cargo, horarios y descuentos, con componentes Untitled UI y colores semánticos existentes.
- Se retiran del flujo visible planes, versiones, publicación y configuración avanzada. No se eliminan matrices ni snapshots históricos de la base de datos.
- La carga de la pantalla es de lectura: no crea borradores ni activa tarifas. Si falta catálogo editable, el usuario pulsa **Habilitar edición**. La preparación es idempotente, clona el catálogo del plan general y no publica ni activa importes.
- **Guardar parámetros** conserva el contrato efectivo existente: tarifas y horarios desde mañana en Lima; pagos y liquidaciones previas no se reescriben.
- **Nueva meta mensual** solicita únicamente sede, mes e importe positivo. El frontend agrega el indicador y referencia internos; rechaza duplicados de sede/mes antes de enviar. El backend conserva su protección de periodos aprobados/cerrados. Crear una meta usa su RPC existente, no el lote de tarifas: tiene guardado independiente.
- Permisos de usuarios quedan en una sección separada y plegable, visible para administradores. No se conceden accesos al cargar la pantalla.
- El bono compartido no aparece como opción de registro manual de Evidencias: se calcula en Liquidaciones. El resolver rechaza aprobar el tipo canónico META_AREA; no se ha eliminado el endpoint de registro histórico.

## Bono de jefatura

Para aprobar META_SEDE_SAFETYPAY se exige:

1. Asignación de Jefe de Tienda, bono fijo y cantidad uno.
2. Meta positiva y cumplimiento del umbral capturado (100% si falta), evaluado con operaciones pagadas mediante el helper del bloque 07.
3. Sustento y comentario del revisor.
4. Confirmación explícita del revisor: cuotas cumplidas, calidad verificada y ausencia de chats descuidados.
5. Ningún bono ya aprobado/liquidado del mismo concepto, beneficiario y mes, en la comprobación secuencial.

El nuevo formulario utiliza una RPC de revisión específica. La RPC general no permite aprobar sin la declaración del actor actual. La declaración y aprobación son atómicas; el snapshot conserva revisor, fecha, condiciones y meta evaluada. Se preserva separación entre quien registra y quien aprueba.

**Inferencia beta:** cuotas, calidad y chats se verifican humanamente con evidencia. Los valores de cuotas capturados se conservan, pero este bloque no acredita su cumplimiento mediante una integración automática con mensajería. Las casillas no deben presentarse como mediciones del sistema. No se modifican importes confirmados por el cliente.

## SQL y migración selectiva

Prerequisitos: bloques CONFIG-SIMPLE-01–07, particularmente helper de metas en SQL 23 y cálculo/liquidación del SQL 30.

Orden de esta entrega:

1. SQL 22: `f_post_compensacion_configuracion_preparar()`.
2. SQL 27: reemplazar `f_post_tb_compensacion_evento_resolver` conservando firma y permisos.
3. SQL 27: `f_post_compensacion_meta_jefatura_resolver(bigint,text,boolean,boolean,boolean)`.
4. Nuevas RPC: REVOKE de PUBLIC/anon, EXECUTE para authenticated, controles de contexto y alcance dentro de las funciones. Recargar esquema PostgREST.
5. Desplegar frontend conectado a esas RPC; comprobar usuario administrador y revisión con segundo actor autorizado.

No hay ALTER TABLE, DROP COLUMN ni eliminación de funciones/tablas ejecutada. Al final de cada SQL está la consulta generadora de DROP para las funciones afectadas; genera texto, no ejecuta esos DROP. No reejecutar semillas ni los archivos SQL completos indiscriminadamente.

- [Aplicación de definiciones: 189 comprobaciones, COMMIT](ejecuciones/CONFIG-SIMPLE-08-2026-10-04T19-26-32-943Z/resultado.json).
- Respaldo `baseline.json` y `rollback.sql` en esa misma carpeta: es el respaldo previo al despliegue. Los respaldos de validaciones posteriores contienen las definiciones ya instaladas y no sustituyen el respaldo inicial.
- [Validación ampliada: 194 comprobaciones, ROLLBACK](ejecuciones/CONFIG-SIMPLE-08-2026-10-04T20-44-27-933Z/resultado.json). Fixtures de usuarios referenciados, permisos, operaciones, asistencia, periodo, liquidación y pago revertidos. No se transfirió dinero ni se modificaron usuarios.
- Runner: `scripts/aplicar-configuracion-simple-08.cjs`, recibe la ruta del módulo pg. Sin `--apply-development` valida y revierte; con esa bandera aplica exclusivamente a la conexión marcada development en `.env.example`. Comprueba hashes para rechazar definiciones ajenas.

## Verificación realizada

- Backend: preparación sin activación, idempotencia, copia de condiciones, umbral de meta, sustento, revisión obligatoria, autoaprobación denegada, duplicado secuencial, cantidad fija y permisos. Regresiones de bloques 02, 04–07 y B2-01.
- Recorrido persistido ficticio: aprobación de bono S/200 → cálculo con detalle monetario → aprobación por segundo actor → registro de pago total y estado PAGADA. Cambio posterior de meta no modifica el snapshot de aprobación. Fecha de pago ficticia no futura; no certifica reglas de pago anticipado ni un ciclo real de cierre.
- Frontend: **111 pruebas en 18 archivos** de Compensaciones aprobadas. `npx tsc --noEmit -p tsconfig.app.json` sin errores. Sin `npm run build`.
- DOM de desarrollo: Administración sin controles técnicos, campos de metas en español, apertura/cierre del formulario sin guardar. Se reutilizó Vite del mismo repositorio en 5173 tras comprobar el proceso; no se inició otro servidor.
- [Captura Administración](../archivo-historico/refactorizacion_compensaciones/capturas/config-simple-08-administracion.jpg) y [captura meta mensual](../archivo-historico/refactorizacion_compensaciones/capturas/config-simple-08-meta-mensual.jpg). La validación visual es parcial de escritorio, no todo el módulo ni móvil.

## Pendientes explícitos

- Concurrencia: dos aprobaciones del mismo bono en sesiones distintas y carreras con cierre/cambio de meta. La comprobación secuencial de duplicado no certifica exclusión concurrente.
- Recorrido completo pago → cierre → reporte y conciliación de las fuentes reales, incluyendo familias de operaciones multinivel señaladas en el bloque 07.
- DOM integral de escritorio/móvil, scroll, permisos y formularios del resto de Compensaciones.
- Condiciones complejas como escalas y recargos siguen preservadas internamente, con algunos resúmenes de solo lectura; falta completar sus controles simples si se requiere modificarlas desde la web. No se debe ofrecer el editor técnico como solución cotidiana.
- Manual breve y checklist final de producción. Esta entrega no certifica salida a producción ni elimina deuda histórica del modelo.
