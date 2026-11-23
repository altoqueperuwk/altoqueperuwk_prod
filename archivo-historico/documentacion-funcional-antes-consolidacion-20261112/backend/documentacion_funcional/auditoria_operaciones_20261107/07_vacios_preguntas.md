# 7. Vacíos de información y decisiones pendientes

## Límites de verificación

Este análisis no compara catálogo local con pg_proc desplegado ni verifica RLS,
roles, cron, cargas reales o DOM de todos los perfiles. No afirma equivalencia
entre desarrollo y producción. Los nombres y contratos están verificados en el
workspace; los resultados reales dependen de datos, configuración y versión.

El inventario marca consumidores sin SQL encontrado y definiciones repetidas.
Una segunda definición puede reemplazar la primera al compilar: no elegir una
versión arbitraria como vigente. Referencias por nombre extraídas de SQL son
candidatas a dependencia, no un plan de ejecución ni un grafo de triggers completo.

## Prioridad alta

1. Comparar firmas/cuerpos relevantes con desarrollo y producción mediante una
   revisión de solo lectura expresamente acotada; registrar fecha y versión.
2. Confirmar estados reales de tb_estado y transiciones por tipo de flujo:
   Pendiente/Pagado/Solicitado/Procesado/Transferido/Devuelto/Eliminado/Retenido.
   Distinguir etiquetas visuales de estado persistido.
3. Obtener archivos de recaudación y transferencias por banco/cuenta, con períodos
   explícitos. Hoy se conocen ejemplos BCP TXT e histórico, no todos los formatos
   de salidas ni identificadores que sobreviven a una transferencia agrupada.
4. Validar reglas de cuentas retenidas y límites exactos 00:00/21:00; determinar
   quién libera y si hay cron realmente instalado. No dar por válida una regla
   de días hábiles solo porque existe una tabla configurable.
5. Validar cierres de ingreso/salida cruzados con casos pagados el día siguiente,
   derivados, retornos, POS, eliminación/restauración y reapertura de cierre.
6. Revisar si todos los lectores históricos usan la corrección de ganancias de
   deuda por cuenta de comisión; no proyectar un hotfix vivo a cierres anteriores.

## Identidad y trazabilidad

- ¿Qué identificador bancario es único por cuenta, día y tipo de movimiento?
- ¿Puede repetirse el código con distinto monto, fecha o cliente?
- ¿Cuál es el documento correcto tras recortar nueve dígitos en TXT? La regla
  técnica aplicada no acredita identidad por sí sola.
- ¿Cómo se identifican comisiones, ITF, contrapartes y operaciones entre cuentas
  propias para no confundirlas con pagos a clientes?
- ¿Cómo se demuestra que una transferencia agrupada corresponde a varias filas,
  y qué remanente se conserva en pagos parciales?
- ¿Qué evidencia original de archivo, normalización, corrección manual y actor
  queda disponible realmente, y por cuánto tiempo?

## Permisos y responsabilidad

Confirmar políticas efectivas y rol administrador en servidor, límites por
sucursal/empresa, exportación y acceso a snapshots. Comparar guardas de lectura,
escritura y acciones de UI. SECURITY DEFINER no equivale por sí mismo a una
autorización correcta; revisar grants, search_path, JWT y actor de cada RPC.

El popup POS dice que la acción no se revierte, pero hay mecanismo SQL de
restauración. Aclarar si significa ausencia de recuperación desde esa pantalla
o una política de negocio; documentar sin cambiar comportamiento en esta fase.

## Criterios pendientes de la conciliación futura

Definir evidencia mínima de coincidencia exacta, categorías de ambigüedad,
tolerancias/moneda, cobertura temporal, tratamiento de pendientes por retención,
revisión humana, cierre con incidencias abiertas y confidencialidad. Decidirlo
antes de elegir proveedor o arquitectura. Ausencia de coincidencia no basta
para afirmar error financiero, fraude o dinero faltante.

## Siguiente validación propuesta

Preparar una matriz de casos con IDs de operación, movimientos, familia,
empresa/cuenta, fechas de depósito/registro/pago/cierres, capital, comisiones y
referencia bancaria. Cubrir uno a uno, uno a muchos, muchos a uno, parciales,
duplicados aparentes y rangos incompletos. Esta matriz todavía no fue ejecutada
y no autoriza pagos, escrituras ni cambios automáticos.
