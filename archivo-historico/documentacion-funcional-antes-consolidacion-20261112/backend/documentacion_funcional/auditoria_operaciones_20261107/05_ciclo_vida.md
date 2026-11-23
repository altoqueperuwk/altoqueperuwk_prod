# 5. Ciclo de vida de una operación

## Recaudación y efectivización

1. Se seleccionan ruta, empresa/cuenta y comunidad. Los catálogos definen qué
   contexto se envía; el navegador no ejecuta una transferencia bancaria por
   seleccionar una fila.
2. El registro manual usa f_post_tb_operacion_proceso. La importación interpreta
   archivo/ZIP en excel-parser.ts y envía filas mediante buildExcelPayload y
   f_post_tb_operacion_proceso_excel o variante de ganancia. El backend valida
   documento, código/importe, servicio, fecha, cliente y duplicidad.
3. Se resuelven reglas, cliente y comisiones; se persisten importes y contexto.
   La ventana de duplicidad y sus claves están en la función, no se reducen a DNI
   e importe. La precarga detectada no implica registro exitoso.
4. Pendiente, retenido, derivado y directo habilitan caminos diferentes. Retención
   puede impedir disponibilidad; derivación cambia responsabilidad y puede
   conservar vista congelada del emisor. Eliminar excluye de bandejas activas,
   conserva evidencia y puede revertir movimientos abiertos bajo guardas.
5. Pagar ejecuta transición y deltas de caja. El sistema registra el pago, pero
   el estado Pagado no constituye evidencia externa suficiente del banco.
6. El cierre atribuye ciclos de ingreso/salida y congela importes/snapshots.
   Consultar histórico puede usar otro lector y otro conjunto de filas.

## Pago de deuda

Solicitud global → derivación/etapa bancaria → transferencia al cliente →
efectivización de retorno → match/distribución → cobro de comisión → finalización.
Las etapas concretas y sus guardas son f_post_tb_pago_deuda_solicitud,
f_patch_tb_pago_deuda_derivar_banco, f_patch_tb_pago_deuda_salida,
f_patch_tb_pago_deuda_match, f_patch_tb_pago_deuda_match_multiple,
f_post_tb_pago_deuda_comision y f_patch_tb_pago_deuda_pagado.

Hay variantes directo, retorno y reinicio. La familia incluye solicitud padre y
filas de banco; no contar ambas como operaciones económicas independientes.
Transferido, Procesado y Pagado no describen necesariamente el mismo paso en
todas las bandejas. Revisar nombre, id_estado y tipo_flujo_pago_deuda juntos.

En un retorno de S/3,000 para dos deudas de S/1,000 y S/2,000, la distribución debe
registrar importes por deuda y un ingreso total de S/3,000; no dos ingresos de
S/3,000. El código múltiple valida suma, familia, documento, banco, disponibilidad
y ventana temporal antes de asignar. Ver SQL para límite de selección y locking.

## POS y Link Pago

La solicitud asistida se registra con cliente, entidad de tarjeta, monto,
comisión y destino. POS añade empresa/terminal y posibilidad sin envío. Se
visualiza en su ruta de origen y puede presentarse en el banco para atención.
El pago, posterior edición, eliminación y cierre no son operaciones equivalentes.

Una eliminación de POS pagado autorizada puede revertir deltas internos abiertos;
no implica anulación en el proveedor POS ni devolución bancaria al cliente.
No utilizar la desaparición de la fila como prueba de una devolución externa.

## Archivos como evidencia

TXT BCP y Excel histórico son formatos distintos. TXT normaliza casos numéricos
de nueve dígitos a últimos ocho y admite sufijo I acotado; el Excel histórico
filtra Descripción operación que contenga EFECTIVO, mapea número/hora y envía
banco/estado null. El archivo original y la normalización no son idénticos.
Una auditoría futura debe poder explicar esa diferencia sin inventar identidad.

Conservar conceptualmente la secuencia de IDs y fechas: archivo/registro →
proceso → etapa/familia → movimiento → caja → cierre ingreso/salida → reporte.
