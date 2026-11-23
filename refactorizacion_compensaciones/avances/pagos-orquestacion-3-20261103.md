# Área de Pagos — Bloque 3

Fecha: 03/11/2026, America/Lima. Desarrollo exclusivamente. SQL90 sucede a SQL88/89; no representa instalación en producción.

## Decisiones Confirmadas

- Cierre y entrega de vouchers: dos días, interpretados como **48 horas desde el pago de cada operación**. El registro conserva hora del servidor; no permite retrofechar.
- Uniforme/indisciplina: el primer hecho confirmado pierde el bono mensual; únicamente los posteriores generan descuento según la penalidad histórica. Una tardanza confirmada previa también se evalúa como pérdida previa. Registrar y confirmar son acciones distintas.
- Registro Nuevo recompensa al **gestor real** de la primera operación final pagada dentro de 168 horas desde el alta del cliente. El captador puede ser ATC; procesar un cliente antiguo no lo convierte en cliente nuevo.

## Pantalla y Alcance

`/compensaciones/resumen?vista=control-pagos`, disponible desde Centro de Trabajo, menú y Dashboard, utiliza el permiso existente de Resumen. Pagos consulta solo su información; Administración selecciona un colaborador de Pagos. No se añadieron permisos bancarios ni asignaciones reales.

La pantalla muestra tres KPI, Cuadre Perfecto, operaciones propias y sus cierres/vouchers, e incidencias con descargo cuando corresponde. Las dos tablas tienen paginación de servidor independiente. DNI precede a Cliente; fecha y hora se separan; acciones usan iconos Untitled UI y tooltip; filtros y paneles siguen `compensaciones-ui`.

## Fuentes y Controles

| Control | Comportamiento |
| --- | --- |
| Cierre | Reutiliza `tb_caja_operativa_cierre`, enlazado a la empresa y cuenta de salida reales. No crea otro cierre ni ejecuta movimientos bancarios. |
| Vouchers | Nueva tabla privada `tb_compensacion_pagos_entrega`, una entrega por operación; evidencia HTTPS, clave idempotente y fecha de servidor. Administrador distinto del autor valida u observa. Correcciones de observaciones conservan historial y vuelven a Pendiente. |
| Cuadre Perfecto | Solicitud propia y aprobación administrativa separadas. Exige mes concluido, operaciones finales pagadas, cierres, vouchers validados, ausencia de descuadre pendiente/confirmado y evidencia bancaria independiente. Tener un cierre no equivale a estar conciliado. |
| Descuadre | Incidencia vinculada a una operación real del gestor, evidencia y decisión administrativa independiente. No se infiere un descuento de una diferencia sin revisar. |
| Cierre/voucher tardío | La aprobación de una penalidad verifica la fuente y las 48 horas. Un indicador «Por Revisar» no aplica descuento; un cierre puntual no acredita incumplimiento. |
| Error de Pago Crítico | Facturación/Administración registra pérdida real y operación del responsable. Revisión administrativa, descargo cuando la matriz lo exige y resultado `max(mínimo configurado, pérdida sustentada)`. No se usa el importe de la operación como si fuera automáticamente pérdida. |
| Error del Cuadro | Cada hecho se revisa; una única línea mensual aplica el tramo configurado a las comisiones del mes. Reconoce ajustes explícitos del mismo origen para evitar duplicación. No calcula el porcentaje sobre el sueldo. |

El fraccionamiento de una pérdida requiere un **plan mensual de ajustes autorizado**. Este bloque no crea un simulador ni un calendario automático de cuotas; una incidencia con cuotas múltiples se rechaza para impedir cobrar todo como si fuera una sola cuota.

## Cálculo y Trazabilidad

La configuración efectiva encontrada para Registro Nuevo de Pagos aún indicaba `EVIDENCIA`. SQL90 adapta la fuente a `OPERACION_PAGADA_GESTOR` al consultar las reglas del colaborador, con la decisión confirmada, sin modificar las tarifas publicadas. Conserva el concepto S/0.30 de Jefe Superior (`COMISION_AUDITAR_NUEVOS`) y S/0.70 de los demás cargos cuando su matriz vigente así lo establece. Corrige la atribución económica que quedó pendiente en el bloque 2; su informe anterior no acredita que esa adaptación ya existiera.

