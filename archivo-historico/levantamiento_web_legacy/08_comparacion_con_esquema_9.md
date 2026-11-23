# Comparación funcional: producción frente a ESQUEMA 9

Fecha del análisis: 2026-09-30  
Fuente funcional: [`archivo-historico/implementacion_esquema/ESQUEMA_9.md`](../archivo-historico/implementacion_esquema/ESQUEMA_9.md)  
Fuente visual: capturas y DOM documentados en este directorio.

## 1. Propósito y criterio de lectura

Este documento identifica qué capacidades del esquema están visibles en la web de producción y qué falta representar. No demuestra qué existe internamente en su código o base de datos, porque solo se observó la interfaz en modo de lectura.

Estados usados:

| Estado | Interpretación |
|---|---|
| **Visible** | Existe una pantalla o control específico que representa la capacidad. |
| **Parcial** | La web muestra una parte del concepto, pero faltan condiciones, evidencia, aprobación o desglose. |
| **No observado** | No se encontró un control, bandeja, concepto o reporte identificable en las pantallas revisadas. |
| **Inferido para beta** | La producción o el esquema eran ambiguos y la decisión quedó cerrada en `10_decisiones_cerradas_beta.md`. |

“No observado” no equivale a “no existe en el backend”; significa que el usuario de la web no puede verlo o administrarlo de forma explícita en el alcance inspeccionado.

Las columnas “Brecha concreta”, “Diferencia” o “Falta” describen trabajo que debe incorporar la nueva solución; **no representan consultas pendientes al cliente**. Su comportamiento de beta se rige por [Decisiones cerradas para la beta](10_decisiones_cerradas_beta.md).

### Jerarquía de fuentes usada

1. Las respuestas directas posteriores del cliente corrigen el documento cuando hay contradicción.
2. `ESQUEMA_9.md` define conceptos, montos y condiciones de referencia.
3. La web productiva demuestra la experiencia actual y el resultado visible, pero no reemplaza la regla escrita.
4. Las inferencias cerradas en `10_decisiones_cerradas_beta.md` son decisiones vinculantes para la beta, aunque no hayan sido visibles en producción.

Aclaraciones del cliente que prevalecen sobre el texto original:

- Operador de alta demanda: sueldo correcto **S/2,500**, no S/250.
- Horario general: lunes a sábado, de 9:00 a. m. a 6:00 p. m.; tolerancia de 5 minutos y una hora de refrigerio.
- Turnos part-time informados: 8:00 a. m.–12:00 p. m. y 2:00 p. m.–6:00 p. m., también de lunes a sábado.
- El personal virtual no marca asistencia y no tiene bono de puntualidad.
- Las reglas consultadas se encuentran vigentes.
- En error crítico de pago se recupera el 100% del monto perdido y el descuento puede distribuirse en varios meses.

## 2. Resumen ejecutivo de cobertura

La producción cubre bien la estructura básica del ciclo mensual:

```text
Colaborador y cargo
  → asistencia importada y correcciones
  → operaciones/evidencias aprobables
  → sueldo + comisiones + descuentos
  → marcado de pagos
  → cierre mensual
  → archivo/reporte/auditoría
```

También tiene parámetros directos para algunos conceptos: registro válido, llamada, calificación, tarjeta errónea, puntualidad/tardanza por cargo, meta SafetyPay, bolsa compartida y catálogo corto de penalidades.

La principal brecha es que `ESQUEMA_9.md` ya no describe solo montos: define condiciones, excepciones, fuentes de evidencia, premios por ranking, penalidades porcentuales y reglas por área. La web observada concentra casi toda la administración en importes simples. No presenta una matriz de reglas con vigencia, fórmula, condición, evidencia requerida, aprobador, incompatibilidades y población elegible.

## 3. Capacidades transversales

