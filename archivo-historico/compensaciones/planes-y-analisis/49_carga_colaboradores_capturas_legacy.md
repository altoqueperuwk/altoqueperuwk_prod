# Preparación de fichas a partir de capturas legacy

Fecha: 7 de octubre de 2026. Destino solicitado: desarrollo, `/compensaciones/colaboradores`. No ejecutar en producción. La extracción no equivale a una carga terminada.

## Datos extraídos y cruce con usuarios

La identidad del sistema y la sede proceden de la tabla enviada por el usuario. DNI, cargo legacy e importes proceden de las seis capturas. No se copian contraseñas a este documento ni se modifican identidades de autenticación.

| Usuario ID | Persona | DNI mostrado | Sede destino | Cargo legacy | Sueldo S/ | Tardanza S/min | Puntualidad S/ |
| --- | --- | --- | --- | --- | ---: | ---: | ---: |
| 12 | Franco Edwin San Miguel Ayudante | 75348462 | Lince | Encargado de Pagos | 2000 | 1.00 | 75 |
| 11 | Junior Eugenio Pingo Ipanaque | 72508116 | Lince | Subjefe de Pagos | 2500 | 1.00 | 100 |
| 8 | Laura Estrella Ccoyllo Cupi | 73774814 | Lince | Encargado de Pagos | 2000 | 1.00 | 100 |
| 10 | Matias Josue Crisanto Segovia | 72221020 | Lince | Jefe de Pagos | 3000 | 1.50 | 150 |
| 9 | Andrea Celeste Huaman Salgado | 74207015 | Lince | Encargado de Pagos | 2000 | 1.00 | 150 |
| 15 | Danna Belen Barazorda Segovia | 60698987 | Lince | Jefe de Sede | 1700 | 0.70 | 70 |
| 13 | Luz Mery Vasquez Cabanillas | 75615541 | Sur | Jefe de Sede | 1700 | 0.70 | 70 |
| 24 | Ivonne María Ruiz Angeles | 359435 — incompleto para DNI | Lince | Personal Registro | 1250 | 0.50 | 50 |
| 30 | Nicolle Constancio Manco | 60895202 | Sur | Personal Registro | 625 | 0.50 | 25 |

Andrea aparece «Sin sede» en legacy; se utilizará Lince por la tabla explícita del usuario, no se alterará `tb_usuario.id_sucursal`. Laura y Andrea aparecen sin usuario conectado en legacy; los vínculos de destino serán los IDs proporcionados por el usuario.

## Jornada y cuentas

Ocho personas aparecen con «Tiempo completo». El texto «9:00 a 1:00» está bajo «Modalidad part time» y **no demuestra una salida a las 13:00 para tiempo completo**. El catálogo local dispone de jornada general lunes–sábado 09:00–18:00; su uso sería una inferencia para pruebas, no una extracción del horario completo de legacy.

Nicolle aparece como part time «2:00 a 6:00»; existe un horario local temporal lunes–sábado 14:00–18:00. La coincidencia de horas no prueba los días laborables ni el carácter temporal del contrato.

Las capturas incluyen ocho cuentas entre siete personas. Mantener números como texto para conservar ceros iniciales. No se conoce el tipo AHORROS/CORRIENTE ni cuál de las dos cuentas de Junior es principal; no inventar esos atributos ni CCI. Referencias enmascaradas para evitar duplicar números bancarios completos en documentación:

| Persona | Banco | Últimos 4 dígitos |
| --- | --- | --- |
| Franco | BCP | 6002 |
| Junior | Interbank | 7826 |
| Junior | BCP | 6007 |
| Laura | BCP | 6069 |
| Danna | BCP | 1076 |
| Luz | Interbank | 7848 |
| Ivonne | BBVA | 4953 |
| Nicolle | BCP | 1004 |

Junior tiene dos cuentas; Andrea y Matias no muestran cuentas.

Los indicadores verdes de Danna (S/ 100 = 2 × 50) y Luz (S/ 120 = 4 × 30) son resultados mensuales por personal puntual. No deben sumarse al sueldo base ni convertirse en bonos fijos del colaborador.

## Equivalencias candidatas de cargo, no aplicadas

| Cargo legacy | Cargo disponible en desarrollo | Estado |
| --- | --- | --- |
| Personal Registro | Atencion al Cliente | Equivalencia funcional propuesta |
| Jefe de Sede | Jefe de Tienda | Equivalencia funcional propuesta |
| Jefe de Pagos | Jefe Superior de Pagos | Equivalencia funcional propuesta |
| Subjefe de Pagos | Operador de Alta Demanda | Candidato por cartera BCP y sueldo; no es una equivalencia exacta de cargo |
| Encargado de Pagos | Encargado de Cartera Media | Candidato; no inferir solo por banco las funciones de asistencia virtual |

No renombrar ni crear cargos automáticamente: cada cargo selecciona reglas de comisiones/bonos, no solo un título visual.

## Comprobación de desarrollo y bloqueo de carga

