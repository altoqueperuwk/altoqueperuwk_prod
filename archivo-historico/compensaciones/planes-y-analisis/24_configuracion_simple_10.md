# CONFIG-SIMPLE-10 — carreras RPC y conciliación verificable

2026-10-04 (Lima). Scripts de pruebas implementados; no se modifican ni compilan nuevas funciones SQL en esta entrega. Se usa el backend del bloque 09 ya instalado en desarrollo. Producción, usuarios y permisos permanecen intactos.

## RPC completas y carga acotada

- Runner: `scripts/pruebas-rpc-concurrentes-10.cjs`, argumento obligatorio: ruta del módulo pg. Usa la conexión marcada development en `.env.example`.
- Plan aislado `TEST_RPC_RACE_10`, ids negativos reservados y periodos futuros febrero/marzo 2028. No renombra el plan general ni cambia configuraciones existentes. No registra pagos.
- Fixtures confirmados temporalmente para que conexiones independientes vean los mismos eventos. Identidades existentes solo referenciadas: no crea usuarios ni modifica sus roles/accesos. El registrador de los eventos ficticios se prepara explícitamente como otro actor para probar la aprobación, no como ejemplo de auditoría de altas reales.
- Dos eventos y luego seis eventos diferentes del mismo beneficiario/concepto/mes: cada sesión ejecuta la RPC completa `f_post_compensacion_meta_jefatura_resolver` y confirma/revierte su propia transacción. Las sesiones utilizan la misma cuenta administradora autorizada; no simula seis cuentas distintas.
- Barrera previa asegura que las 2/6 solicitudes ya esperan el mismo lock antes de liberarlas. Se consulta el PID real después de BEGIN, compatible con conexiones que asignan backend mediante pooler; no se confunde con el PID inicial del cliente.
- En cada grupo hay exactamente una aprobación persistida por S/200. El resto recibe P0001 por bono mensual duplicado. Las declaraciones de revisores de solicitudes fallidas se revierten; no quedan en los eventos pendientes.
- [Ejecución aprobada](ejecuciones/CONFIG-SIMPLE-10-RPC-2026-10-05T03-14-02-224Z/resultado.json): 10 comprobaciones. [Repetición previa aprobada](ejecuciones/CONFIG-SIMPLE-10-RPC-2026-10-05T03-10-00-620Z/resultado.json). No sumar repeticiones como nuevos casos.
- Después de la prueba se eliminan únicamente fixtures identificados y sus historiales/revisiones, comprobando el código propietario del plan e ids libres antes de crear. La última ejecución verifica cero filas principales residuales. Resultado `cleaned=true`, `cleanupVerified=true`.
- En caso de interrupción existe recuperación `--cleanup-fixture` en el mismo runner; comprueba propiedad antes de borrar. Los fixtures se pueden regenerar mediante el script. Los contadores de identidad consumidos no se resetean.

Cobertura: RPC reales en paralelo bajo READ COMMITTED, carga acotada de seis solicitudes. **No es stress sostenido, benchmark de producción, prueba de todos los aislamientos ni carrera completa aprobación/cierre/cambio de meta.** No modifica las garantías declaradas para esos casos en el bloque 09.

## Conciliación de fuentes existentes

- `scripts/conciliacion-fuentes-10.cjs`: transacción REPEATABLE READ READ ONLY; no modifica operaciones ni publica información identificable de clientes/empleados.
- Julio, agosto y septiembre 2026: suma independiente por familias directas y asignación histórica, comparada en numeric PostgreSQL contra el helper de metas. Diagnostica falta de asignación, atribución a colaboradores ficticios y enlaces multinivel.
- [Resultado del diagnóstico](ejecuciones/CONFIG-SIMPLE-10-CONCILIACION-2026-10-05T03-12-04-666Z/resultado.json): desarrollo tiene 3 operaciones, 3 pagadas, **0 SafetyPay pagadas elegibles**. Los tres meses revisados no tienen muestra monetaria de esa fuente.
- Estado correcto: **insufficient_data**, no aprobado. La primera ejecución arrojó igualdad de conjuntos vacíos; la implementación se corrigió para que ese caso nunca certifique conciliación real.
- No existe comparación contra producción ni contra una planilla liquidada por el cliente. La igualdad con el algoritmo actual comprobaría implementación, no por sí sola corrección de todas las reglas del negocio.

Para cerrar aceptación financiera se necesita muestra anonimizada de operaciones elegibles con sus referencias de usuario y fechas, asignaciones históricas correspondientes y resumen esperado de pago. Puede cargarse con autorización explícita a desarrollo; no copiar/importar producción automáticamente ni inferir resultados contables como datos confirmados.

## Aceptación técnica y funcional

- DOM de Configuración: se selecciona sede, se intenta meta cero, aparece **La meta debe ser mayor que cero.** y el formulario permanece abierto. Se cancela sin guardar y se confirma cierre. [Captura](../archivo-historico/refactorizacion_compensaciones/capturas/config-simple-10-validacion-meta.jpg).
- No se enviaron importes válidos, aprobaciones o pagos desde DOM. El rechazo de campos obligatorios no se contabiliza aquí como caso aprobado: su mensaje no quedó verificado de forma concluyente.
- Sintaxis Node de ambos runners verificada. No se ejecuta build ni se vuelven a atribuir a esta entrega las 111 pruebas frontend del bloque 09: no hubo cambios al frontend en este bloque.
- [Checklist de aceptación por módulo](25_checklist_aceptacion_funcional.md). Distingue evidencia técnica de aceptación por el cliente; no se marca conformidad del cliente por él.

Pendientes: muestra real elegible y conciliación con importe esperado; carreras aprobación/cierre/meta, stress sostenido y aislamientos alternos; controles simples restantes y aceptación funcional con datos autorizados. La estimación global se mantiene conservadora en ~85%.
