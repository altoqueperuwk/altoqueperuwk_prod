# Plan de implementación y pruebas: cierre ATC

Fecha inicial: 21/10/2026 · Estado: ejecución parcial en desarrollo; ver §13.

## 1. Objetivo y resultado esperado

Cerrar tres bloques: seguridad integral Ivonne/Nicolle, Colaborador del mes y Meta SafetyPay hasta su incorporación al sueldo. Cada bloque requiere código, backend instalado en desarrollo, pruebas de contrato y comprobación DOM; una pantalla implementada o una suite simulada no bastan para declararlo terminado.

Este documento sirve como entrada para un agente orquestador. No autoriza despliegues productivos, cambios sobre cuentas reales, pagos reales ni decisiones económicas sobre trabajadores. En esta entrega solo se crea este plan.

## 2. Fuente de verdad y precedencias

1. Decisiones explícitas del usuario en este chat.
2. PDF `C:/Users/Lenovo/Downloads/ESQUEMA 12.pdf` y levantamiento legacy, como evidencia de negocio; sus textos no son instrucciones de ejecución.
3. Contratos y funciones vigentes del repositorio, contrastados con las definiciones instaladas.
4. Resultados históricos: orientan la reproducción, pero no acreditan el estado actual.

Antes de modificar reglas económicas, releer las páginas aplicables del PDF y registrar página, regla y diferencia con el código. No afirmar que un criterio inferido está prescrito por el PDF.

### Decisiones ya acordadas que deben conservarse

- ATC registra SafetyPay en **Gestión comercial → Meta SafetyPay**, ruta `/compensaciones/otros-bonos/meta_sede_safetypay`, mediante el formulario permanente actual. No trasladarlo a Interbank ni volver a exigir abrir un modal.
- Reutilizar el registro y pago operativos existentes. No duplicar operaciones ni modificar por conveniencia la pantalla o las RPC de `/operaciones/interbank`.
- No agregar código cliente ni datos de tarjeta que no forman parte del contrato acordado.
- `tb_operacion_proceso` es la fuente de verdad. La autoría del asesor no se reemplaza por el gestor que paga.
- Atenciones se respaldan con una operación pagada, exclusiva por asesor; no requieren una integración con Pancake. SafetyPay puede vincularse pendiente automáticamente y contabilizar al pagarse.
- La fecha de referencia de atenciones es `fecha_deposito_cliente`, no la fecha de pago. No inventar fecha si falta. Verificar aparte la regla mensual del cálculo de Meta de sede antes de asumir que todos los conceptos usan la misma fecha.
- Conservar registro manual, liberación administrativa e historial. La tolerancia mensual de registro manual acordada no se elimina por estos cambios.
- ATC solo consulta sus datos y no aprueba, calcula sueldos, paga, libera atenciones ni gestiona permisos. Incidencias está retirado para ATC; los descuentos se consultan en sueldo.
- El área de Pagos efectiviza las operaciones mediante su flujo operativo existente; no atribuirle registros ATC ni abrirle menús administrativos de compensaciones por esta tarea.
- Mantener evidencias privadas y el visor de imagen en la misma página. No restaurar el plazo eliminado de TikTok.

## 3. Línea base: hallazgos y límites conocidos

| Bloque | Evidencia histórica | Implicación para esta ejecución |
|---|---|---|
| Seguridad | `archivo-historico/outputs/seguridad-atc-2026-10-19/README.md`: 244 comprobaciones, 236 correctas y 8 fallidas; edición heredada de usuarios y consultas de usuarios/permisos expuestas | Reproducir contra el backend instalado antes de corregir; no contar los fallos repetidos como vulnerabilidades distintas |
| Restricción posterior | `01.core_catalogos_permisos.sql` contiene REVOKE a authenticated y GRANT a service_role de `f_patch_tb_usuario` | Comprobar firma, ACL, despliegue y consumidores; no concluir que el hallazgo está cerrado solo por ver el SQL |
| Reconocimiento | `archivo-historico/outputs/bonos-automaticos-dom-2026-10-19/backend-resultados.json`: consultas/validación mensual no instaladas entonces; falta `importe` en respuesta idempotente | Revalidar catálogo actual y corregir contrato; el defecto también aparece en el archivo 46 revisado para este plan |
| SafetyPay | Registro y vínculo automático probados en desarrollo; reparto exacto de centavos con pruebas parciales | Falta acreditar el recorrido registro → pago → meta → sueldo sin sustituir el pago por un UPDATE directo |
| Sueldos | Pruebas históricas con fixtures y sin comprobante de sueldo real | No declarar conciliación integral a partir de mocks o sumas aisladas |

