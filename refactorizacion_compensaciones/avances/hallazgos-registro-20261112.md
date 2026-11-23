# Registro de Hallazgos con Perfil Jefe — Pruebas y Corrección

12/11/2026, America/Lima. Desarrollo exclusivamente.

## Verificación realizada

Una identidad Jefe real, rol PostgreSQL authenticated y permisos individuales vigentes. ATC real autorizado de su equipo y referencia a cliente existente. Las filas de hallazgos, comisión, referencia e historial son pruebas transaccionales identificadas por clave QA y se revierten; no se aprueban penalidades/comisiones ni se liquidan importes.

| Captura | Variantes probadas | Resultado final |
| --- | --- | --- |
| Mal Flujo SafetyPay | Monto vacío/erróneo y Código vacío | Guardado, consulta y envío correctos |
| Conversación al Aire | Abandono de chat; Proceso al aire | Ambas variantes correctas |
| Error en Registro o Código | Error de datos; Error Registro Manual; Error de Códigos | Tres variantes correctas y distinción conservada |

En seis registros se comprobó autor/beneficiario/responsable, ruta/código, motivo, evidencia vacía, comisión única pendiente separada, idempotencia de captura y aparición en bandeja propia. La tarifa procede del catálogo y el alta no aprueba importes.

Otros cuatro grupos: concepto de otra ruta/DNI inválido/responsable propio; falta del permiso específico pese a otros accesos; bloqueo de ATC como registrador de Jefatura; reenvío sin duplicar ENVIADO. Todas las comprobaciones invocan las funciones reales, no copias simuladas de sus validadores.

## Fallo encontrado y solución

[Reproducción del fallo](../../archivo-historico/compensaciones/ejecuciones/hallazgos-registro-2026-11-12T13-10-17-008Z/resultado.json): el alta de las seis variantes violaba tb_compensacion_evento_revision_decision_ck al registrar BORRADOR como decisión de revisión de la comisión. La creación fallaba atómicamente, por lo que no podía confirmarse el envío.

SQL114 elimina esa revisión inválida: no cambia la restricción y conserva el estado BORRADOR del evento. El historial de la comisión se inicia con ENVIADO. También admite reintento propio PENDIENTE y registra el envío de la comisión solo cuando cambia desde BORRADOR, manteniendo autorización, ruta/concepto y orden de bloqueo período→evento.

[Instalación en desarrollo](../../archivo-historico/compensaciones/ejecuciones/hallazgos-registro-2026-11-12T13-15-42-611Z/resultado.json): las pruebas se revirtieron antes de instalar solo las dos funciones; se preservaron ACL y se contrastaron los cuerpos instalados. Sin ALTER TABLE, DROP COLUMN, ejecución de DROP, cambios de tarifa o de permisos. Consulta DROP informativa al final del archivo.

[Ejecución final contra funciones instaladas](../../archivo-historico/compensaciones/ejecuciones/hallazgos-registro-2026-11-12T13-16-39-944Z/resultado.json): 10 grupos aprobados, cero fallos, sin parche temporal y cero eventos de prueba restantes tras rollback. Las secuencias pueden avanzar aunque se reviertan las filas.

## Frontend y límites

46 pruebas dirigidas aprobadas: caza-errores-form.test.tsx, incidencias.service.test.ts y jefatura-route-policy.test.ts. Incluyen guardado/envío de las tres opciones, selección automática, distinción manual/código, rutas directas, ausencia de adjuntos y confirmación de servidor. npm run build correcto, con advertencia previa de bundles grandes.

Los tests de formularios y servicio usan mocks; la integración usa RPC/roles reales en PostgreSQL. No se registraron formularios persistentes por navegador. No certifica aprobación/rechazo, descargos, liquidación, todas las sedes ni producción. Esos recorridos mantienen aceptación pendiente en contexto-actual/08.

## Cómo repetir

node scripts/hallazgos-registro-development.cjs

Sin flags: solo comprueba, siempre revierte datos. --with-fix instala SQL114 temporalmente en la transacción de pruebas; --apply-fix instala únicamente sus dos funciones después de pruebas satisfactorias y rollback de fixtures. El ejecutor exige la identidad del servidor de desarrollo y versiones base conocidas. No usar instaladores anteriores SQL111/113 para reemplazar alta/envío: reintroducirían el fallo.
