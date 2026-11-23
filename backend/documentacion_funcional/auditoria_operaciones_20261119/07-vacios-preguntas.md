# 07. Vacíos de información y preguntas pendientes

> Corte: 19/11/2026. **Verificado** significa comprobado en el código local, no ejecutado en desarrollo o producción. **Inferido**, **Propuesto** y **Pendiente** señalan expresamente otros niveles de evidencia.


## Límites de esta investigación

Se inspeccionó código local y definiciones SQL activas; no se consultó Supabase, DOM, extractos nuevos ni datos de producción. No se ejecutaron pruebas de negocio, descarga de PDF/Excel, escrituras o compilación. Los antecedentes conversacionales no certifican el estado instalado. Las referencias de funciones del inventario fueron resueltas en el conjunto rastreado, pero esto no equivale a inventario completo del catálogo remoto.

Los riesgos siguientes son **comportamientos de código que requieren contraste** o **preguntas de negocio**, no errores financieros demostrados. No se corrigió ninguno en esta etapa.

## Comprobaciones prioritarias

Dos contrastes adicionales importantes: el lector histórico no reproduce el agregado de comisiones cobradas del KPI vivo y sus contadores no aplican la misma atribución que los importes. Comparar vivo antes del cierre, snapshot, RPC histórica y descarga antes de concluir que son equivalentes. Además, la duplicidad compara fechas con cast directo a date: verificar zona horaria de sesión/función, ya que ese cast no fija explícitamente Lima.

| Prioridad | Hallazgo / pregunta | Evidencia actual | Qué permitiría cerrarlo |
|---|---|---|---|
| Alta | ¿Qué cuerpo SQL y ACL están instalados en desarrollo/producción? | Hay funciones sobrecargadas, scripts con evolución y código local. | Lectura autorizada de catálogo `pg_proc`, `pg_get_functiondef`, ACL/RLS y versiones; comparar firma/hash, sin ejecutar instaladores. |
| Alta | ¿Movimientos puede tener varios ingresos o salidas por proceso? | El frontend toma primero de cada signo, no suma todos. | SELECT detallado por proceso/dirección y caso representativo; comparar bruto vs UI. |
| Alta | ¿Hay varios cierres de una cuenta el mismo día? | Históricos de filas por día; KPI por ID; listado admite varios cierres. | Fixture o SELECT por caja/día y descargas por cada cierre; comprobar duplicación o ámbito correcto. |
| Alta | ¿Qué representa exactamente Saldo Banco para el negocio? | Fórmula UI distinta del SQL v2 y del saldo persistido; retención de cuenta completa en lista fija. | Definición aprobada con ejemplo de apertura, recaudación retenida/liberada, salida y cierre. |
| Alta | ¿Todas las RPC validan actor y ámbito con JWT? | Controles UI y algunas guardas; lector asistido usa ID de usuario de consulta. | Revisión puntual de SECURITY DEFINER/search_path/GRANT/RLS y pruebas negativas por rol sin ampliar permisos. |
| Alta | ¿Cómo relacionar códigos anteriores de SafetyPay con Referencia? | Mapeo actual Referencia; normalización quita ceros, no transforma otro identificador. | Archivos pareados del mismo movimiento, diccionario y decisión de transición/histórico. |
| Alta | ¿Qué reglas de abono, retención y cron están vigentes? | Configuración nueva coexiste con helpers/listas fijas y variantes 21:00. | Configuración y jobs activos, consumidores reales y ejemplos límite antes/después de corte y abono. |
| Media | ¿La atribución de comisión de deuda coincide con cobro bancario real? | KPI usa movimiento PAGO_DEUDA_COMISION en cuenta receptora. | Extracto de cuenta de comisión, vínculo de familia y fecha de cobro; casos comisión parcial/extra/anulada. |
| Media | ¿Qué significa «pendiente de depositar»? | Pendiente Transferencia calcula atención de salida, no depósitos por ingresar al banco. | Definición de negocio diferenciada y evidencia de origen. |
| Media | ¿Fin del día incluye fracciones de segundo? | Filtros frontend hasta 23:59:59-05:00. | Casos 23:59:59.xxx y definición de intervalo inclusivo/exclusivo por RPC. |
| Media | ¿Todas las tarifas históricas están preservadas? | Proceso copia tasas/resultados; catálogos pueden cambiar. | Operaciones antes/después de edición; verificar campos nulos heredados y políticas de recálculo. |
| Media | ¿La reapertura altera reportes ya emitidos de forma trazable? | Hay funciones de reapertura y guardas UI por banco. | Caso controlado de cierre/reapertura/nuevo cierre y evidencia histórica autorizada. |

## Archivos bancarios y cobertura