Pago Deuda reutiliza la validación compartida de operación final y comisión cobrada. Se preservan los controles de elegibilidad de TikTok, Referidos, Calificaciones e Innovación del bloque 2; no se crea una integración Pancake ni una autorización general para cobrar varias veces la misma fuente/concepto.

Cuadre y detecciones aprobadas vuelven a comprobar la fuente antes de consolidar. Si se revierte o cambia, el resultado pasa a En Revisión y bloquea una aprobación obsoleta. Después de aprobar/liquidar, se conserva el detalle histórico; correcciones posteriores siguen el procedimiento de ajustes. Los helpers nuevos tienen acceso directo revocado y la tabla de vouchers tiene RLS y sin acceso directo para sesiones cliente.

## Verificación

Ejecutor: `scripts/pagos-bloque-3-development.cjs --apply`. Solo conecta al proyecto de desarrollo fijado; primero ejecuta escenarios completos en una transacción y revierte todos sus datos. Después instala únicamente SQL90. Guarda definiciones/ACL anteriores, hash del script y resultado en `refactorizacion_compensaciones/ejecuciones/pagos-bloque-3-sql90-*/`.

Cinco grupos de escenarios con usuarios, matriz y operaciones sintéticos:

1. Gestor distinto del captador ATC, importe por regla, consulta propia, denegación ajena, 48 horas, entrega idempotente, corrección observada con historial y tabla/helpers privados.
2. Cuadre: solicitud idempotente, prohibición de autoaprobación, conciliación independiente, tarifa de Operador S/75, una línea y revisión tras reversa de fuente.
3. Uniforme/indisciplina: primer hecho cero, posterior según matriz; descargo propio y resolución independiente.
4. Cierre puntual sin sanción, pérdida crítica con mínimo y pérdida mayor, cuadro con tramos 30/60/90 y tope 90.
5. Cálculo, bloqueo de aprobación obsoleta, revisor diferente, pago parcial/total, reversa autorizada y conservación del detalle consolidado.

Las pruebas no efectuaron transferencias bancarias ni dejaron empleados, incidencias o pagos sintéticos. TypeScript y Vite compilaron; Vite conserva el aviso existente de tamaño de bundles. Regresión final: **1020 aprobadas, 14 omitidas, cero fallidas**, `tmp/pagos-bloque-3-regresion-final.json`. La primera ejecución con paralelismo alto tuvo un timeout en TikTok; la repetición específica y la regresión completa con dos workers pasaron, sin cambiar ese test.

Instalación final: [resultado](../ejecuciones/pagos-bloque-3-sql90-2026-11-03T20-18-43-388Z/resultado.json). Hash SHA256 `c4ad099e0df26a9d783c30869af26dcb2cbefbfc8c6ad874abb4c20ecebaeea2`, coincidente con SQL90. Cinco grupos de escenarios pasados, fixtures revertidos y sin cambios en permisos de usuarios.

DOM con `bcp_uno`: diez accesos del Centro de Trabajo, incluido Control de Pagos; enlace del sidebar presente; datos de noviembre cargados sin registros, contadores cero y formulario de revisión con Guardar deshabilitado sin sustento. Se abrió y canceló el diálogo sin registrar. Revisión de escritorio, temas oscuro/claro y móvil 390×844; el documento conserva ancho 390 sin desbordar la página. Se restauró el tema oscuro y el viewport original. No se aprobó ninguna revisión ni se registró voucher real desde el navegador.

Evidencias en [capturas](../../archivo-historico/refactorizacion_compensaciones/capturas/pagos-bloque-3-20261103): `01-control-desktop.png`, `01-control-desktop.dom.txt`, `02-cuadre-dialog.png`, `03-control-mobile.png`, `04-menu-pagos.dom.txt`, `05-control-light.png`. El bloqueo transitorio observado durante las pruebas DDL desapareció al terminar su transacción y actualizar; no se ocultó con datos simulados.

## Límites de Aceptación

- Integración Pancake real sigue pendiente por falta de fuente confirmada.
- El plan automático de cuotas, si se requiere, es un alcance adicional al procedimiento actual de ajustes autorizados.
- La revisión DOM se hace con `bcp_uno`, cargo Operador de Alta Demanda. No sustituye aceptación con cuentas reales de los otros tres cargos ni acredita conciliaciones bancarias auténticas.
- Producción requiere su instalación y aceptación independientes.
