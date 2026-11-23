# Cabeceras del legacy (atkportal.app) frente al glosario común

Levantamiento en modo lectura (solo se navegó y se eligió el periodo en los filtros; no se creó, editó ni aprobó nada). Se recorrieron las 21 opciones del menú. Las cabeceras del legacy no cambian con el periodo; donde el filtro de mes aplicó, se usó octubre de 2026.

## Cabeceras por pantalla del legacy

| Pantalla legacy | Cabeceras |
|---|---|
| Dashboard | Sede · Registros · Operaciones · Conversión |
| Estadísticas | Colaborador · Sede · Registros · Operaciones · Conversión · Calificaciones · Comisiones |
| Asistencia (historial) | Fecha · Persona · Entrada · Estado entrada · Salida · Estado salida · Tardanza · Minutos extra · Estado del día |
| Asistencia (solicitudes) | Fecha · Persona · Solicitado por · Actual · Cambio pedido · Motivo |
| Sueldos | Persona · Sede · Días pagables · Tardanzas · Penalidades · Min extra · Sueldo · Comisiones · Total · Pago |
| Colaboradores | Tarjetas por persona: Cargo · Sueldo mensual · Sede · Jornada · Cuenta bancaria |
| Reporte crediticio | Fecha · Cliente · DNI · Atención al cliente · Sede · Reporte · **Bono** · Estado · Acciones |
| Calificaciones | Fecha · Asesor · Sede · Estrellas · DNI · Comentario · Estado · Acciones · **Ganancia** |
| Safetypay | Fecha · Código · Tipo · Colaborador · Sede · Monto · Estado |
| Referidos | Referido · DNI · Subido por · Banco · Monto efectivizado · **Comisión referido** · Estado · Subido |
| Llamadas | Cliente · DNI · Registrado por · Fecha · **Comisión** · Estado |
| Tarjetas erróneas | Cliente · DNI · Detectado por · Fecha detectada · **Bono** · Estado · Notas |
| Todos los registros | Cliente · DNI · Atención al cliente · Tipo · Modalidad · Fecha · Estado · Aprobación · Plataforma · Subido · Notas |
| Reportes de penalidad | Cliente · Trabajador · **Penalidad** · Motivo enviado · Enviado por · Estado · Fecha |
| Auditoría de pagos | Asesor · Error reportado · Enviado por · Jefa responsable · Estado · Fecha |
| Cierre mensual (detalle) | Colaborador · Cargo · Sueldo · **Bono** · **Descuentos** · **Comisión** · Referidos · Estado pagos |
| Cierre mensual (historial) | Mes · Estado · Cerrado por · Fecha cierre · Total · Reapertura |
| Archivo mensual | Sin tabla (carga de JSON archivado) |
| Alertas | Cliente · DNI · Atención al cliente · Fecha registro · Días · Modalidad · Plataforma |
| Administración | Cargo · Sueldo base · Penalidad tardanza · Bono puntualidad default · Bono por cuadre · Nota; Penalidad · Monto · Descripción |
| Grupos por DNI | Formulario: Nombre del grupo · DNI del jefe · DNIs de miembros |
| Historial de cambios | Fecha · Usuario · Módulo · Acción · Detalle · Sede |
| Reportes | Sede · Colaboradores · Solo registro · Operación · Clientes nuevos · Efectivización · Comisiones · Total pagar · Actividad; Colaborador · Rol · Área · Sede · Sueldo bruto · Descuentos · Sueldo neto · Comisiones · Total pagar |

## Hallazgo principal

**El legacy no usa la cabecera "Importe" en ninguna pantalla.** El valor en soles de un registro se llama distinto según el módulo (Safetypay y Administración usan "Monto"):

| Módulo legacy | Cabecera del monto del colaborador |
|---|---|
| Llamadas | Comisión |
| Referidos | Comisión referido |
| Calificaciones | Ganancia |
| Tarjetas erróneas, Reporte crediticio | Bono |
| Reportes de penalidad | Penalidad |
| Cierre mensual | Bono · Descuentos · Comisión (columnas separadas) |
| Sueldos, Reportes | Comisiones · Penalidades · Total |

Es decir, el legacy tiene el mismo desorden que quisimos corregir. Lo que sí es consistente en el legacy:
- **Estado** como columna de aprobación, con Pendiente, Aprobado y Rechazado.
- **DNI** y **Cliente** para el cliente.
- **Sede**, **Fecha**, **Notas**, **Tipo**.

## Cómo queda el sistema nuevo frente al legacy

| Concepto | Legacy | Glosario del sistema nuevo | Familiar para el usuario |
|---|---|---|---|
| Valor de un registro | Comisión / Bono / Ganancia / Penalidad según el módulo | **Monto** (con Tipo Bono o Penalidad) | "Monto" ya existe en el legacy (Safetypay y Administración); el signo y el color dicen si gana o pierde |
| Persona que gana | Colaborador / Persona / Trabajador / Asesor / Atención al cliente | **Colaborador** | Colaborador ya existe en el legacy |
| Quién registró | Registrado por / Subido por / Detectado por / Enviado por | **Registrado por** | Existe en Llamadas |
| Fecha del registro | Fecha / Fecha detectada / Fecha registro / Subido | **Fecha** / **Fecha de registro** | Existe |
| Aprobación | Estado y Aprobación | **Estado** | Existe |
| Monto de la operación | Monto / Monto efectivizado | **Monto efectivizado** | "Monto efectivizado" es el término del legacy en Referidos |
| Totales | Total / Total pagar / Comisiones / Penalidades / Descuentos | **Bonos · Penalidades · Total a pagar** | Cercano |

## Decisión tomada

El monto en soles que gana o pierde el colaborador se llama **Monto**, palabra que el legacy ya usa (Safetypay y Administración) y que sirve para bono y penalidad en una misma tabla. Para evitar ambigüedad, el dinero de la operación del cliente pasa a **Monto efectivizado**, término del legacy en Referidos, y el estimado aún sin confirmar es **Monto previsto**. Aplicado en el código.