| Capacidad del esquema | Evidencia en producción | Estado | Brecha concreta |
|---|---|---|---|
| Sueldo base por cargo | Administración: Valores por cargo; Colaboradores permite sueldo individual | Visible | No se ve vigencia ni historial del valor por cargo en la misma pantalla. |
| Excepción individual al sueldo del cargo | Nota “no pisa sueldos personalizados” y edición de colaborador | Visible | No se muestra desde cuándo aplica ni quién autorizó la excepción. |
| Bono de puntualidad por cargo | Valores por cargo, ficha de colaborador y detalle de sueldo | Visible | La pérdida por uniforme/indisciplina no aparece como condición configurable del bono. |
| Penalidad de tardanza por minuto | Valores por cargo, Asistencia y detalle de sueldo | Visible | La fórmula exacta al exceder 5 minutos y sus casos límite no son explicados en UI. |
| Jornada completa/part-time | Edición de colaborador y horarios visibles | Parcial | Solo se observaron modalidades fijas; no hay calendario por persona, turno por día, descanso semanal o vigencia de horario. |
| Trabajo remoto sin marcación | La ficha tiene jornada/modalidad, pero no se observó política “no marca” | Parcial | Falta distinguir presencial, remoto y exclusión del huellero/tardanza. |
| Bono/comisión manual | Detalle de sueldo ofrece Editar bonos y las fichas muestran variables | Parcial | No se observó catálogo, motivo obligatorio, evidencia, aprobador, vigencia o historial antes/después. |
| Penalidad manual | Reportes de penalidad y Auditoría de pagos | Parcial | Cubren categorías concretas, no todas las penalidades laborales/financieras del esquema. |
| Aprobación de evidencias | Calificaciones, llamadas, tarjetas erróneas, penalidades y auditoría | Visible | Cada módulo tiene su propia aprobación; no existe una bandeja consolidada del ciclo de compensación. |
| Cálculo detallado por colaborador | Modal Ver detalle de Sueldos | Visible | No expone identificador/regla aplicada ni versión del parámetro para cada línea. |
| Pago separado de sueldo y comisiones | Modal de sueldo y Cierre mensual | Visible | No se observó orden de pago, comprobante, fecha valor ni conciliación bancaria. |
| Congelamiento mensual | Cierre mensual e historial de cierres | Visible | La beta conservará snapshot, motivo de reapertura, auditoría y aprobación final de Administración. |
| Reporte PDF | Cierre mensual y Reportes | Visible | La beta incluirá conceptos, totales y periodo; el detalle técnico conservará la versión de reglas aplicada. |
| Auditoría de cambios | Historial de cambios | Visible | La tabla es legible, pero no muestra un diff estructurado de valor anterior/nuevo ni motivo obligatorio. |
| Vigencia/versionado de reglas | Los meses cerrados se describen como congelados | Parcial | Administración edita valores actuales sin una interfaz visible de versiones `desde/hasta`. |
| Permisos por rol y sede | Menú y sesión muestran rol/sede; algunas pantallas dicen ser administrativas | Parcial | No se observó matriz de permisos ni simulación de visibilidad para asesor, jefe, Pagos y Gerencia. |
| Apelación/descargo | No se encontró bandeja o estado de apelación | No observado | Falta solicitud, evidencia, plazo, resolución, responsable y efecto sobre el cierre. |
| Prevención de autoaprobación | No demostrable con capturas | Inferido para beta | Nadie aprobará su propio evento; Administración resolverá casos del jefe y excepciones. |

## 4. Atención al cliente

