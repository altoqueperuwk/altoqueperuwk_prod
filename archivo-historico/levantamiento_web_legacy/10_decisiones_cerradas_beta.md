# Decisiones cerradas para la beta de Compensaciones

Fecha de cierre documental: 2026-09-30  
Estado: **APROBADO PARA IMPLEMENTACIÓN BETA POR INFERENCIA**

## 1. Alcance del cierre

Este documento elimina las preguntas funcionales previas a la construcción. Las decisiones se toman con base en:

1. Aclaraciones directas ya entregadas por el cliente.
2. `ESQUEMA_9.md`.
3. Comportamiento observable de la web productiva.
4. Inferencias conservadoras, reversibles y auditables.

No quedan preguntas obligatorias para comenzar o terminar la beta. Las diferencias que el cliente encuentre durante las pruebas iniciales se tratarán como ajustes de configuración o solicitudes de refactorización, no como bloqueos actuales.

## 2. Principios obligatorios

- La experiencia visual debe resultar familiar para quien usa producción.
- Ninguna regla nueva modifica periodos cerrados.
- Toda línea monetaria conserva concepto, fuente, regla, periodo y usuario responsable.
- Las reglas incompletas se resuelven con ajustes manuales auditables, no con cálculos ocultos.
- Ninguna persona aprueba su propia evidencia o incidencia.
- Las acciones destructivas se reemplazan por anulación o regeneración con historial.
- Durante la beta, marcar un pago no ejecuta transferencias bancarias reales.
- La zona horaria funcional es `America/Lima`.

## 3. Jornadas y asistencia

### 3.1 Jornadas iniciales

| Jornada | Días | Inicio | Fin | Horas computables | Marcación |
|---|---|---:|---:|---:|---|
| General | Lunes a sábado | 09:00 | 18:00 | 8 horas | Sí |
| Part-time mañana | Lunes a sábado | 08:00 | 12:00 | 4 horas | Sí |
| Part-time tarde | Lunes a sábado | 14:00 | 18:00 | 4 horas | Sí |
| Virtual Pagos | Según calendario asignado; descanso jueves por defecto | Flexible | Flexible | Por cumplimiento | No |

El refrigerio estándar es de una hora en la jornada general. Los turnos part-time se consideran bloques de cuatro horas computables y no reciben una segunda deducción de refrigerio. La definición queda parametrizada por jornada para permitir cambios posteriores sin refactorizar.

### 3.2 Tolerancia y tardanza

- Tolerancia: 5 minutos.
- Hasta `09:05:00` se considera entrada a tiempo.
- Desde `09:05:01` se activa la tardanza.
- Una vez superada la tolerancia, se contabilizan todos los minutos desde la hora programada, replicando el comportamiento visible del legacy: una entrada 09:09 representa 9 minutos de tardanza.
- El importe por minuto depende del cargo vigente ese día.
- El personal virtual no genera tardanza por marcación.

### 3.3 Días y sueldo devengado

- El sueldo mensual se divide entre los días laborables programados del mes según calendario y jornada.
- Se consideran laborables de lunes a sábado, excluyendo descansos configurados y feriados del calendario.
- Un día completo o justificado suma como día pagable.
- Una falta no justificada descuenta el valor diario.
- Una marcación incompleta genera incidencia; no se descuenta definitivamente hasta resolverla.
- Los cambios de sueldo, cargo, sede o jornada dividen el mes en tramos por vigencia.

### 3.4 Horas extra y salida anticipada

- Solo se consideran minutos posteriores al fin programado; una llegada anticipada no genera horas extra por sí sola.
- Valor hora ordinaria: sueldo mensual / días laborables programados / horas diarias computables.
- Primeras dos horas extra del día: valor hora con 25% adicional.
- Horas extra posteriores: valor hora con 35% adicional.
- El resultado debe aprobarse antes de pasar de liquidación calculada a aprobada.
- La salida anticipada genera incidencia de asistencia. En beta no produce penalidad adicional automática; puede reducir tiempo/día pagable cuando sea aprobada como no justificada.

## 4. Perfiles económicos iniciales

| Perfil/cargo | Sueldo base | Tardanza por minuto | Bono puntualidad | Bono cuadre | Cierre incompleto | Retraso vouchers |
|---|---:|---:|---:|---:|---:|---:|
| Atención al cliente / Personal Registro | S/1,250 | S/0.50 | S/50 | No aplica | No aplica | No aplica |
| Jefe de Sede | S/1,500 | S/0.70 | S/70 | No aplica | No aplica | No aplica |
| Facturación | S/1,500 | S/0.70 | S/50 | No aplica | No aplica | No aplica |
| Marketing | S/1,500 | S/0.00 | S/50 | No aplica | No aplica | No aplica |
| Jefe de Pagos | S/3,000 | S/1.50 | S/150 | S/100 | S/150 | S/50 |
| Operador de alta demanda / Subjefe de Pagos | S/2,500 | S/1.00 | S/100 | S/75 | S/100 | S/35 |
| Encargado de Pagos | S/2,000 | S/1.00 | S/75 | S/50 | S/75 | S/25 |
| Asistente virtual de Pagos | S/500 | No aplica | No aplica | S/50 | S/75 | S/25 |

