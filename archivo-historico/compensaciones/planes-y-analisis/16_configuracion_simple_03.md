# Configuración simple 03 — Parámetros efectivos de cálculo

Fecha: 2026-10-04. Destino exclusivo: desarrollo. No equivale al cierre de toda la simplificación.

## Política temporal

Guardar parámetros captura las reglas económicas completas en una tabla privada. Se aplican desde el día siguiente, según America/Lima. No se exige publicar la matriz para que el motor las use. Esta es una decisión beta para no alterar dentro del mismo día importes de asistencia/operaciones, cuya atribución utiliza fechas diarias.

Varios guardados para el mismo día futuro conservan sus capturas; para calcular se toma el último. Cada cambio de fecha abre un tramo interno del mes, sin selección manual de versiones. La referencia a la matriz original se mantiene únicamente para compatibilidad de FK/auditoría. No se borra ni se publica esa matriz.

Antes del primer guardado efectivo se conserva la selección histórica de versiones publicadas. No se inventa una tarifa para fechas antiguas sin configuración disponible. Tampoco se crean capturas de negocio persistentes durante el despliegue: los primeros valores efectivos nacen al guardar desde Configuración.

## Archivos y objetos

- SQL 17: tb_compensacion_configuracion_efectiva, índice por plan/fecha/id, RLS habilitado y acceso directo revocado a PUBLIC/anon/authenticated. FK a plan, matriz de origen y tb_usuario; no cambios a tb_usuario.
- SQL 22: f_private_compensacion_configuracion_tramos y f_private_compensacion_reglas_fecha. Encapsulan selección efectiva y fallback histórico. Calendario de asignación lee la regla de sueldo efectiva.
- SQL 22: f_post_compensacion_configuracion_guardar, nueva RPC autenticada. Permisos CONFIGURACION/CONFIGURAR; bloqueo de plan, lote anterior transaccional y captura íntegra. Rechaza destino aprobado/cerrado y configuración sin tarifas activas. Devuelve parametros_guardados, tarifas_desde e id_guardado.
- SQL 27: captura de tarifa al registrar evidencia usa las reglas efectivas para su fecha. Aprobaciones conservan las capturas de CONFIG-SIMPLE-02.
- SQL 30: simulación de sueldo, reglas de tardanza/horas extra y reglas de comisiones operativas usan la fuente efectiva. Fórmulas y persistencia de liquidaciones mantienen sus contratos. Se separan tramos por fecha de aplicación incluso si comparten la matriz de origen.
- Frontend: Guardar parámetros llama la nueva RPC. Ayuda “Los cambios en tarifas se aplican desde mañana” y confirmación con fecha recibida del backend. Sin edición técnica adicional para activar tarifas.

Los borradores siguen siendo el catálogo de edición de esta etapa, no una condición de publicación del cálculo efectivo. El selector/edición avanzada no se retira todavía: faltan otros catálogos y consumidores.

## Límites explícitos

La captura contiene reglas, no todos los catálogos. Metas, penalidades y jornadas mantienen el comportamiento previo de sus patch. En especial, los horarios/minutos del catálogo de jornada NO reciben aquí una garantía de vigencia futura o de snapshot histórico. La ayuda “desde mañana” se refiere a tarifas económicas, no a esos otros parámetros.

Pendiente adaptar: metas/penalidades y sus selecciones por matriz, fuentes de referidos adicionales del SQL 28, evidencias históricas sin captura, vistas de referencia de Colaboradores y asistencia consolidada con jornadas históricas. También falta inicialización transparente del catálogo editable cuando solo haya una matriz publicada, y retirar los controles avanzados de la operación diaria.

La prueba del motor nuevo cubre sueldo y calendario efectivos. Los caminos de asistencia y operaciones se ejecutan en la regresión histórica; no se presenta como una prueba monetaria integral de cada operación bajo capturas efectivas. No se ejecutaron pagos reales ni pruebas DOM en este bloque.

## Despliegue selectivo

Orden: tabla/índice/RLS del 17 → helpers del 22 → calendario y RPC de guardado del 22 → captura de evidencias del 27 → simulador del 30 → frontend.

Dependencias: seguridad del 20, batch del 22 y patch/jornadas/metas/penalidades existentes, tablas 17/18/19. No ejecutar archivos completos ni semillas.

```powershell
node refactorizacion_compensaciones/scripts/aplicar-configuracion-simple-03.cjs <ruta_pg>
node refactorizacion_compensaciones/scripts/aplicar-configuracion-simple-03.cjs <ruta_pg> --apply-development
```

El script valida destino development de .env.example, respalda las definiciones/ACL y rechaza diferencias de cuerpos ajenas al bloque. Se ejecutan pruebas con savepoints y se revierten sus datos antes de confirmar exclusivamente DDL. Conserva firmas/ACL de funciones existentes y vuelve a cargar PostgREST.

Validación previa ampliada: ejecuciones/CONFIG-SIMPLE-03-2026-10-04T12-05-25-693Z/resultado.json, 115 comprobaciones, rollback. El despliegue agrega un caso que rechaza guardado en mes cerrado; consultar el resultado de aplicación para la cifra final.

Aplicación confirmada: ejecuciones/CONFIG-SIMPLE-03-2026-10-04T12-06-40-157Z/resultado.json, 116 comprobaciones, COMMIT solo del DDL. Baseline y rollback en esa misma carpeta. Incluye regresión B04, evidencias y fuente efectiva; no permanecen las capturas ni cambios de valores de las pruebas.

Frontend: 31 pruebas aprobadas de servicio, formularios, parámetros y tarifas; TypeScript sin errores. Sin npm run build.

## Recuperación y producción

Cada ejecución genera baseline.json, rollback.sql y resultado.json. El rollback restaura consumidores y retira helpers/RPC nuevos; si creó la tabla, exige que esté vacía antes de retirarla. Si ya hay guardados de negocio, no borrar esa tabla: primero diseñar una recuperación de datos y detener nuevos guardados. No usar DROP CASCADE.

Producción pendiente de autorización, respaldo y preflight del propio destino. No usar el baseline de desarrollo para restaurar producción. Verificar que el catálogo editable contenga todas las reglas esperadas, no solo un cargo o subconjunto: cada guardado captura el conjunto completo. No cargar pruebas, ni activar reglas retrospectivamente mediante SQL directo.