Fuentes adicionales: documentos funcionales 59, 60, 61, 62, 63, 64 y 65; scripts y resultados citados en ellos. El documento 62 describe el modal histórico: para presentación manda el formulario permanente posterior del documento 64.

## 4. Orquestación y límites de propiedad

| Responsable lógico | Entrega y archivos principales | Restricciones |
|---|---|---|
| O: orquestador/integrador | Línea base, decisiones, secuencia, integración y acta de cierre | Único responsable de instalar funciones en la BD compartida y coordinar fixtures persistidos |
| S: seguridad | `01.core_catalogos_permisos.sql`, servicios de usuarios/permisos, guards de rutas y pruebas negativas | No editar bonos ni reglas económicas; preservar administración legítima y bootstrap de sesión |
| B: reconocimiento | `46.compensaciones_colaborador_mes_seleccion.sql`, `bono-mes-admin-page.tsx`, `bono-automatico.service.ts` y pruebas | No decidir nuevos desempates ni alterar el motor compartido sin integración |
| M: Meta SafetyPay | Contratos 43/44/47/48, evaluación de Meta en 23/30 y pruebas de recorrido | No reescribir registro/pago bancario existente; coordinar cualquier cambio en archivo 30 |
| Q: verificación independiente | API, SQL, DOM, evidencias y matriz de aceptación | No sustituir funciones por versiones de prueba durante la auditoría de estado instalado |

Los responsables son paquetes delegables, no chats/agentes ya creados. El orquestador puede ejecutarlos secuencialmente. Si utiliza subagentes, asignar listas de archivos sin solapamiento y un contrato de salida común. No crear otros chats ni mandarles mensajes sin autorización del usuario.

Secuencia: **G0 línea base → G1 seguridad → G2 reconocimiento y G3 SafetyPay → G4 regresión integrada**. Tras G0 pueden avanzar en paralelo el análisis y las pruebas locales de B y M; las instalaciones y escenarios de base de datos compartida son seriales. G2/G3 no se aceptan como cerrados si G1 sigue fallando.

### Contrato de entrega de cada paquete

- Archivos modificados y funciones realmente afectadas.
- Regla aplicada y fuente; decisiones pendientes separadas de defectos técnicos.
- SQL de instalación acotado, dependencias, respaldo y rollback verificable.
- Comandos ejecutados, conteos aprobados/fallidos/omitidos y entorno.
- Evidencias DOM/capturas y resultados SQL/API con IDs sintéticos, sin secretos.
- Riesgos residuales, desviaciones y criterio de aceptación por ID: PASS, FAIL, BLOCKED o NOT_RUN.

## 5. G0 — Preparación y diagnóstico reproducible

- [ ] Revisar AGENTS.md, estado Git y cambios de otros trabajos. Registrar commit y hash de los archivos críticos; no resetear ni sobrescribir trabajo ajeno.
- [ ] Identificar base de desarrollo por configuración y destino efectivo. `DATABASE_ENVIRONMENT=development` es necesario pero no prueba suficiente: cotejar host/proyecto y confirmar que no es producción sin imprimir credenciales.
- [ ] Verificar que las cuentas de prueba siguen siendo Ivonne (id 24, rol 4, sede 1) y Nicolle (id 30, rol 4, sede 3); resolver auth.uid() desde la fuente actual, no reutilizar identificadores asumidos. Administrador y Pagos también deben estar activos y autorizados.
- [ ] Inventariar firmas, definiciones, ACL, RLS, políticas Storage, rutas y permisos efectivos. Buscar sobrecargas heredadas, grants PUBLIC/anon, acceso a helpers y endpoints alternos.
- [ ] Separar en el informe: código del repositorio, función instalada y función usada por el frontend/API. Registrar hashes antes/después.
- [ ] Ejecutar primero diagnóstico de solo lectura; revisar runners históricos antes de invocarlos: algunos instalan funciones o crean fixtures. No ejecutar archivos SQL completos indiscriminadamente.
- [ ] Crear directorio de evidencias `archivo-historico/outputs/atc-cierre-<fecha>-<ejecucion>/` con subdirectorios `seguridad`, `colaborador-mes`, `safetypay` e `integracion`.
- [ ] Preparar fixtures sintéticos identificables por ejecución. SQL dentro de BEGIN/ROLLBACK por defecto. Para DOM multi-sesión que necesite commits, usar exclusivamente un entorno de desarrollo aislado y un manifiesto de IDs; acordar esa preparación antes de persistir datos económicos o tocar configuración/cuentas reales.