La corrección de S/2,500 para Operador de alta demanda prevalece sobre el valor S/250 escrito en ESQUEMA 9. Los valores se crean como versión inicial y pueden cambiar por periodo desde Configuración.

## 5. Reglas de puntualidad y disciplina

- El bono de puntualidad se obtiene si el colaborador elegible termina el mes sin tardanzas activadas y sin incidencias aprobadas de uniforme o indisciplina.
- La primera tardanza posterior a tolerancia hace perder el bono mensual y además aplica la penalidad por minuto.
- Una falta de uniforme o indisciplina aprobada también hace perder el bono; luego aplica la penalidad individual por cada incidencia según el cargo/área.
- No se descuenta dos veces la misma penalidad. La pérdida del bono y la penalidad por evento son conceptos distintos y deben mostrarse por separado.
- El asistente virtual no marca y no recibe bono de puntualidad.

## 6. Bonos y comisiones de Atención al cliente

### 6.1 Registro nuevo y efectivización

- Importe: S/0.70.
- Cliente nuevo: primera alta del DNI/cliente en el sistema.
- Debe existir operación efectivizada dentro de las siguientes 168 horas.
- Se atribuye al colaborador que registró inicialmente al cliente.
- Se paga una sola vez por cliente nuevo bajo esta regla.

### 6.2 Calificación presencial

- Importe: S/2.00.
- Requiere 4 o 5 estrellas.
- Debe estar vinculada a asesor, cliente e interacción.
- La atención debe ser presencial.
- La operación asociada debe pertenecer a comisión general de 1%/2% o pago de deuda.
- Tasas preferenciales y comunidades quedan excluidas.

### 6.3 Llamada

- Importe: S/0.20 por llamada aprobada.
- Mientras no exista integración con Pancake, la llamada se registra manualmente y requiere aprobación de una persona distinta al registrador.

### 6.4 Tarjeta de tercero

- Importe: S/10.00 por detección aprobada.
- Evidencia mínima: cliente/DNI, fecha, detector, últimos cuatro dígitos o referencia equivalente y notas.

### 6.5 Referido

- Comisión: 0.40% del monto de la primera operación efectivizada bajo tasa general de 1%.
- Beneficiario: primer colaborador que registró el referido antes de la efectivización.
- No aplica a pagos de tarjeta, tarjetas comerciales ni operaciones con otra comisión distinta de la elegible.

### 6.6 Meta compartida de sede

- Se activa al alcanzar al menos 80% de la meta monetaria mensual configurada para la sede.
- Bolsa: S/300.
- Se reparte en partes iguales entre asesores presenciales activos de la sede con al menos 15 días pagables y sin sanción de tolerancia cero.
- La población y la meta se congelan al calcular/cerrar el periodo.

### 6.7 Colaborador del mes

Se crean dos bonos acumulables de S/100:

1. Mayor número de atenciones efectivizadas.
2. Mayor cantidad de calificaciones elegibles; la atención presencial se utiliza como segundo criterio.

Desempate:

1. Menor número/porcentaje de incidencias aprobadas.
2. Si continúa el empate, el bono se divide equitativamente.

La beta genera una propuesta; Administración confirma al ganador antes de aplicarla.

### 6.8 Innovación

- Importe inicial: S/50.
- Registro manual con descripción, evidencia, resultado esperado y aprobación de Administración/Gerencia.
- Aplica una vez por propuesta aprobada e implementada.

## 7. Jefaturas de sede

- Bono por meta SafetyPay al 100%: S/200.
- Requiere alcanzar 100% de la meta mensual y cumplir el candado de calidad.
- Norte/Sur: 240 mensajes y 120 respuestas diarias por asesor, tolerancia ±5.
- Lince: 110 mensajes y 55 respuestas diarias por asesor, tolerancia ±5.
- Si no hay integración con Pancake, el cumplimiento se carga como evidencia mensual y requiere aprobación administrativa.
- Atención/registro presencial aprobado: S/0.30.
- Registro nuevo y efectivización: S/0.30.
- Llamada aprobada: S/0.20.
- Calificación presencial elegible: S/2.00.
- Referido: 0.40% bajo la regla general.
- TikTok Live efectivizado dentro de siete días: S/0.30.
- Auditoría activa/caza-error aprobada: S/1.00 por evento detectado antes de escalar.
- Bono liderazgo: S/30 por subordinado que obtiene bono de puntualidad.
- Innovación operativa: S/50 manual y aprobada.
- Error de supervisión u omisión de abandono: S/2 por evento aprobado.
- Uniforme: S/20 por día aprobado.
- Indisciplina: S/15 por incidencia aprobada.

