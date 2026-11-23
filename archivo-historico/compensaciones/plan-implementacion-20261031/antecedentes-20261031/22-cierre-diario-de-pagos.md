> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 22. Cierre Diario de Pagos

Plan de implementación · 31/10/2026 · Fase F2. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Documentar cuadre y evidencias de la jornada por cartera, habilitando evaluación mensual de Cuadre Perfecto.

- Nombre transversal de menú: **Cierre Diario de Pagos**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/cierre-diario-pagos`.
- Situación: Ruta propuesta; ampliación funcional del PDF, distinta de Cierre Mensual.
- Criterio de acceso: Pagos: propio/equipo; Fact: auditar; Admin.
- Alcance funcional: Cierre bancario por jornada y cartera, evidencias y diferencias. Origina elegibilidad de Cuadre Perfecto e incidencias revisadas; no sustituye Cierre Mensual.

## Estructura Legacy y Diferencias del Destino

**Ampliación respecto a las veinte opciones legacy.** No se presenta como una opción independiente verificada en aquella sesión. Se conserva orientación y flujo de registro/seguimiento del legacy donde aplica; la necesidad funcional procede del PDF y del mapeo adoptado. Reutilizar datos y componentes existentes, sin duplicar el catálogo de clientes u operaciones.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe de Tienda | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Facturación | Sí | Audita cierres asignados y evidencia eFac; no ejecuta pagos ni se autoaprueba premios. |
| Jefe Superior de Pagos | Sí | Presenta cierre propio y revisa equipo de Pagos con separación de funciones. |
| Operador de Alta Demanda | Sí | Presenta/subsana cierre propio de cartera. |
| Encargada de Cartera Media | Sí | Presenta/subsana cierre propio de cartera. |
| Asistente Virtual de Pagos | Sí | Presenta cierre remoto propio según tareas y turno. |
| Diseño y Marketing | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Administrador | Sí | Configura plazos, asigna revisión independiente y resuelve conflictos. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R12 · Incidencias y hallazgos | P+I | Reporte + evidencia + revisión independiente. Sin descuento por denuncia pendiente; sin autoaprobación. Un caso puede tener responsable, jefe y detector distintos solo si cada regla del PDF lo permite. |
| R17 · Cierre Diario de Pagos | P+I | Presentar por cartera/responsable/día. Propuesta de plazo: fin de turno +30 min; voucher &lt;=30 min tras pago. Incumplimientos se revisan, no se cargan por cronómetro. Cuadre Perfecto es bono mensual único. |


Estas son las **16 filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

| Ref. | Rol | Concepto del PDF | Tipo | Monto / Tarifa Fuente | Observación Fuente | Definición Adoptada |
| --- | --- | --- | --- | --- | --- | --- |
| C088 | Jefe Superior de Pagos | Cuadre perfecto | Bono (+) | S/ 100.00 | PDF: incentivo por cuadre perfecto; importe según nivel de Pagos. (p. 5). | Bono mensual único por todos los cierres asignados conformes, sin diferencias injustificadas. Importe según rol; no pagar esta tarifa cada día. [P+I; R17] |
| C089 | Operador de Alta Demanda | Cuadre perfecto | Bono (+) | S/ 75.00 | PDF: incentivo por cuadre perfecto; importe según nivel de Pagos. (p. 6). | Bono mensual único por todos los cierres asignados conformes, sin diferencias injustificadas. Importe según rol; no pagar esta tarifa cada día. [P+I; R17] |
| C090 | Encargada de Cartera Media | Cuadre perfecto | Bono (+) | S/ 50.00 | PDF: incentivo por cuadre perfecto; importe según nivel de Pagos. (p. 6). | Bono mensual único por todos los cierres asignados conformes, sin diferencias injustificadas. Importe según rol; no pagar esta tarifa cada día. [P+I; R17] |
| C091 | Asistente Virtual de Pagos | Cuadre perfecto | Bono (+) | S/ 50.00 | PDF: incentivo por cuadre perfecto; importe según nivel de Pagos. (p. 6). | Bono mensual único por todos los cierres asignados conformes, sin diferencias injustificadas. Importe según rol; no pagar esta tarifa cada día. [P+I; R17] |
| C092 | Jefe Superior de Pagos | Penalidad por Cierre Diario Incompleto | Penalidad (-) | S/ 150.00 | PDF: descuento por no completar el cierre diario. (p. 5). | Una incidencia por jornada/responsable incumplida tras el plazo publicado. Revisión independiente antes del cargo; excluir caídas del sistema o faltas ajenas acreditadas. [P+I; R17] |
| C093 | Operador de Alta Demanda | Penalidad por Cierre Diario Incompleto | Penalidad (-) | S/ 100.00 | PDF: descuento por no completar el cierre diario. (p. 6). | Una incidencia por jornada/responsable incumplida tras el plazo publicado. Revisión independiente antes del cargo; excluir caídas del sistema o faltas ajenas acreditadas. [P+I; R17] |
| C094 | Encargada de Cartera Media | Penalidad por Cierre Diario Incompleto | Penalidad (-) | S/ 75.00 | PDF: descuento por no completar el cierre diario. (p. 6). | Una incidencia por jornada/responsable incumplida tras el plazo publicado. Revisión independiente antes del cargo; excluir caídas del sistema o faltas ajenas acreditadas. [P+I; R17] |
| C095 | Asistente Virtual de Pagos | Penalidad por Cierre Diario Incompleto | Penalidad (-) | S/ 75.00 | PDF: descuento por no completar el cierre diario. (p. 6). | Una incidencia por jornada/responsable incumplida tras el plazo publicado. Revisión independiente antes del cargo; excluir caídas del sistema o faltas ajenas acreditadas. [P+I; R17] |
| C096 | Jefe Superior de Pagos | Retraso Vouchers | Penalidad (-) | S/ 50.00 | PDF: penalidad por retraso de vouchers, según nivel de Pagos. (p. 5). | Registrar entrega y plazo de voucher; una incidencia por jornada. No acumular multa de cierre si la única causa es ese mismo voucher; aplicar causa específica. [P+I; R17] |
| C097 | Operador de Alta Demanda | Retraso Vouchers | Penalidad (-) | S/ 35.00 | PDF: penalidad por retraso de vouchers, según nivel de Pagos. (p. 6). | Registrar entrega y plazo de voucher; una incidencia por jornada. No acumular multa de cierre si la única causa es ese mismo voucher; aplicar causa específica. [P+I; R17] |
| C098 | Encargada de Cartera Media | Retraso Vouchers | Penalidad (-) | S/ 25.00 | PDF: penalidad por retraso de vouchers, según nivel de Pagos. (p. 6). | Registrar entrega y plazo de voucher; una incidencia por jornada. No acumular multa de cierre si la única causa es ese mismo voucher; aplicar causa específica. [P+I; R17] |
| C099 | Asistente Virtual de Pagos | Retraso Vouchers | Penalidad (-) | S/ 25.00 | PDF: penalidad por retraso de vouchers, según nivel de Pagos. (p. 6). | Registrar entrega y plazo de voucher; una incidencia por jornada. No acumular multa de cierre si la única causa es ese mismo voucher; aplicar causa específica. [P+I; R17] |
| C100 | Jefe Superior de Pagos | Descuadre | Penalidad (-) | S/ 5.00 | PDF: discrepancia no justificada entre Excel y banco. (p. 5). | S/5 por diferencia injustificada en conciliación, confirmada y atribuida al responsable. Un mismo hecho no repite Descuadre y Error Crítico. [P+I; R17] |
| C101 | Operador de Alta Demanda | Descuadre | Penalidad (-) | S/ 5.00 | PDF: discrepancia no justificada entre Excel y banco. (p. 6). | S/5 por diferencia injustificada en conciliación, confirmada y atribuida al responsable. Un mismo hecho no repite Descuadre y Error Crítico. [P+I; R17] |
| C102 | Encargada de Cartera Media | Descuadre | Penalidad (-) | S/ 5.00 | PDF: discrepancia no justificada entre Excel y banco. (p. 6). | S/5 por diferencia injustificada en conciliación, confirmada y atribuida al responsable. Un mismo hecho no repite Descuadre y Error Crítico. [P+I; R17] |
| C103 | Asistente Virtual de Pagos | Descuadre | Penalidad (-) | S/ 5.00 | PDF: discrepancia no justificada entre Excel y banco. (p. 6). | S/5 por diferencia injustificada en conciliación, confirmada y atribuida al responsable. Un mismo hecho no repite Descuadre y Error Crítico. [P+I; R17] |


Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Jornadas Asignadas \| Por Presentar \| En Revisión \| Conformes \| Diferencias. |
| Filtros | Buscar \| Fecha/Jornada \| Cartera \| Responsable Autorizado \| Estado \| Desde \| Hasta \| Periodo \| Limpiar \| Actualizar. |
| Datatable | Fecha \| Cartera \| Responsable \| Operaciones \| Esperado \| Reportado \| Diferencia \| Vouchers \| Estado \| Acciones. |
| Registro / Editor | Captura inline de jornada/cartera y saldo reportado; detalle de operaciones y subida de vouchers en popup por jornada. Totales calculados, no teclear sumas duplicadas. |
| Detalle / Acciones | Checklist de pagos, referencias de evidencia, diferencias y observaciones. Estados Borrador → Presentado → En Revisión → Conforme/Observado, con Subsanado y nueva revisión. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Resolver carteras/turnos asignados y pagos realmente ejecutados.
2. Conciliar esperado frente a reportado; adjuntar comprobantes vinculados, sin copiar datos bancarios sensibles innecesarios.
3. Presentar cierre diario idempotente por responsable/cartera/jornada.
4. Superior revisa otros operadores, Facturación audita según alcance; el propio cierre del Superior va a revisor independiente.
5. Diferencias o retrasos generan caso revisable, no multa automática; Cuadre Perfecto se evalúa una vez por mes.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Diseñar agregado diario con cabecera, operaciones, evidencias y revisiones si no existe; marcar nuevas tablas como propuestas, ubicarlas en su archivo de creación conforme AGENTS.md.
- SLA propuesto versionado: fin de turno +30min; voucher <=30min tras pago; excluir caídas/justificaciones antes de confirmar incumplimiento.
- Descuento por jornada según PDF, no por cada voucher; no duplicar cierre incompleto y voucher cuando sean la misma causa.
- Cuadre Perfecto: Superior S/100, Alta S/75, Media S/50, Virtual S/50 mensuales, una vez si todos sus cierres exigibles son conformes.
- No guardar pago al cliente desde esta pantalla ni sustituir estado de operación bancaria por estado del cierre.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_compensacion_facturacion_auditoria`
- `f_get_compensacion_facturacion_auditoria_contexto`
- `f_get_compensacion_facturacion_auditoria_operaciones`
- `f_post_compensacion_facturacion_auditoria_guardar`
- `f_post_compensacion_facturacion_auditoria_resolver`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/evidencias/facturacion-auditoria.service.ts](../../../src/features/compensaciones/evidencias/facturacion-auditoria.service.ts)
- [src/features/compensaciones/shared/compensacion-panel.tsx](../../../src/features/compensaciones/shared/compensacion-panel.tsx)
- [src/features/compensaciones/shared/compensacion-note-field.tsx](../../../src/features/compensaciones/shared/compensacion-note-field.tsx)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/17.compensaciones_personal_configuracion.sql](../../../backend/backend_implementacion/17.compensaciones_personal_configuracion.sql)
- [backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql](../../../backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql)
- [backend/backend_implementacion/19.compensaciones_liquidaciones_cierres_reportes.sql](../../../backend/backend_implementacion/19.compensaciones_liquidaciones_cierres_reportes.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes reutilizables y crear la ruta propuesta; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Cierre Diario de Pagos», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] Un operador no presenta ni lee otra cartera no asignada.
- [ ] Dos presentaciones concurrentes no crean dos cierres de la misma jornada/cartera.
- [ ] Incidencia por retraso pendiente no descuenta; falla de sistema justificada no sanciona.
- [ ] Varios cierres conformes generan un bono mensual, no uno por día; Facturación no recibe Cuadre Perfecto por auditarlo.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Colaboradores](../05-colaboradores.md), [Administración](../17-administracion.md), [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