| Concepto de ESQUEMA 9 | Producción observada | Estado | Diferencia que resolverá la beta |
|---|---|---|---|
| Sueldo base del área | Cargo Personal Registro con sueldo de referencia y sueldo individual | Visible | Para la beta, Personal Registro equivale al perfil económico de Atención al cliente. |
| Puntualidad y disciplina | Bono de puntualidad + tardanza desde Asistencia | Parcial | No existe una incidencia disciplinaria/uniforme que anule automáticamente el bono mensual. |
| Colaborador del mes por atenciones efectivas | Dashboard/Reportes muestran ranking/productividad | Parcial | No se observó selección formal del ganador, desempate, aprobación ni generación del bono. |
| Colaborador del mes por calificaciones/presencial | Ranking de calificaciones y métricas de modalidad | Parcial | No existe regla visible que combine ambas métricas, resuelva empate y emita el bono. |
| Propuesta de innovación | Edición genérica de bonos permite resolverla | Inferido para beta | Se implementará como evidencia manual aprobable por S/50. |
| Seguridad de tarjeta | Tarjetas erróneas con aprobación y bono | Visible | Se utilizará para detección de tarjeta de tercero con últimos cuatro dígitos/referencia equivalente. |
| Meta de área/bolsa compartida | SafetyPay muestra meta por sede; Administración tiene mínimo y bolsa compartida | Parcial | No se ve elegibilidad individual, reparto, exclusión por fraude/ausencia ni snapshot del equipo beneficiario. |
| Registro nuevo y efectivización | Parámetro Registro válido, Todos los Registros y reportes de efectivización | Visible/Parcial | Se ve el resultado; no se ve la trazabilidad completa que vincula alta, operación dentro de 7 días y regla pagada. |
| Atención presencial calificada | Calificaciones con reglas de validez y pago | Parcial | No se ve la restricción por tipo de comisión (1%/2% o pago de deuda) ni exclusión de tasas/comunidades. |
| Referido 0.40% | Módulo Referidos y detalle de comisiones | Visible | La pantalla menciona elegibilidad; no muestra de forma explícita la atribución al primer asesor ni el universo exacto de operaciones. |
| Llamada/contacto | Módulo Llamadas con aprobación | Visible | El origen Pancake no se ve integrado; el alta es manual por DNI/nombre. |
| TikTok Live | Todos los Registros distingue plataforma/modalidad | Parcial | No hay concepto TikTok Live identificable en configuración, aprobación o desglose de sueldo. |
| Penalidades operativas de S/2 | Catálogo de seis penalidades y flujo entre sedes | Visible/Parcial | Cinco conceptos principales están representados; faltan reglas de duplicidad, evidencia y relación automática con la interacción original. |
| Falta de uniforme | Catálogo de penalidad | Visible/Parcial | Existe el monto/categoría, pero no una incidencia diaria con evidencia ni la anulación previa del bono de puntualidad. |
| Indisciplina recurrente | No aparece en el catálogo visible | No observado | Falta tipo de incidencia, evidencia de cámara/auditoría, aprobación y descuento. |
| Tolerancia cero digital | No aparece como regla o estado | No observado | Falta evento antifraude, congelamiento del 100% de comisiones, evidencia, notificación, apelación y resolución. |

## 5. Jefaturas de tienda

| Concepto de ESQUEMA 9 | Producción observada | Estado | Brecha concreta |
|---|---|---|---|
| Sueldo, puntualidad y tardanza del jefe | Cargo Jefe de Sede en Administración | Visible | Falta vigencia/versionado del perfil económico. |
| Bono SafetyPay al 100% | Meta por sede y “Bono jefe 100%” | Parcial | No se observó el candado de calidad, cuotas diarias de mensajes/respuestas ni anulación por filtrado/descuido. |
| Innovación operativa | No existe flujo específico | No observado | Falta propuesta, evaluación, tope/acumulación y aprobación gerencial. |
| Atención/registro presencial por jefatura | Parámetro “Jefe: aprobar calificación” aporta la base | Inferido para beta | Se liquidará a S/0.30 por atención presencial registrada y aprobada. |
| Bono de liderazgo por subordinado puntual | La ficha de colaborador incluye “bono por personal puntual” | Parcial | No se ve cálculo automático por subordinado, universo a cargo, exclusiones ni detalle por beneficiario. |
| Registro nuevo y TikTok Live con tarifa de jefe | Hay parámetro de validación/registro, no concepto por plataforma/rol | Parcial | Falta regla diferenciada por cargo y origen LIVE. |
| Auditoría activa/caza-errores | Reportes de penalidad y Auditoría de pagos | Parcial | No hay evidencia clara del bono al mismo jefe que detecta y corrige antes del escalamiento. |
| Error de supervisión solidario | Penalidades entre sedes | Parcial | Falta relación automática jefe-subordinado y doble imputación por el error que pasó el filtro. |
| Queja tardía/omisión de abandono | Abandono chat está en el catálogo | Parcial | No existe la variante específica imputada a jefatura por omisión de supervisión. |
| Uniforme e indisciplina de jefatura | Solo uniforme genérico visible | Parcial | No se observan importes/reglas diferenciados por cargo ni indisciplina recurrente. |
| Error en cuadro de comisiones 30/60/90% | No aparece como regla porcentual | No observado | Falta escala, base afectada, cantidad de errores, evidencia, aprobación y aplicación sobre comisiones. |

## 6. Facturación