## 8. Facturación

- Detección de error de pago: S/20 por evento aprobado.
- Operación extra recuperada: S/0.20.
- Innovación: S/50 manual y aprobada.
- Referido: 0.40% bajo la regla general.
- Error con solución omitido por Facturación: descuento S/100.
- Error crítico sin solución omitido: descuento S/200.
- Uniforme: S/10 por día aprobado.
- Indisciplina: S/15 por incidencia aprobada.

## 9. Área de Pagos

### 9.1 Bonos y comisiones comunes

- Reporte de abandono comercial aprobado: S/1.00 para quien detecta.
- Detección/corrección de dato manual o código: S/1.00.
- Innovación: S/50 manual y aprobada.
- Atención presencial aprobada: S/0.30.
- Referido: 0.40% bajo la regla general.
- TikTok Live dentro de siete días: S/1.00.
- Auditoría de registro/efectivización: S/0.30.
- Registro nuevo y efectivización originado por Pagos: S/0.70.

### 9.2 Asignación de cartera

- Jefe de Pagos: BBVA/SafetyPay como cartera principal y soporte multibanco.
- Operador de alta demanda/Subjefe: BCP como cartera principal y soporte multibanco.
- Encargados: cartera media multibanco asignable por vigencia.
- Asistente virtual: cuentas complementarias/baja demanda y soporte digital.
- La asignación de cartera se registra por colaborador con fecha de inicio/fin; no cambia el cargo ni el sueldo automáticamente.

### 9.3 Error crítico de pago

- Deuda: 100% de la pérdida financiera atribuible y aprobada.
- Descuento mínimo cuando exista pérdida: S/40.
- El sistema crea un saldo por recuperar y un plan de cuotas.
- Administración define el importe de cada cuota antes de aprobar el plan; el saldo remanente pasa a los meses siguientes.
- Una cuota aplicada no elimina la deuda original y cada movimiento queda auditado.

### 9.4 Descuadre y controles diarios

- Descuadre no justificado: S/5 por evento.
- Cierre diario incompleto y retraso de vouchers usan los valores por perfil de la tabla económica.
- Cuadre perfecto utiliza el bono por cargo.
- Cada evento referencia fecha, cartera/banco, responsable, monto/diferencia, evidencia y aprobador.

### 9.5 Error en cuadro de comisiones

- 1 error aprobado en el periodo: descuento del 30% de las comisiones del colaborador.
- 2 errores: 60%.
- 3 o más: 90%.
- La base es exclusivamente la comisión del periodo; nunca el sueldo base.
- Los errores deben pertenecer al mismo cierre mensual y quedar individualmente auditados.

## 10. Marketing

- Sueldo y puntualidad según perfil económico.
- Video viral: S/50 cuando alcanza al menos 10,000 reproducciones, 500 reacciones y 5 comentarios reales dentro del periodo de evaluación.
- Innovación/campaña: S/50 manual y aprobada.
- Recuperación: S/5 por cliente con al menos 60 días sin operación que vuelve a efectivizar por campaña atribuida.
- Co-fiscalización/alerta temprana: S/0.50 por evento aprobado; genera la incidencia correspondiente para el responsable.
- Referido: 0.40% bajo la regla general.
- TikTok Live: S/1.00 si registra y efectiviza dentro de siete días.
- Uniforme: S/10 por día aprobado.
- Indisciplina: S/15 por incidencia aprobada.

## 11. Cruce de incidencias y antifraude

### 11.1 Cruce reportante/infractor

- Una evidencia puede generar un bono al detector y una penalidad al responsable.
- Ambos movimientos comparten el mismo identificador de incidencia.
- El reportante no puede aprobar el evento.
- No se puede generar dos veces el mismo bono/penalidad por la misma evidencia.

### 11.2 Tolerancia cero digital

- Aplica a autocalificación, usuarios falsos, vouchers alterados o reportes falsificados.
- Efecto aprobado: anulación del 100% de las comisiones del mes; no afecta el sueldo base.
- Estado inicial: investigación.
- Administración/Gerencia resuelve con evidencia.
- Se admite descargo dentro de 48 horas desde la notificación.
- Si el mes ya fue cerrado, se requiere reapertura autorizada o ajuste compensatorio trazable.

## 12. Evidencias manuales y sistemas externos

Hasta disponer de integraciones automáticas:

| Fuente | Tratamiento beta |
|---|---|
| Huellero | Importación Excel con validación y resumen de errores. |
| Pancake | Carga manual/importación de reporte; guardar referencia y responsable. |
| Encuestas | Registro/importación vinculada a cliente y asesor. |
| SafetyPay/banco | Importación Excel para conciliación. |
| Cámaras/uniforme | Incidencia manual con archivo o referencia protegida. |
| TikTok/Meta | Evidencia manual de métricas y enlace/publicación. |
| Comprobante de pago | Archivo/referencia al marcar pagado; opcional en beta, obligatorio antes de producción real. |

La falta de integración no impide calcular la beta: convierte el evento en evidencia manual pendiente de aprobación.

## 13. Aprobaciones y permisos

| Actor | Alcance beta |
|---|---|
| Colaborador | Consulta propia y registra evidencias permitidas. |
| Jefe de sede | Consulta su sede y revisa evidencias de subordinados. |
| Pagos/Facturación | Registra auditorías e incidencias operativas de su área. |
| Administración | Configura reglas, aprueba excepciones, liquidaciones, pagos simulados y cierres. |

Reglas:

- Nadie aprueba su propio registro.
- Si el jefe es el involucrado, resuelve Administración.
- Fraude, error crítico, descuentos porcentuales, reapertura y cierre requieren Administración.
- Para la beta, Administración actúa como aprobador final único del cierre. La estructura queda preparada para agregar doble aprobación sin cambiar el modelo.

## 14. Ciclo mensual definitivo

```text
Periodo abierto
  → importar asistencia
  → registrar/importar evidencias
  → resolver incidencias
  → calcular liquidaciones
  → revisar ajustes y cuotas
  → aprobar liquidaciones
  → marcar sueldo/comisiones pagados en simulación
  → validar checklist
  → cerrar y congelar periodo
  → emitir reportes
```

Estados de liquidación:

```text
BORRADOR → CALCULADA → OBSERVADA → APROBADA → PAGADA → CERRADA
```

- Recalcular reemplaza únicamente un borrador/calculada no aprobada.
- Una liquidación aprobada se corrige mediante ajuste o retorno controlado a observada.
- Un periodo cerrado no se recalcula con reglas nuevas.
- La reapertura exige motivo, usuario, fecha y snapshot anterior; todos los cambios quedan en auditoría.

## 15. Configuración y vigencia

- Cada parámetro tiene fecha/periodo de inicio y fin opcional.
- Una nueva versión no actualiza liquidaciones cerradas.
- Las metas SafetyPay se configuran por sede y mes.
- Si no existe meta para un mes, se copia la última vigente como borrador y Administración debe publicarla antes del cálculo final.
- Los conceptos sin monto confirmado se mantienen inactivos, salvo que tengan una regla manual explícita en este documento.
- Los valores observados en capturas no se copian como datos personales; solo se usan para recrear estructura y comportamiento.

## 16. Decisiones de interfaz

- El menú será el nuevo menú de Compensaciones, con distribución interna equivalente al legacy.
- Configuración seguirá siendo una página vertical agrupada y simple.
- Las opciones avanzadas estarán plegadas y precargadas.
- Se mantendrán tarjetas KPI, filtros superiores, tablas densas, badges de estado y modales amplios.
- Las acciones de alto impacto tendrán confirmación y descripción del efecto.
- Los conceptos manuales se mostrarán en el mismo detalle de sueldo, diferenciados por origen.

## 17. Regla universal para casos no enumerados

Si durante la implementación aparece un caso que no está nombrado literalmente en este levantamiento, se resolverá sin abrir una consulta previa al cliente:

1. Se clasificará como evidencia, incidencia o ajuste manual según produzca bono, descuento o solo trazabilidad.
2. No generará un movimiento monetario automático sin importe y base definidos.
3. Cuando tenga efecto económico, se registrará como propuesta manual y requerirá aprobación de Administración.
4. Nadie podrá registrar y aprobar el mismo evento.
5. En un periodo abierto se aplicará a la liquidación vigente; en un periodo cerrado se procesará mediante reapertura autorizada o ajuste compensatorio del periodo siguiente.
6. Se conservarán motivo, fuente, evidencia, regla aplicada, autor, aprobador, fechas y relación con la liquidación.
7. La interfaz reutilizará el patrón legacy más cercano —tarjeta, formulario, bandeja, tabla y modal— dentro del módulo nuevo correspondiente.

Esta regla evita bloquear la beta y, al mismo tiempo, impide crear pagos o descuentos ocultos.

## 18. Cierre de dudas

No existe ninguna consulta funcional bloqueante antes de la beta. A partir de este documento:

- Toda ausencia del legacy se implementa según estas reglas inferidas.
- Toda diferencia posterior indicada por el cliente se registra como resultado de pruebas.
- Retirar una regla, cambiar un monto o modificar una fórmula será una nueva versión de configuración o un refactor controlado.
- La construcción puede continuar hasta completar el recorrido integral de pruebas sin una nueva ronda previa de preguntas.
