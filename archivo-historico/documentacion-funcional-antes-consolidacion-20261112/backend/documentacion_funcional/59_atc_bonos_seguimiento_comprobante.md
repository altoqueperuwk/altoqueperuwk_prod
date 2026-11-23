# ATC: flujos manuales, seguimiento y comprobante

Fecha: 18/10/2026. Solo desarrollo. Avance por paquetes cerrados: 60%; no certifica nómina ni producción.

## Implementado

- Propuestas/TikTok: ficha propia preseleccionada, sin selector de beneficiarios; validación de tipo permitido y candado síncrono contra doble envío. No se calculan importes en el formulario.
- Backend: f_post_tb_compensacion_evento rechaza para alcance propio los bonos OTRO con beneficiario ajeno o responsable ajeno. Evita utilizar responsable propio como puente para atribuir un bono a un tercero. Se conserva el registro general de los demás dominios y roles.
- Meta SafetyPay: vista personal de mes, objetivo, monto pagado elegible, operaciones, avance y procedencia de objetivo heredado. Reutiliza el evaluador existente, no una suma alternativa. Si existe periodo consulta el cálculo compartido y devuelve únicamente el importe provisional propio y mensajes de bloqueo, nunca población ni snapshots administrativos.
- Colaborador del mes: vista de fuente pendiente Pancake mensual y resultados propios registrados. No equipara operaciones bancarias a atenciones Pancake ni asigna ganador/importes por inferencia.
- Comprobante: botón en detalle de sueldo aprobado/parcial/pagado, habilitado después de cargar pagos del mismo ID. HTML descargable imprimible/guardable como PDF por el navegador. No es boleta legal. Comprueba en centavos conceptos vs. componentes vs. total; pagos netos de reversas vs. cabecera/resumen/saldo. Ante inconsistencia no emite. Escapa nombres, conceptos y referencias.
- El detalle de sueldo fuerza solo lectura para ATC aun cuando un consumidor omita la propiedad readOnly.

## SQL y despliegue

27.compensaciones_evidencias_funciones.sql: f_post_tb_compensacion_evento.

43.compensaciones_atc_bonos_seguimiento.sql: f_get_compensacion_atc_bono_seguimiento(text,date). Solo sesión ATC con alcance propio y ruta exacta autorizada; no admite IDs ni sede elegidos por el cliente. Sin acceso anon/PUBLIC.

No hay ALTER TABLE, DROP COLUMN, DROP FUNCTION ejecutado ni escrituras financieras. Los SELECT de DROP son inventarios al final de los archivos, no eliminaciones.

Ejecutor: refactorizacion_compensaciones/scripts/atc-bonos-seguimiento.cjs. Por defecto transacción con rollback; --apply-development instala solo las dos definiciones afectadas y privilegios del nuevo contrato después de validar. Usa db-development.cjs, que rechaza un entorno distinto de development. Conserva respaldo de definiciones/ACL privado ignorado por Git, despliegue y resultado con SHA-256.

Última aplicación validada: refactorizacion_compensaciones/ejecuciones/atc-perfil-bonos-2026-10-18T23-23-11-611Z. 16 comprobaciones: dos perfiles, sin identidades ajenas, fuente mensual explícita, tipos fuera de contrato, beneficiario manipulado, ruta revocada y rol anon.

Producción pendiente: aplicar de forma controlada la definición actual de f_post_tb_compensacion_evento y luego 43, con sus dependencias 20/23/27/30/42 ya instaladas. El despliegue.sql del artefacto contiene solo estas definiciones y el nuevo contrato. Ejecutarlo dentro de BEGIN/COMMIT, conservando respaldo previo de producción; no utilizar el ejecutor development contra producción.

## Verificación

- Ejecución amplia de Compensaciones: 429 pruebas aprobadas, 10 omitidas en suites que requieren activación de backend. No equivale a todas las pruebas RPC de producción.
- Ejecución focalizada nueva: 19 pruebas aprobadas incluyendo autoría propia, doble envío, premio automático no registrable manualmente, avance sin promesa de pago, fuente ausente y comprobante con descuentos/reversas e inconsistencias.
- Build aprobado; advertencia de tamaño de bundle preexistente.
- Conciliación de datos existentes, solo lectura: 0 periodos, 0 comprobaciones económicas. Artefacto FINANZAS-CONCILIACION-2026-10-18T23-18-01-578Z. No se interpreta como nómina conciliada.
- Se intentó reutilizar una regresión financiera antigua: falló porque su contador global de jornadas incluía otras personas (240 frente a 0). Se revirtió todo. Se sustituyó por una prueba aislada nueva, sin modificar la regresión histórica.
- conciliacion-motor-backend.test.ts, activada con COMPENSACIONES_TEST_PG: aprobada con rollback. Fixture ATC separado: sueldo 1250; ausencia de un día en 24 laborables produce 1197.92; restaurar asistencia, calcular por RPC administrativa y leer sueldo devuelve 1250 y detalle neto de 125000 centavos, sin pago. Todo, incluido el periodo ficticio, se revierte.
- DOM con Ivonne: Meta SafetyPay muestra objetivo heredado de septiembre de S/ 500000, avance 0%, periodo pendiente y ningún bono provisional inventado. Colaborador del mes muestra Fuente mensual pendiente. No hubo altas ni decisiones económicas en el navegador.

## Pendientes para aceptación final

1. Identificar y conectar la fuente mensual de atenciones efectivas Pancake (API/exportación autorizada) y reglas de desempate del reconocimiento. Una pantalla de fuente pendiente no completa este bono.
2. Acreditar elegibilidad, cliente/operación, plazo y no duplicidad de TikTok y demás flujos manuales contra las reglas aprobadas.
3. Periodo de prueba controlado con fuentes y dos actores administrativos cuando proceda: aprobación, pago/reversa, cierre y comprobante personal por DOM. No se crea una nómina persistida sin acordar ese escenario.
4. Completar pruebas de acceso de detalle/exportación en todos los dominios. El recibo solo usa información previamente autorizada; no sustituye pruebas negativas RPC.