| Concepto de ESQUEMA 9 | Producción observada | Estado | Brecha concreta |
|---|---|---|---|
| Sueldo, puntualidad y tardanza | Cargo Facturación en Valores por cargo | Visible | No se ve asignación de jornada/regla diferenciada más allá del valor del cargo. |
| Detección de error de pago | Auditoría de pagos maneja reporte/incentivo/descuento | Parcial | La pantalla observada presenta una regla genérica distinta; no identifica el bono específico del esquema ni sus condiciones. |
| Operación extra no registrada | Todos los Registros/Historial pueden servir de evidencia | No observado como concepto | Falta detección, validación y bono por operación recuperada. |
| Innovación | No existe flujo específico | No observado | Mismo faltante transversal de propuesta y aprobación. |
| Referidos | Módulo Referidos | Parcial | Facturación será elegible bajo la misma regla de 0.40%. |
| Error con solución / sin solución | No aparecen en el catálogo visible | No observado | Faltan clasificación de severidad, monto diferenciado, evidencia y aprobación de Gerencia. |
| Uniforme e indisciplina | Uniforme genérico; indisciplina no visible | Parcial | Falta diferenciación por área y evento disciplinario auditable. |

## 7. Área de Pagos

### 7.1 Cargos y condiciones

| Concepto de ESQUEMA 9 | Producción observada | Estado | Brecha concreta |
|---|---|---|---|
| Jerarquía Jefe/Subjefe/Encargado | Valores por cargo y fichas de colaboradores | Visible | Los nombres no representan explícitamente todas las responsabilidades/bancos del esquema. |
| Sueldos, puntualidad, tardanza y cuadre por cargo | Administración contiene esos cuatro valores | Visible | No aparecen penalidad por cierre diario incompleto ni retraso de vouchers. |
| Cartera/banco asignado | Cuentas bancarias son de depósito, no una cartera operativa | No observado | Falta asignación laboral de banco/cartera con vigencia y soporte multibanco. |
| Asignación dinámica y soporte cruzado | No aparece en colaboradores | No observado | Falta calendario/turno o asignación operativa diaria. |
| Asistente virtual de Pagos | Jornada/modalidad parcial existe, pero no perfil remoto | Parcial | Falta modalidad home office, descanso semanal, exclusión de huellero/tardanza y reglas aplicables. |
| Operador de alta demanda | Se mapeará a Subjefe de Pagos | Inferido para beta | Sueldo inicial **S/2,500**; el valor S/250 queda descartado. |

### 7.2 Bonos y penalidades de Pagos

| Concepto | Producción observada | Estado | Brecha concreta |
|---|---|---|---|
| Reporte de abandono comercial | Auditoría de pagos / penalidades | Parcial | Falta vínculo al chat Pancake, ejecución correctiva y cruce automático bono-reportante/descuento-infractor. |
| Error en datos manuales/códigos | Penalidad existe; Auditoría de pagos puede canalizarlo | Parcial | Falta evidencia de corrección antes de transferir y atribución automática del bono. |
| Innovación | No existe flujo específico | No observado | Falta propuesta/aprobación. |
| Atención presencial | Métricas y calificaciones existen | Parcial | No hay concepto diferenciado para personal de Pagos. |
| Referido | Módulo Referidos | Parcial | Los perfiles de Pagos serán elegibles bajo la regla de 0.40%. |
| TikTok Live | Plataforma puede existir en registros | No observado como pago | Falta concepto, tarifa y evidencia. |
| Auditar registros/efectivización | Validación de operaciones y configuración de jefatura | Parcial | No se distingue claramente quién audita, quién originó y qué tarifa corresponde al auditor. |
| Error crítico de pago al 100% | No aparece en catálogo/reglas visibles | No observado | Falta cálculo de pérdida, mínimo, fraccionamiento del descuento en meses, aprobación y saldo pendiente. |
| Descuadre | Existe bono por cuadre, no penalidad por descuadre visible | Parcial | Falta evento, diferencia conciliada y descuento. |
| Cierre diario incompleto | No aparece | No observado | Falta control diario por cartera/banco y penalidad por cargo. |
| Retraso de vouchers | No aparece | No observado | Falta temporizador/plazo, evidencia y monto por cargo. |
| Uniforme/indisciplina específicos | Catálogo genérico parcial | Parcial | Faltan importes diferenciados para Pagos y condición de pérdida de puntualidad. |
| Error de cuadro 30/60/90% | No aparece | No observado | Mismo faltante de regla porcentual y escala. |

## 8. Diseño y Marketing

