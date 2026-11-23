# 50 solicitudes de Pago de Deuda BCP — desarrollo

Proyecto: `ouehhtlrcvcixurgonrb`. Pantalla: `http://127.0.0.1:5173/operaciones/pagodeuda`.

Se crearon las 50 solicitudes mediante el formulario del frontend, utilizando clientes existentes y comisión Preferencial. No se invocó una carga masiva SQL de solicitudes ni se modificaron funciones, frontend, configuración, saldos iniciales o producción.

## Correspondencias preparadas

- 25 solicitudes tienen el mismo DNI e importe que las efectivizaciones de Hueso con códigos 7000–7024.
- 25 solicitudes tienen el mismo DNI e importe que las efectivizaciones de Capital Nova con códigos 7300–7324.
- Todas solicitan BCP. El flujo normal generó su operación bancaria hija en **Hueso Cash S.A., cuenta BCP 1**, independientemente de la empresa de la efectivización usada como referencia.
- Total solicitado: S/13.225,00. No se igualaron todos los montos entre sí: cada solicitud conserva el importe de su propia efectivización.

## Estado final verificado

50 solicitudes raíz y 50 operaciones bancarias hijas: son dos filas del modelo por solicitud, no 100 solicitudes de usuario. Todas permanecen en estado inicial Pendiente (3), presentado como Solicitado en la pantalla. No se hicieron derivaciones, matches, devoluciones ni pagos.

La empresa de ingreso de la solicitud raíz corresponde a la configuración de comisión del flujo (empresa 13); no debe confundirse con la empresa de salida de la operación bancaria hija, que se verificó en Hueso (empresa 2). No se alteró esa configuración para forzar el resultado.

La comprobación de BD fue de solo lectura: verificó exactamente una solicitud y una hija por correspondencia, DNI e importe iguales a la efectivización, banco BCP, salida Hueso/cuenta 1, ausencia de match, monto devuelto cero y ausencia de fecha de pago. El DOM mostró 50 pendientes, cero pagadas y S/13.225,00 solicitado.

`manifest.json` relaciona IDs de solicitud, operación bancaria hija y efectivización con sus códigos/importes, sin guardar los DNIs. `50-solicitudes-pago-deuda.jpg` conserva la evidencia visual. El usuario realizará después la derivación a Capital Nova y los pasos necesarios del flujo; estas correspondencias no omiten ni ejecutan esos pasos.