Se conocen alias y parseadores operativos del repositorio, pero **no un contrato validado de dos extractos de auditoría por cada banco**. Para BCP, BBVA, Scotiabank, BanBif, Interbank y SafetyPay se necesita documentar:

1. Formato real, versión y procedencia de recaudaciones y transferencias/salidas; hoja, cabeceras, filas de título/total y codificación.
2. Cuenta y moneda a que corresponde; fechas de inicio/fin, zona horaria, filtros de descarga y estado bancario incluido.
3. Identificador único estable: operación, referencia, autorización o correlativo; preservación de ceros y alcance de unicidad por banco/cuenta/día.
4. Fecha de operación frente a fecha valor/abono; hora ausente, redondeos, reversos, anulados y cargos separados.
5. Si una transferencia agrupa clientes, varios pagos cubren una operación o un retorno cubre varias deudas; cómo se identifican las partes.
6. Archivos completos, parciales, recargados o solapados y evidencias de integridad/cobertura.

No asumir que dos filas iguales son doble movimiento, ni que dos archivos con columnas distintas representan la misma clave. Un archivo ausente no es una salida ausente.

## Criterios de coincidencia todavía no aprobados

- Clave exacta por banco/cuenta/moneda y evidencia para enlazar ingreso con proceso y salida con atención.
- Papel del DNI: la duplicidad de importación actual no lo usa, mientras el match de deuda sí; no unificar esas reglas sin decisión.
- Tolerancia monetaria: céntimos, tasas, gasto separado y diferencias por tipo de cambio. No hay tolerancia de conciliación externa aprobada.
- Ventana temporal: depósito, registro, fecha valor, corte y ciclo. La ventana de duplicidad ±7 días y match ±24 h no son políticas de conciliación bancaria general.
- Ambigüedad: varios candidatos, mismo monto, códigos vacíos, IDs reutilizados, cruce de cuentas y retornos distribuidos.
- Tratamiento de anulados, reversos bancarios y eliminados internos: cuándo mantienen evidencia y qué se considera pendiente de revisión.
- Qué significa conciliar sólo ingreso, sólo salida o la atención completa; quién confirma y con qué sustento.

## Permisos, auditoría y confidencialidad

¿Administrador global o ámbito por empresa/sede/cuenta? ¿Qué acceso conserva jefe de tienda? ¿Quién puede cargar, ver datos completos, revisar, resolver y exportar observaciones? ¿Cómo se prueba una negativa de permisos sin utilizar credenciales de otro usuario no autorizadas?

¿Qué documento/fila original se conserva, por cuánto tiempo y con qué inmutabilidad? ¿Qué cambios deben dejar usuario, fecha, criterio, versión de regla y explicación? ¿Qué datos se enmascaran? ¿Dónde se pueden procesar y qué podría enviarse a un proveedor externo? ¿Cómo se corrige una conclusión manteniendo trazabilidad? Estas decisiones siguen abiertas; no se crearon tablas o políticas.

## Matriz de validación para una futura fase autorizada

| Caso | Comparaciones mínimas |
|---|---|
| Depósito de ayer registrado hoy | Importe, ambas fechas, apertura, cierre de ingreso, ganancia y salida posterior. |
| Pago después del cierre de ingreso | Un solo ingreso histórico y salida en ciclo correspondiente. |
| Retención BCP / corte Scotia-BanBif | Antes/en/después de 00:00/21:00; fin de semana/feriado; helper activo y lote/configuración. |
| SafetyPay sin nuevas filas tras cierre | Recaudación nueva cero cuando corresponda; salida/pendiente antiguos tratados separadamente. |
| Ganancia especial Mismo Día/Día Siguiente | Sábado/domingo/lunes, fecha de depósito/pago y cuentas especiales exactas. |
| POS Solicitado/Pagado/Eliminado | Estado real vs visual, ámbito de usuario, movimiento y exportación con ambas empresas. |
| Deuda individual / retorno repartido | Principal único, puente de distribución, comisión en cuenta receptora, cierre y reintento. |
| Dos cierres en un día | Filas de cada ID frente a rango del día y totales de cada archivo. |
| Varios movimientos por proceso | Detalle bruto frente a agrupación visual y KPI. |
| Duplicidad SafetyPay | Ceros, alfanuméricos, monto centavos, ±7 días y cambio a Referencia; otros bancos conservados. |
| Exportes | PDF/Excel actual e histórico, ausencia de nombres POS, totales, secciones pendientes y alineación. |
| Concurrencia y permisos | Mismo/diferente recurso de caja, timeout/idempotencia, rollback y actor no autorizado. |

Esta matriz es documentación de comprobaciones futuras, no una batería ejecutada ni autorización para alterar datos. Priorizar los casos que afecten la conclusión financiera antes de elegir una solución de IA.
