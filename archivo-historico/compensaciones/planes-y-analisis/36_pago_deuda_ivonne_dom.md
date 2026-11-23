# Pago Deuda — cinco solicitudes por banco

Creación por DOM el 06/10/2026 en desarrollo, sesión `atc_ivonne` confirmada como Atención al Cliente. La conexión del frontend coincide con el proyecto declarado de desarrollo. No se registraron credenciales en los artefactos.

| Banco solicitado | Solicitudes | Documentos ficticios | Total S/ |
|---|---:|---|---:|
| BBVA | 5 | 99864001–99864005 | 1,500 |
| BCP | 5 | 99864006–99864010 | 1,500 |
| Scotiabank | 5 | 99864011–99864015 | 1,500 |
| Banbif | 5 | 99864016–99864020 | 1,500 |
| Interbank | 5 | 99864021–99864025 | 1,500 |
| Total | 25 | — | 7,500 |

Cada banco tiene importes S/ 100, 200, 300, 400 y 500. Nombres `[PRUEBA DOM] IVONNE <banco> <número>`; sin contactos o tarjetas reales. Comisión Preferencial, sin modificar reglas. No se realizaron transferencias, devoluciones, confirmaciones de comisión o pagos.

Los registros permanecen guardados. La consulta posterior comprobó exactamente 25 operaciones raíz, banco, importe, identidad del gestor y estado `Pendiente` en base de datos (la bandeja presenta el estado de solicitud). Pago Deuda genera una operación hija por solicitud: no contar esas filas como solicitudes adicionales.

Se seleccionaron 50 filas por página; el DOM mostró 26 filas de tabla incluyendo la cabecera. Las capturas representan únicamente la porción visible de la tabla desplazable, no las 25 filas simultáneas.

- [Combinaciones creadas](../archivo-historico/refactorizacion_compensaciones/capturas/pago-deuda-ivonne-dom-2026-10-06/registros-creados.json)
- [Persistencia verificada e IDs](../archivo-historico/refactorizacion_compensaciones/capturas/pago-deuda-ivonne-dom-2026-10-06/persistencia-verificada.json)
- [Captura DOM](../archivo-historico/refactorizacion_compensaciones/capturas/pago-deuda-ivonne-dom-2026-10-06/pago-deuda.png)
- [Verificador de solo lectura](scripts/verificar-pago-deuda-ivonne-dom.cjs)

No se modificaron SQL ni código de las pantallas. No se tocó producción.