| Concepto de ESQUEMA 9 | Producción observada | Estado | Brecha concreta |
|---|---|---|---|
| Cargo y sueldo Marketing | Valores por cargo y colaboradores | Visible | La beta inicia con S/1,500 y conserva toda modificación posterior por vigencia, sin alterar periodos cerrados. |
| Puntualidad y disciplina | Valores por cargo y asistencia | Parcial | Falta pérdida por uniforme/indisciplina como regla compuesta. |
| Video viral | No aparece | No observado | Falta pieza/publicación, fecha, métricas, fuente de evidencia, corte y aprobación. |
| Innovación/campaña | No aparece | No observado | Falta flujo de propuesta y resultado. |
| Recuperación de cliente inactivo | Alertas muestra antigüedad de registros, no campaña de recuperación | No observado | Falta atribución de campaña, regla de +60 días y operación recuperada. |
| Co-fiscalización/alerta temprana | Penalidades/alertas aportan la base | Inferido para beta | Se implementará como incidencia cruzada: S/0.50 al detector y penalidad al responsable. |
| Referido | Módulo Referidos | Parcial | Marketing será elegible bajo la regla de 0.40%. |
| TikTok Live | Plataforma/registros parciales | No observado como pago | Falta conversión atribuida y comisión LIVE. |
| Uniforme e indisciplina | Uniforme genérico; indisciplina ausente | Parcial | Falta regla por área y evidencia. |

## 9. Reglas compuestas que la UI no modela completamente

Estas reglas no se resuelven con un único campo de monto:

1. **Pérdida del bono de puntualidad:** depende de tardanza, uniforme e indisciplina durante el mes.
2. **Meta compartida de sede:** depende de porcentaje, elegibilidad, asistencia mínima, modalidad, calidad y composición del equipo.
3. **Bono de jefe al 100%:** depende de meta SafetyPay, cuota diaria/candado de calidad y ausencia de filtrado/descuido.
4. **Atención presencial calificada:** combina estrellas, modalidad, tipo/tasa de operación y exclusiones comerciales.
5. **Cliente nuevo efectivizado:** vincula primer registro, DNI/cliente, operación y ventana de siete días.
6. **Premios por ranking:** requieren población, periodo, criterio, desempate y aprobación.
7. **Cruce de incidencias:** el mismo hecho produce bono para quien detecta y penalidad para el responsable, evitando autoaprobación y duplicidad.
8. **Fraude/tolerancia cero:** anula todas las comisiones del mes, pero conserva sueldo base y admite investigación/descargo.
9. **Error crítico de pago:** depende de pérdida real, mínimo aplicable y plan de descuento en varios meses.
10. **Penalidad 30/60/90%:** depende del número de errores y se aplica sobre comisiones, no sobre sueldo.

La pantalla Administración actual ofrece importes y descripciones, pero no un constructor o catálogo capaz de representar estas dependencias de forma verificable.

## 10. Datos y evidencias externas que faltan integrar

| Fuente indicada o implícita | Uso esperado | Evidencia en producción |
|---|---|---|
| Excel del huellero | Entrada/salida, tardanza, horas extra y días trabajados | Visible en Asistencia. |
| Pancake | Atenciones, chats abandonados, tiempos de respuesta, llamadas y cuotas diarias | No se observó integración explícita; la beta utilizará evidencia manual/importada con aprobación. |
| Encuesta oficial | Calificación vinculada a cliente y asesor | Calificaciones existe; origen/autenticidad no se muestra. |
| Operaciones del sistema | Registro nuevo, efectivización y plazo de siete días | Visible parcialmente en Todos los Registros/Reportes. |
| Excel/banco/SafetyPay | Auditoría de importes/códigos y descuadres | Auditoría Excel de SafetyPay visible; conciliación bancaria completa no. |
| Evidencia disciplinaria/cámaras | Uniforme e indisciplina | No se observó repositorio ni adjuntos. |
| Métricas de redes sociales | Video viral y campañas | No observado. |
| Comprobantes de pago | Acreditar pago de sueldo/comisiones | La beta permitirá adjuntar referencia/comprobante al marcado simulado; no ejecutará transferencias bancarias. |

## 11. Diferencias y contradicciones que no deben copiarse automáticamente