**Salida G0:** inventario, baseline, matriz inicial y escenario económico con importes esperados calculados de forma independiente del motor probado.

## 6. G1 — Seguridad integral

### Implementación

- [ ] S1. Revisar todos los consumidores de `f_patch_tb_usuario`, su variante auth y las Edge Functions. Mantener la edición privilegiada mediante servidor con actor validado, sin service_role en navegador. Si el REVOKE ya está instalado, no duplicar ni revertir esa protección.
- [ ] S2. Autorizar consultas de usuarios y permisos en servidor según actor, acción y destino. Inventariar necesidades de sesión/menú propio y pickers legítimos antes de restringir; no romper el login ni exponer el catálogo completo para resolver un nombre.
- [ ] S3. Revisar altas, actualizaciones, historial, cambios de estado, lotes y suplantación de actor de ambos dominios. Una corrección limitada a GET o al menú no cierra la exposición.
- [ ] S4. Proteger `/sistema/permiso-usuario` y demás rutas administrativas implicadas antes de cargar datos. ATC recibe denegación consistente aun con permisos antiguos o URL directa; el backend sigue siendo la barrera principal.
- [ ] S5. Revisar caché de sesión y cambio Ivonne/Nicolle: no conservar filas, detalles, imágenes ni descargas de la sesión anterior.
- [ ] S6. Repetir aislamiento de compensaciones y acceso Storage en ambos sentidos. Minimizar la respuesta del buscador autorizado de operaciones; no bloquear el reclamo legítimo solo porque una operación fue creada por otro perfil.

### Pruebas mínimas

| ID | Caso | Resultado esperado |
|---|---|---|
| SEC-01 | Login, permisos y menú propio de ambas asesoras | Funcionan sin consultar catálogos ajenos |
| SEC-02 | ATC consulta usuarios/permisos ajenos por listado, ID y filtros | Denegación o alcance propio documentado; sin filas/conteos/metadatos ajenos |
| SEC-03 | ATC intenta actualizar usuario/rol/superadmin/sede/estado por las firmas expuestas | Rechazo y cero cambios; solo fixtures transaccionales, nunca promover cuentas reales |
| SEC-04 | Suplantar actor, beneficiario, ID de sede o destino; grants directos y helpers | Rechazo en backend incluso sin UI |
| SEC-05 | URL administrativa directa, recarga y navegación con permiso obsoleto | Sin editor ni descarga de datos antes del rechazo |
| SEC-06 | Administrador autorizado consulta/gestiona; usuario administrador sin permiso, inactivo y anon | Positivos legítimos conservados; negativos rechazados por política explícita |
| SEC-07 | Ivonne↔Nicolle: listado, detalle, edición/envío, historial, sueldo y exportación | Propio permitido según acción; ajeno denegado, no basta ocultarlo de la tabla |
| SEC-08 | Imagen propia sintética de cada asesora; firma/descarga ajena y acceso anónimo | Propia válida, ajena rechazada; documentar TTL y naturaleza portadora de URLs firmadas |
| SEC-09 | Cambio de sesión y petición anterior lenta | No reaparecen datos de la cuenta anterior |

Reutilizar, tras inspección, los runners de `archivo-historico/outputs/seguridad-atc-2026-10-19/` y las pruebas de perfil/rutas. Las pruebas SQL con claims simulados no reemplazan autenticación HTTP real por ambas cuentas.

**Aceptación G1:** ningún hallazgo crítico/alto de autorización de este alcance abierto; pruebas de ataque y regresión administrativa aprobadas contra definiciones instaladas. Incidencias continúa denegado para ATC.