Consulta de solo lectura: no había fichas en `tb_compensacion_colaborador`; el plan general tenía una única versión BORRADOR y ninguna fila en `tb_compensacion_configuracion_efectiva`. La página Configuración muestra valores semilla, pero eso no implica que sean efectivos para calcular.

El guardado público `f_post_compensacion_configuracion_guardar` fija la vigencia en mañana (fecha Lima + 1). El formulario permite guardar solo si hay cambios; no se debe cambiar arbitrariamente una tarifa para habilitar el botón. El guardado individual de fichas exige reglas efectivas para sus montos. Por tanto, registrar hoy las fichas completas requiere resolver la inicialización de configuración, no eludir las validaciones ni publicar un borrador por SQL directo.

Fecha de ingreso no proporcionada. No se utilizará una fecha histórica inventada. Antes de una carga completa hay que decidir entre una inicialización válida para hoy o un escenario de pruebas con fecha posterior y configuración vigente.

Se solicitó el DNI completo de Ivonne al usuario. No anteponer ceros sin confirmación ni cambiar el tipo de documento para sortear la validación.

## Estado inicial, antes de continuar

Extracción y cruce preparados. DOM de desarrollo inspeccionado. **No se guardaron colaboradores, cuentas ni configuración en este bloque**. No se accedió al legacy ni se modificó producción. Pendiente resolver inicialización/fecha y datos incompletos antes de la carga integral.

## Continuación ejecutada: carga DOM en desarrollo

El usuario pidió continuar inmediatamente en desarrollo. Se corrigió la vigencia de configuración y horarios para comenzar **hoy, fecha Lima**, conservando autorización administrativa, snapshots y bloqueo de períodos APROBADO/CERRADO. No se quitaron permisos ni se modificó autenticación.

Se guardó desde Configuración la matriz existente, sin alterar artificialmente una tarifa: vigencia 7/10/2026. Después se crearon por los formularios **8 colaboradores**, con sus usuarios, sedes e importes personales de la tabla superior: todos excepto Ivonne. El DOM posterior confirma los ocho sueldos, penalidades y bonos y sus vínculos de usuario. No son montos liquidados.

Se registraron **7 cuentas entre 6 colaboradores**: Franco (1), Junior (2), Laura (1), Danna (1), Luz (1), Nicolle (1). Andrea y Matias permanecen sin cuentas, como en las capturas. Los números se muestran enmascarados. Ivonne sigue sin ficha ni cuenta: `359435` no es un DNI completo y no se inventaron sus dígitos.

### Valores de prueba inferidos, no datos legacy confirmados

- Se utilizaron las equivalencias candidatas de cargo de este documento; no se renombraron cargos. Junior quedó como Operador de Alta Demanda y Andrea como Encargado de Cartera Media. Estas equivalencias pueden afectar otras reglas y requieren validación antes de una migración real.
- Fecha de ingreso: 7/10/2026, predeterminado del formulario para estas pruebas, **no fecha laboral histórica**.
- Jornada general local lunes–sábado 09:00–18:00, salvo Nicolle con horario local part-time temporal 14:00–18:00. Días, refrigerio, tolerancia y carácter temporal son configuración local, no extraídos de las capturas.
- Cuentas: valores predeterminados AHORROS/PEN para pruebas; primera cuenta principal. Junior: Interbank principal y BCP secundaria. Tipo, moneda y prioridad no estaban confirmados por las imágenes. No se inventó CCI.
- Los bonos por cuadre visibles proceden del catálogo local; no prueban paridad con legacy. Los bonos variables por personal puntual de Danna/Luz no se sumaron al sueldo.

### Correcciones y verificación

- `f_post_compensacion_configuracion_guardar`: vigencia hoy e inicialización desde UI sin modificar importes.
- `f_patch_tb_compensacion_jornada`: snapshot vigente hoy, manteniendo controles de períodos cerrados/aprobados.
- El formulario muestra el mensaje de error del servidor cuando Supabase devuelve un objeto, no solo instancias de Error.
- Guardar una cuenta refresca también el listado/ficha padre para evitar contadores y tarjetas desactualizados.
- 21 pruebas frontend dirigidas aprobadas (configuración, formulario de colaborador y página); TypeScript sin errores. No se ejecutó build.
- 8 comprobaciones backend aprobadas: inicialización sin cambios, repetición idempotente, reglas y horarios efectivos hoy, cambios y bloqueo de períodos aprobados/cerrados. Fixtures revertidos; solo las dos definiciones se aplicaron a desarrollo. Respaldo de definiciones/ACL y resultado: `ejecuciones/CONFIGURACION-HOY-2026-10-08T04-31-07-192Z/resultado.json` (hora UTC; día 7 en Lima).

Las fichas, cuentas y configuración guardadas por DOM **sí permanecen en desarrollo** para las pruebas del usuario. No se modificó producción, no se generaron pagos, ni se certifica conciliación o cierre de un mes real.

Evidencia visual: `capturas/carga-colaboradores-2026-10-07/colaboradores.jpg`.
