# Matriz ATC — resultado de esta ejecución

Estados: **PASS** = prueba repetible satisfecha; **PARCIAL** = parte del criterio aprobada, falta aceptación completa; **NOT RUN** = no ejecutado; **BLOCKED** = requiere datos/decisión antes de ejecutar. Evidencias JSON y DOM se enlazan desde el [README](README.md).

## Seguridad (SEC)

| ID | Estado | Resultado verificable / pendiente |
|---|---|---|
| SEC-01 | PARCIAL | Login/perfil propio observado en DOM; menú propio y permisos completos requieren repetir las comprobaciones para ambos perfiles después de instalar. |
| SEC-02 | PASS parcial | Listado de usuarios acotado a sí mismo y consulta de permisos administrativos denegada para ambas cuentas en SQL; falta repetir API HTTP con listado, ID y filtros. |
| SEC-03 | PASS parcial | ACL niega editar usuarios a `authenticated` y conserva `service_role`; no se intentó modificar una cuenta real. Faltan casos de rol/sede/estado con fixtures transaccionales. |
| SEC-04 | PASS parcial | RPC de navegación rechaza suplantar identidad y permisos se niegan a ATC; helpers/grants/endpoints alternos requieren matriz integral. |
| SEC-05 | PASS | Ruta administrativa directa de Ivonne termina en 403; Nicolle ya había mostrado 403. |
| SEC-06 | PARCIAL | SQL confirma el administrador conserva acceso a catálogos; falta positivo DOM administrador y negativos de usuario admin no autorizado/inactivo/anon en todas las rutas. |
| SEC-07 | PARCIAL | Tablas propias no cruzadas y operaciones administrativas previamente negativas; falta repetir detalles, ediciones, historial, sueldos/exportaciones en ambos sentidos tras el cambio. |
| SEC-08 | PASS previo / no repetido | Evidencia privada propia HTTP 200 y acceso cruzado rechazado. No se generaron nuevos objetos ni URLs firmadas. |
| SEC-09 | NOT RUN | No se completó prueba de respuesta lenta/cambio de sesión tras la instalación. |

## Colaborador del mes (BON)

| ID | Estado | Resultado verificable / pendiente |
|---|---|---|
| BON-01 | PARCIAL | Consulta real indica estado `ASISTENCIA_PENDIENTE`; no se acredita el mes entero. |
| BON-02 | PARCIAL | Función de modalidad calificaciones instalada; no hay aceptación por datos completos/casos 1–3 estrellas, borradores y rechazos en esta corrida. |
| BON-03 | BLOCKED | Fuente de asistencia incompleta; falta verificar puntualidad y disciplina con registro completo. |
| BON-04 | PARCIAL | Caso real incompleto mantiene la decisión bloqueada en vez de aprobar; resto de condiciones sintéticas no ejecutadas. |
| BON-05 | NOT RUN | Población/cero métrica no probada como decisión mensual. |
| BON-06 | BLOCKED | Desempates de negocio no fijados por PDF; no se eligió ganador ni se implementó regla nueva. |
| BON-07 | PARCIAL | Reintento devuelve importe persistido; concurrencia y concepto de nómina faltan. |
| BON-08 | NOT RUN | Solicitudes concurrentes de selección/validación no ejecutadas. |
| BON-09 | NOT RUN | Cambio de tarifa/cierre de período no probado integralmente. |
| BON-10 | PARCIAL | Guard/contrato admin y ACL probados; no se volvió a ejecutar todo el conjunto anónimo/ATC desde HTTP. |
| BON-11 | NOT RUN | Cambio de mes depósito/pago y cambio de sede/asignación no se aceptaron con datos completos. |

## Meta SafetyPay (META)

| ID | Estado | Resultado verificable / pendiente |
|---|---|---|
| META-01 | PASS en fixture | Registro ATC y vínculo único/pendiente; regresión controlada, sin operación persistente de prueba. |
| META-02 | PASS en fixture | Pago mediante RPC vigente, mismo origen/autor y atención bonificable; fixture revertido y funciones operativas existentes intactas. |
| META-03 | PARCIAL | Aislamiento personal entre perfiles ya probado; falta repetir alcance del KPI de sede con DOM actualizado. |
| META-04 | PARCIAL | Idempotencia/aislamiento de ruta probados en suites focalizadas; anulaciones/reversas requieren pruebas adicionales. |
| META-05 | PARCIAL | Fecha depósito como fecha de referencia validada en atenciones; regla mensual completa de Meta y fecha ausente requieren casos específicos. |
| META-06 | NOT RUN | Límites debajo/en/encima del objetivo no ejecutados en matriz de extremo a extremo. |
| META-07 | PARCIAL | Fuente/atribución de meta consultada; falta probar meta heredada/ausente/cambiada en cada caso. |
| META-08 | PASS | Función SQL ejecutada: S/300÷3, S/300÷7, S/100.01÷3 y población vacía con reparto exacto/estable. |
| META-09 | NOT RUN | Traslado/inactividad/asignación solapada no validados de extremo a extremo. |
| META-10 | BLOCKED | No hay período salarial de desarrollo disponible; no se aprueba ni concilia concepto. |
| META-11 | NOT RUN | Pago concurrente/repetido y reversa posterior no repetidos en este cierre. |
| META-12 | PARCIAL | Negativos administrativos/ACL probados en SQL; falta intentar todos los RPC financieros desde ambos perfiles HTTP. |

## Integración (G4)

| Criterio | Estado | Resultado |
|---|---|---|
| Build | PASS | `npm run build` completado; warning de tamaño de bundle. |
| Pruebas frontend dirigidas | PASS | `admin-route-guard` y pantalla mensual: 2 archivos / 8 tests. |
| SQL focalizado | PASS | Migración de catálogos, contrato idempotente, reparto de centavos y recorrido SafetyPay registrados en resultados JSON. |
| DOM multirol completo | PARCIAL | ATC propio y ruta 403 vistos; no se hizo pago UI ni decisión administrativa de premio. |
| Regresión completa de Compensaciones | NOT RUN | Pendiente. |
| Comprobante salarial sintético reconciliado | BLOCKED | No hay período disponible, por tanto no se creó uno ni se generó comprobante. |
| Integridad/limpieza | PARCIAL | Fixtures de prueba revertidos; no se completó inventario global de QA de las suites no ejecutadas. |
| Despliegue productivo | FUERA DE ALCANCE | Ningún cambio se aplicó a producción. |