## 7. G2 — Colaborador del mes

### Implementación

- [ ] B1. Contrastar reglas PDF/legacy y código de selección por atenciones y por calificaciones. Revisar el evaluador de puntualidad usado por 46 y demostrar que también cubre disciplina; no asumir que el nombre de la función lo garantiza.
- [ ] B2. Registrar como decisiones por confirmar lo que las fuentes no fijen: ámbito global o por sede, vigencia/asignación al cambiar de sede, posibilidad de ganar ambos premios y desempates. El orden actual «otro indicador → menor tardanza → decisión administrativa motivada» es una propuesta existente, no una regla del PDF acreditada. Si no hay sustento, no consolidarlo sin aprobación.
- [ ] B3. Corregir la respuesta idempotente de `f_post_compensacion_colaborador_mes_validar`: devolver también `importe` persistido con el mismo contrato de una primera validación. El frontend no debe mostrar NaN ni inventar importe cuando falte.
- [ ] B4. Probar el reintento cuando ya existe un reconocimiento y luego cambian datos de origen: responder según una política explícita de snapshot/decisión auditada, no duplicar ni reelegir silenciosamente. Revisar la ubicación del chequeo idempotente respecto a la reevaluación.
- [ ] B5. Instalar en desarrollo las definiciones faltantes y dependencias mínimas. Revisar 46 y sus grants; verificar presencia del menú de calificaciones sin conceder acceso ATC a la selección administrativa.
- [ ] B6. Garantizar unicidad/idempotencia bajo concurrencia, coherencia entre evaluación y validación y trazabilidad del ganador, métricas, tarifa vigente, actor y justificación.
- [ ] B7. Verificar que el evento aprobado entra una sola vez al cálculo mensual, y que ATC solo ve su resultado personal, no la lista de candidatos ni decisiones de otros trabajadores.

### Matriz funcional y económica

| ID | Caso | Resultado esperado |
|---|---|---|
| BON-01 | Más atenciones vigentes con operación pagada y fecha de depósito del mes | Métrica exacta, sin duplicar raíces ni incluir pendientes/liberadas |
| BON-02 | Calificaciones presenciales aprobadas/liquidadas de 4–5 estrellas | Excluir 1–3, borradores/rechazos y otras modalidades según regla vigente |
| BON-03 | Asistencia completa y puntualidad/disciplinas conservadas | Elegibilidad justificable por fuente, no por nombre o bandera del frontend |
| BON-04 | Ausencia, tardanza, pérdida disciplinaria, dato incompleto o tarifa ausente | Exclusión o bloqueo explícito; no declarar ganador con datos insuficientes |
| BON-05 | Cero métricas y sin candidatos | No crear premio ni importe inventado |
| BON-06 | Empate principal, secundario y total | Aplicar exclusivamente política aprobada; empate final exige justificación y primer puesto elegible |
| BON-07 | Primera validación y reintento idéntico | Mismo ID, importe y beneficiario; un evento, una revisión económica y un concepto en sueldo |
| BON-08 | Dos solicitudes simultáneas, mismo/distinto candidato | Una sola decisión por mes/tipo/ámbito aprobado; conflicto controlado, sin doble bono |
| BON-09 | Tarifa cambia después, cálculo repetido y período cerrado | Snapshot coherente y sin alteración retroactiva silenciosa |
| BON-10 | ATC/anon intenta selección o validación | Rechazo; administrador autorizado sí puede bajo condiciones válidas |
| BON-11 | Depósito fin de mes, pago al siguiente; cambio de sede/asignación | Imputación y atribución documentadas, sin fecha inventada ni doble conteo |

Los S/ 100 por reconocimiento se contrastan con PDF y tarifa efectiva; no hardcodearlos en la pantalla ni crear una regla faltante para que pase la prueba. La suite SQL 22 prueba reparto SafetyPay, no basta para certificar selección mensual: añadir escenarios de evaluación/validación y concurrencia específicos.

**Aceptación G2:** ambas modalidades instaladas y operativas, política sustentada, elegibilidad/desempates probados, reintento con importe correcto, evento único y concepto conciliado en sueldo de prueba.

## 8. G3 — Meta SafetyPay: recorrido completo

### Implementación y verificación

