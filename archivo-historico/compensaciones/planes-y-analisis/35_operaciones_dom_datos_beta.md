# Registro DOM de 15 operaciones ficticias

Ejecutado el 5–6 de octubre de 2026 en `http://localhost:5173`, con la sesión existente `jefe_lince` (Jefe de Tienda). Se verificó que el proyecto Supabase del frontend coincide con la conexión declarada de desarrollo. No se cambió contraseña ni se almacenaron credenciales en estos documentos.

Se crearon y conservaron cinco solicitudes por ruta mediante los formularios reales. No se ejecutaron botones de transferencia, devolución, confirmación de comisión o pago. Link Pago toma automáticamente el estado «Pagado» al guardar; no representa un cobro externo ejecutado durante esta prueba.

## Operaciones guardadas

| Ruta | ID raíz | Documento ficticio | Entidad o banco solicitado | Banco transferir | POS | Monto S/ |
|---|---:|---|---|---|---|---:|
| Pago Deuda | 21924 | 99861001 | BBVA | No aplica en alta | — | 100 |
| Pago Deuda | 21926 | 99861002 | BCP | No aplica en alta | — | 200 |
| Pago Deuda | 21928 | 99861003 | Scotiabank | No aplica en alta | — | 300 |
| Pago Deuda | 21930 | 99861004 | Banbif | No aplica en alta | — | 400 |
| Pago Deuda | 21932 | 99861005 | Interbank | No aplica en alta | — | 500 |
| POS | 21934 | 99862001 | CMR Falabella | BBVA | CULQI | 110 |
| POS | 21935 | 99862002 | Tarjetas Comerciales | BCP | NIUBIZ | 220 |
| POS | 21936 | 99862003 | Oh! | Scotiabank | IZIPAY | 330 |
| POS | 21937 | 99862004 | Cencosud | Banbif | CULQI | 440 |
| POS | 21938 | 99862005 | Ripley | Interbank | NIUBIZ | 550 |
| Link Pago | 21939 | 99863001 | Tarjetas Comerciales | Sin campo en alta | — | 120 |
| Link Pago | 21940 | 99863002 | Diners Club | Sin campo en alta | — | 240 |
| Link Pago | 21941 | 99863003 | Tarjetas Comerciales | Sin campo en alta | — | 360 |
| Link Pago | 21942 | 99863004 | Diners Club | Sin campo en alta | — | 480 |
| Link Pago | 21943 | 99863005 | Tarjetas Comerciales | Sin campo en alta | — | 600 |

Importes ficticios totales: Pago Deuda S/ 1,500; POS S/ 1,650; Link Pago S/ 1,800. Todos usan nombres `[PRUEBA DOM]`, sin teléfonos, emails o números de tarjeta reales.

POS usa Empresa «Hueso Cash S.A.»; las empresas/cuentas de salida son resueltas automáticamente por el backend según el banco. No se modificaron parámetros ni reglas de comisión. Pago Deuda usa comisión Preferencial; POS mantiene desactivado «No Enviar Solicitud».

## Hallazgos del DOM

- POS ofrece seis entidades y cinco bancos de transferencia. Se cubrieron los cinco bancos, cinco entidades y tres proveedores POS. Diners Club se cubrió en Link Pago, no en POS.
- Link Pago ofrece únicamente Tarjetas Comerciales y Diners Club en el alta. No presenta banco solicitado ni banco transferir; no se inventaron campos o valores inexistentes.
- Pago Deuda presenta Banco Solicitado, no Entidad Tarjeta/Banco Transferir en el formulario inicial. Las transferencias se gestionan en pasos posteriores y no se ejecutaron.
- Estados observados: POS «Pendiente», Pago Deuda «Solicitado», Link Pago «Pagado» automático.
- El recorrido cruzó medianoche. Algunos registros pertenecen al 5 y otros al 6 de octubre; para ver todos usar filtro Desde 05/10/2026, Hasta 31/10/2026.
- Pago Deuda genera automáticamente una operación hija por solicitud. Por ello existen 15 raíces y 5 hijas (20 filas internas), no 20 solicitudes ni doble envío del formulario.

## Evidencias y persistencia

[Pago Deuda](../archivo-historico/refactorizacion_compensaciones/capturas/operaciones-dom-2026-10-06/pagodeuda.png), [POS](../archivo-historico/refactorizacion_compensaciones/capturas/operaciones-dom-2026-10-06/pos.png), [Link Pago](../archivo-historico/refactorizacion_compensaciones/capturas/operaciones-dom-2026-10-06/linkpago-tabla.png).

[Combinaciones solicitadas](../archivo-historico/refactorizacion_compensaciones/capturas/operaciones-dom-2026-10-06/registros-creados.json) y [consulta de persistencia](../archivo-historico/refactorizacion_compensaciones/capturas/operaciones-dom-2026-10-06/persistencia-verificada.json).

La verificación posterior de solo lectura comprobó 15 raíces, importes, usuario gestor `jefe_lince`, rutas, entidades y bancos de transferencia. No se modificaron archivos SQL ni código de las pantallas. Los datos quedaron guardados en desarrollo, a diferencia de las pruebas transaccionales de compensaciones del bloque anterior.