- `ESQUEMA_9.md` dice “Operador de alta demanda — S/250”; el cliente aclaró posteriormente que el sueldo correcto es **S/2,500**.
- El esquema no define todos los umbrales del descuento 30/60/90%; para la beta se cierra como 1 error=30%, 2=60% y 3 o más=90% sobre las comisiones del periodo.
- “Sujeto a evaluación” para el bono del asistente virtual queda cerrado como **sin bono de puntualidad ni disciplina** en la beta.
- Las metas mensuales por sede cambian por periodo. Los valores de una captura no deben convertirse en configuración permanente.
- Las capturas muestran estados y montos productivos del día; pueden diferir del esquema porque representan otra versión de reglas, excepciones individuales o datos de prueba/operación.
- El horario general y los turnos especiales fueron aclarados fuera de ESQUEMA 9. Deben modelarse como jornadas configurables, no inferirse de un sueldo o cargo.

## 12. Priorización de brechas para la migración

### Prioridad 1 — necesaria para calcular y cerrar correctamente

- Versiones/vigencias de reglas y asignaciones por persona/cargo.
- Catálogo completo de conceptos con tipo de cálculo: monto, porcentaje, por minuto, por evento o anulación total.
- Evidencia origen y trazabilidad hasta cada línea de liquidación.
- Reglas compuestas de puntualidad, meta de sede, calificación elegible y cliente nuevo efectivizado.
- Error crítico con saldo y cuotas de descuento.
- Penalidades porcentuales sobre comisiones.
- Cierre con aprobación, bloqueo, snapshot y reapertura auditada.

### Prioridad 2 — necesaria para control y justicia operativa

- Incidencias de uniforme/indisciplina.
- Cruce bono-reportante/penalidad-responsable.
- Separación de funciones y prevención de autoaprobación.
- Descargo/apelación y reversa.
- Bancos/carteras asignados, cierre diario y retraso de vouchers para Pagos.
- Población elegible y desempates de premios/rankings.

### Prioridad 3 — automatización y analítica avanzada

- Integración verificable con Pancake.
- Métricas y evidencia de Marketing/TikTok.
- Simulación del cálculo antes de publicar una versión de plan.
- Conciliación de comprobantes/órdenes de pago.
- Reportes de diferencias entre cálculo preliminar, aprobado, pagado y cerrado.

## 13. Ubicación recomendada de las brechas en el menú nuevo

| Opción de Compensaciones | Qué conservar de producción | Qué debe añadirse por ESQUEMA 9 |
|---|---|---|
| Resumen | KPI, rankings, metas por sede y accesos a pendientes | Candado de calidad, conceptos pendientes de evidencia/aprobación y alertas de reglas no calculables. |
| Colaboradores | Ficha laboral, sueldo individual, cargo, sede, jornada y cuentas | Historial de asignaciones, modalidad remota, calendario, cartera/banco operativo y vigencias. |
| Asistencia | Importación del huellero, correcciones, estados y horas extra | Calendario laboral, turnos por vigencia, exclusión de marcación remota y relación con incidencias disciplinarias. |
| Evidencias | Registros, llamadas, calificaciones, referidos, SafetyPay y tarjetas | Evidencia tipada para innovación, TikTok, marketing, Pancake, descuadres, vouchers y cierre diario. |
| Incidencias | Penalidades entre sedes y Auditoría de pagos | Uniforme, indisciplina, fraude, error crítico, escala porcentual, cruce reportante/infractor, descargo y reversa. |
| Liquidaciones | Detalle de sueldo/comisiones y cálculo diario | Regla/versionado por línea, cuotas de descuento, ajustes, trazabilidad y separación preliminar/aprobado/pagado. |
| Cierres | Bloqueos, snapshot del mes, historial y PDF | Doble aprobación, reapertura controlada, evidencias tardías y diff entre versiones del cierre. |
| Configuración | Valores generales, cargos, metas y catálogo básico | Planes versionados, condiciones guiadas, elegibilidad, incompatibilidades, aprobadores y fuentes de evidencia. |
| Reportes | Resumen financiero, productividad y exportación PDF | Conciliación por concepto, reglas aplicadas, saldos/cuotas, evidencias y diferencias entre cálculo/pago/cierre. |

Esta distribución permite conservar la navegación nueva ya definida sin reproducir cada pantalla legacy como un módulo separado.

## 14. Vacíos del propio ESQUEMA 9