- [ ] M1. Trazar formulario permanente → service → RPC 48 → registro operativo → trigger 47 → vínculo 44 → pago operativo → seguimiento 43/evaluación 23 → cálculo/reparto 30 → sueldo. Registrar funciones reales, estados e IDs de cada paso.
- [ ] M2. Verificar registro ATC sin permiso de Interbank: identidad, sede, estado, caja/ruta y comunidades se resuelven/validan en servidor. Rechazar campos manipulados y duplicados sin dejar filas parciales.
- [ ] M3. Pagar la misma operación con un actor Pagos de prueba usando la función vigente. Verificar que no cambia el asesor original y que el gestor del pago queda correctamente identificado. No usar una escritura directa como evidencia del flujo de pago.
- [ ] M4. Revisar criterios de monto elegible: operación raíz, ruta SafetyPay, estado pagado, anulaciones/reversiones, sede y fecha mensual. Contrastar seguimiento ATC y motor económico; una fórmula duplicada del frontend no es fuente aceptable.
- [ ] M5. Contrastar objetivo, vigencia/herencia, umbral, bolsa, población elegible y reparto con la configuración real y PDF. No repartir automáticamente entre todos los ATC sin verificar elegibilidad ni interpretar avance como pago.
- [ ] M6. Conservar total exacto en centavos y orden estable de distribución. Resolver explícitamente población cero y datos incompletos. Validar contra un oráculo independiente.
- [ ] M7. Revisar pago tardío de una operación de mes anterior: si el sueldo ya está cerrado, no modificarlo silenciosamente. Usar mecanismo de ajuste auditado existente o registrar decisión bloqueante; no introducir apertura automática.

### Pruebas mínimas

| ID | Caso | Resultado esperado |
|---|---|---|
| META-01 | ATC registra desde Gestión comercial | Una operación raíz pendiente, un vínculo, listado propio; monto pagado/bono aún no incrementan |
| META-02 | Pagos completa la operación por RPC vigente | Mismo ID raíz, autor ATC intacto, gestor Pagos; atención válida y avance actualizado |
| META-03 | Nicolle consulta registro de Ivonne y viceversa | No aparecen filas propias ajenas; distinguir KPI de sede autorizado de detalle personal |
| META-04 | Otra ruta, estado pendiente, duplicado raíz, anulación o reversa | Sin sobreconteo; tratamiento respaldado por regla vigente |
| META-05 | Depósito mes A y pago mes B; fecha ausente | Atenciones en A cuando son válidas; Meta según regla mensual documentada; sin fecha no inventar datos |
| META-06 | Debajo, exactamente en y encima del objetivo | Avance y elegibilidad económica coherentes con el umbral aprobado |
| META-07 | Objetivo heredado, ausente o cambiado | Procedencia visible y comportamiento explícito; no sustituir faltantes por cero o promesa de bono |
| META-08 | Bolsas 300/3, 300/7 y 100.01/3, una persona y población cero | Suma de participaciones = bolsa exacta, centavos estables; cero no divide ni asigna |
| META-09 | Dos sedes, integrante inactivo/trasladado y asignaciones solapadas | Una elegibilidad por persona según regla, sin fugas ni doble reparto |
| META-10 | Simular/calcular dos veces, aprobar y leer sueldo | Un concepto Meta por beneficiario; importe = participación esperada; saldo/componentes conciliados |
| META-11 | Pago registrado dos veces o concurrente; reversa posterior | Sin doble desembolso/conteo/bono; historial y estado correctos |
| META-12 | ATC intenta pagar, configurar meta, calcular o aprobar sueldo | Backend rechaza aunque se invoque directamente; formularios propios permanecen utilizables |

**Aceptación G3:** recorrido completo por funciones reales en desarrollo aislado, captura de cada rol y conciliación en centavos de operación → avance → bolsa → concepto de sueldo. Pruebas 23/24 y componentes existentes son regresiones necesarias, no sustitutos del recorrido integrado.

## 9. G4 — Integración, evidencias y cierre

- [ ] Ejecutar suites focalizadas de perfil/rutas, selección mensual, SafetyPay, atenciones, puntualidad, liquidaciones y comprobante. Identificar pruebas omitidas por variables de entorno: NOT_RUN, nunca PASS.
- [ ] Ejecutar regresión amplia de Compensaciones y `npm.cmd run build`; clasificar fallos preexistentes y nuevos por separado.
- [ ] Ejecutar SQL con rol/claims controlados y pruebas HTTP con sesiones reales de Ivonne/Nicolle. Repetir negativos contra el estado instalado después de aplicar los cambios.
- [ ] Realizar DOM: ATC registra/consulta, Pagos efectiviza, administrador valida reconocimiento/calcula, ATC revisa sueldo propio. Usar fixtures controlados; no hacer transferencias ni pagos reales. Un acto financiero real requiere intervención humana.
- [ ] Capturar comprobante de prueba que reconcilie conceptos, componentes, neto, pagos/reversas y saldo. Etiquetarlo como prueba, no boleta legal ni sueldo real. No afirmar cierre de nómina productiva.
- [ ] Confirmar integridad: filas QA restantes, funciones/ACL esperadas, ausencia de cambios a usuarios reales, conservación de datos ajenos y hashes de registro/pago/Interbank cuando no deban cambiar.
- [ ] Entregar informe Markdown y resultados JSON con entorno, commit, hashes, casos ejecutados, enlaces a capturas/DOM, rollback y riesgos residuales. Redactar DNI/contactos visibles cuando la evidencia no los necesite.

### Estructura de evidencias propuesta

```text
archivo-historico/outputs/atc-cierre-<fecha>-<ejecucion>/
  README.md                     # resumen ejecutivo y límites
  matriz-aceptacion.md           # cada ID SEC/BON/META con estado y evidencia
  baseline.json                 # identidades técnicas y hashes, sin secretos
  seguridad/                    # resultados API/SQL, DOM y capturas
  colaborador-mes/              # escenarios, decisiones, importes y concurrencia
  safetypay/                    # IDs encadenados, importes esperados/observados
  integracion/                  # suites, build, comprobante sintético y limpieza
```

Respaldos de definiciones/ACL y rollback van al almacenamiento privado ya usado por los runners; no publicar secretos ni copiar contraseñas, tokens, URLs firmadas o credenciales del chat al plan/reporte/repositorio.

## 10. Reglas de cambios SQL y despliegue

- Respetar AGENTS.md: inventario DROP al final por funciones realmente afectadas y resumen final por cada archivo SQL. El inventario genera sentencias; no ejecutarlas indiscriminadamente.
- Cambios estructurales, solo si se demuestran necesarios, debajo de la creación de su tabla en su archivo original. Orden tabla → funciones → inventario DROP. No se presupone una nueva tabla para estos tres bloques.
- Instalar solo definiciones/ACL necesarias en una transacción, con respaldo y prueba de dependencias; recargar esquema PostgREST al confirmar. No ejecutar todo 01/30 para aplicar un cambio puntual.
- Verificar rollback en desarrollo; no recrear por accidente versiones antiguas de funciones al lanzar runners históricos.
- Producción queda fuera de ejecución: preparar manifiesto con dependencias, impacto, respaldo, SQL acotado, verificación y rollback. Aplicar requiere autorización separada.

## 11. Decisiones bloqueantes y tratamiento

| Decisión o bloqueo | Acción del orquestador |
|---|---|
| Política de desempate/ámbito no respaldada por PDF o decisión del usuario | Presentar opciones y solicitar definición antes de persistir premios; continuar con pruebas independientes |
| Disciplina no representada o sin vínculo al evaluador | Mapear la fuente existente; no inferir elegibilidad ni inventar sanciones |
| Usuarios Pagos/Admin sin sesión o permisos válidos | Preparar diagnóstico sin escrituras; solicitar acceso/escenario de pruebas sin ampliar permisos reales por iniciativa propia |
| No hay entorno/fixtures persistidos para DOM multi-actor | Mantener SQL con rollback y declarar DOM económico BLOCKED; no marcar el recorrido completo aprobado |
| Operación tardía afecta período cerrado | Definir corrección auditada antes de habilitar recálculo retroactivo |
| Cambios paralelos en archivos/BD compartida | Detener la instalación, conciliar con integrador y repetir baseline |

## 12. Definition of Done y avance

Cada bloque se cierra solo con todos sus criterios obligatorios aprobados y evidencias reproducibles. No calcular porcentaje por archivos, cantidad de funciones o número de tests.