Estos puntos no pueden resolverse copiando literalmente el documento a la base de datos; quedan resueltos mediante la siguiente política de beta:

| Tema | Vacío original del esquema | Decisión cerrada para beta |
|---|---|---|
| Vigencia | Desde qué fecha/periodo rige cada monto y quién publica una modificación | Versionar por periodo; nunca sobrescribir una regla usada en un mes cerrado. |
| Acumulación | Qué bonos/comisiones pueden acumularse o son excluyentes | Permitir acumulación por defecto entre conceptos diferentes; impedir duplicar el mismo concepto y hecho. Las exclusiones explícitas del documento prevalecen. |
| Prioridad de sanciones | Cómo interactúan pérdida de puntualidad, penalidad diaria y descuento adicional | Registrar la pérdida del bono y cada penalidad como conceptos separados; impedir duplicar la misma penalidad sobre un mismo hecho. |
| Redondeo | Escala decimal y momento de redondeo de porcentajes, horas extra y prorrateos | Calcular con precisión alta y redondear únicamente la línea final con regla explícita. |
| Ranking/empates | Cómo se elige ganador de colaborador del mes cuando hay empate | Menor incidencia aprobada; si persiste, dividir el bono. Generar propuesta para aprobación. |
| Meta compartida | Quién participa, días mínimos, altas/bajas a mitad de mes y ausencias | Congelar población elegible al cierre y dejar reglas configurables. |
| Bono virtual | El texto dice “sujeto a evaluación” | La aclaración posterior indica que no tiene bono; mantener monto cero mientras no cambie la política. |
| Metas por sede | No fija montos mensuales permanentes | Configurar por sede y periodo; no reutilizar valores de una captura como defaults definitivos. |
| Escala 30/60/90 | ESQUEMA 9 no indica cuántos errores activan cada tramo | 1 error=30%, 2=60%, 3 o más=90% sobre comisiones del periodo. |
| Pérdida crítica | No define originalmente cuotas, saldo ni tope mensual | Usar la aclaración: 100% de la pérdida, con plan de descuento en varias cuotas y saldo trazable. |
| Evidencia | No define formato/tamaño/retención para chats, cámaras, vouchers o métricas | Crear evidencia tipada con enlace/archivo, fecha, autor, hash y política de acceso. |
| Aprobadores | Varias reglas mencionan Gerencia, jefe o Facturación sin secuencia uniforme | Configurar flujo por concepto y separar solicitante, revisor y aprobador. |
| Reversa | No explica cómo corregir una aprobación o pago equivocado | Revertir mediante movimiento compensatorio; no eliminar el evento original. |
| Cambio de cargo/sede | No define prorrateo ni atribución del evento cuando cambia a mitad de mes | Partir el periodo por vigencias de asignación y conservar sede/cargo en cada evidencia. |
| Feriados/ausencias | No define días pagables, descansos, vacaciones o licencias | Mantener calendario e incidencias separado de la marcación cruda. |
| Horas extra | La producción las calcula, pero ESQUEMA 9 no define tasa ni aprobación | Primera 2 horas al 25%, posteriores al 35%; requieren aprobación antes de liquidar. |
| Cierre | No define qué hacer con evidencias tardías después de cerrar | Congelar el mes; incorporar ajustes en reapertura autorizada o movimiento del periodo siguiente. |

## 15. Conclusión

La web productiva es una referencia sólida para el flujo y la familiaridad del usuario: menús, tablas, tarjetas, filtros, estados, aprobación y cierre. Sin embargo, no representa visualmente todo el sistema de compensaciones descrito por ESQUEMA 9. La migración debe conservar su lenguaje y disposición, pero ampliar el modelo funcional en cuatro piezas: **reglas versionadas, evidencias, aprobaciones y liquidación trazable**.

La recomendación no es trasladar cada fila del documento a un input fijo de Administración. Conviene mantener una vista simple para el encargado y respaldarla con conceptos preconfigurados, condiciones guiadas y valores efectivos por periodo. Así se conserva la experiencia conocida sin exigir que el usuario configure fórmulas como un ingeniero.

La forma propuesta de construir y validar esa beta está desarrollada en [Estrategia de beta por inferencia y paridad con producción](09_estrategia_beta_por_inferencia.md).

Las decisiones que sustituyen todas las consultas previas están consolidadas en [Decisiones cerradas para la beta](10_decisiones_cerradas_beta.md).