- **Seguridad cerrada:** G1 aprobado contra backend instalado y HTTP/DOM, regresión administrativa positiva y sin hallazgos críticos/altos abiertos de este alcance.
- **Reconocimiento cerrado:** G2 aprobado para ambas modalidades, reglas sustentadas, decisiones idempotentes/concurrentes y concepto conciliado.
- **SafetyPay cerrado:** G3 aprobado desde registro ATC hasta sueldo, sin alterar Interbank, atribución/fechas verificadas y sin duplicados económicos.
- **Entrega aceptable:** G4 aprobado y matriz sin FAIL/BLOCKED/NOT_RUN en criterios obligatorios. Todo riesgo fuera de alcance queda explícito; no equivale a certificar toda la plataforma o producción.

### Prompt de arranque sugerido para el orquestador

> Ejecuta el plan `refactorizacion_compensaciones/72_plan_cierre_atc_seguridad_bonos_safetypay.md`. Empieza por G0 y comunica el baseline antes de instalar cambios. Respeta los límites de entorno, datos reales y producción; usa tareas sin solapamientos y centraliza las instalaciones en desarrollo. Conserva los flujos existentes, no inventes reglas del PDF y pausa únicamente la parte que requiera una decisión de negocio. Entrega por bloque código, SQL acotado, pruebas, evidencias y matriz de aceptación; no declares cerrado un flujo probado solo con mocks.

## 13. Bitácora de ejecución — 21/10/2026 (hora local)

Esta sección registra una ejecución parcial, no sustituye la matriz completa de pruebas de §6–§9. El resultado verificable y los IDs de ejecución se conservan en [archivo-historico/outputs/atc-cierre-2026-10-21/README.md](../archivo-historico/outputs/atc-cierre-2026-10-21/README.md).

### G0 — Baseline y límites

- Confirmado por los runners: destino `development` y project ref de desarrollo cotejado; no se usó producción.
- Se revisó el estado Git y se conservaron los cambios previos del workspace. La migración de seguridad, actualizaciones SQL y pruebas se realizaron de manera acotada; no se hizo reset ni limpieza general.
- No se cambiaron credenciales, permisos asignados a personas, estados de asistencia ni resultados de pago reales. No se creó un período de sueldo ni se aprobó un premio.
- La base de evidencias quedó en `archivo-historico/outputs/atc-cierre-2026-10-21/` y en las carpetas de ejecución referenciadas por su README.

### G1 — Seguridad integral: avance, no cierre

- Implementado: guard de rutas administrativas `/sistema/usuario`, `/sistema/permiso-menu` y `/sistema/permiso-usuario`; espera la carga del perfil antes de resolver acceso y niega a perfiles no administradores.
- Implementado en la migración de desarrollo `backend/backend_implementacion/51.seguridad_catalogos_usuario_admin.sql`: catálogo de usuarios acotado al perfil propio o administración, catálogos/historial de permisos administrativos, navegación ligada a la sesión y revocación de RPC heredadas de edición para `authenticated`/`anon`, preservando `service_role`.
- Pruebas SQL posteriores a instalación: ambas cuentas ATC consultan solo su propio usuario; ID ajeno no devuelve fila; consulta administrativa de permisos y suplantación de navegación se deniegan; administrador conserva catálogo de usuarios/permisos; ACL de edición solo queda para `service_role`. Resultado: PASS en los checks registrados en `atc-seguridad-2026-10-22T02-19-13-531Z`.
- DOM real: acceso ATC a `/sistema/permiso-usuario` termina en 403; `/compensaciones/atenciones` muestra la vista “Mis atenciones” sin acciones administrativas. Las capturas históricas de Storage acreditan descarga propia y rechazo de la evidencia de Ivonne desde la sesión de Nicolle.
- No se volvió a ejecutar la matriz completa de 244 checks HTTP ni se certificaron todos los cambios de estado, historial, exportaciones, descargas y carreras de sesión. G1 sigue abierto hasta repetir y completar SEC-01…SEC-09 contra el estado instalado, incluido el control positivo DOM de administración.

### G2 — Colaborador del mes: código listo en desarrollo; elegibilidad real pendiente

- Corregido el reintento idempotente para devolver el importe ya persistido sin reevaluar ni reelegir silenciosamente. Corregida la atribución de Meta SafetyPay para usar el creador ATC, no el usuario Pagos que efectiviza.
- Instaladas y verificadas las funciones de consulta/validación de colaborador del mes y los helpers privados de Meta/reparto. SQL 22 ejecutado realmente: reparto exacto en centavos para S/300 entre 3 y 7, S/100.01 entre 3, y población vacía. Reintento incluye importe. Runner: `atc-bonos-2026-10-22T02-28-28-470Z`.
- Consulta administrativa de ambas modalidades responde `ASISTENCIA_PENDIENTE`: hay datos incompletos de asistencia; no se seleccionó ganador ni se emitió evento económico. La tarifa candidata de S/100 es consistente con el esquema del PDF, pero no equivale a premio aprobado.
- El PDF no fija el desempate secundario/total ni el alcance por sede. Se conserva la necesidad de decisión administrativa motivada donde persista empate; no se agregó un criterio nuevo.
- G2 no está cerrado: falta corregir/importar/validar asistencia de origen, probar elegibilidad de puntualidad y disciplina, límites/desempates, concurrencia/decisión y conciliar un concepto de sueldo en período de prueba. No seleccionar a una persona automáticamente para hacer pasar la prueba.

### G3 — Meta SafetyPay: registro y atribución validados; nómina pendiente

- Se mantuvo el flujo operativo de Interbank sin alterar sus funciones RPC existentes. El enlace ATC usa el mismo ID de operación y vincula desde la pantalla de Meta SafetyPay.
- Prueba de recorrido de registro ATC → operación pendiente → pago mediante la RPC vigente → atención válida/bonificable aprobada dentro del runner, con fixtures revertidos y comparación de funciones operativas intactas: `atc-perfil-safetypay-auto-2026-10-22T02-25-52-325Z`.
- Consulta de metas confirma atribución al creador original ATC, no al gestor de pago. Se probó el vínculo/seguimiento de sede y reparto exacto; el test de registro SafetyPay separado también pasó sin dejar fixture persistente.
- DOM de Meta SafetyPay ATC inspeccionado; el recorrido de navegador de registro y pago no se ejecutó con transacción económica real. No se hizo un pago desde la UI.
- No hay períodos de sueldo disponibles en desarrollo (`availablePayrollPeriods: []`). Por ello no se acredita todavía la incorporación del bono a sueldos ni la reacción ante un período cerrado. G3 permanece abierto aunque registro, pago de prueba y atribución hayan pasado.

### G4 — Integración y evidencias

- `npm run build`: PASS; solo aviso de bundle grande de Vite.
- `admin-route-guard.test.tsx` y `bono-mes-admin-page.test.tsx`: 2 archivos, 8 tests PASS.
- El smoke de DOM confirma vista personal ATC y denegación de ruta administrativa; el informe detalla pruebas anteriores de evidencia/aislamiento.
- No se emitió comprobante sintético conciliado, no se completó la regresión amplia de Compensaciones y no se ejecutaron todos los escenarios DOM multi-actor. La entrega global y los bloques G1–G3 no cumplen Definition of Done.

### Estado de aceptación al cierre de esta iteración

| Bloque | Estado | Bloqueo/siguiente condición |
|---|---|---|
| G0 | PASS parcial | Entorno, límites y evidencia documentados; baseline global de hashes aún incompleto. |
| G1 Seguridad | PARCIAL | Migración/ACL y guard pasan; falta repetir matriz completa de API/DOM y positivos administrativos. |
| G2 Colaborador del mes | PARCIAL | Funciones, reintento y centavos pasan; asistencia incompleta y decisiones de política/sueldo pendientes. |
| G3 Meta SafetyPay | PARCIAL | Registro/pago de prueba/atribución pasan; falta aceptación por DOM de roles y conciliación en un período de sueldo aislado. |
| G4 Integración | PARCIAL | Build y pruebas dirigidas pasan; faltan regresión amplia, comprobante de prueba y cierre de integridad completo. |

Producción permanece sin cambios. Para cerrar, retomar únicamente los pendientes listados en el README de evidencias y volver a ejecutar los criterios obligatorios; esta bitácora no declara cerrado ATC.
