# Plan: política de recaudación configurable por cuenta bancaria

Fecha: 21/10/2026.
Estado: propuesta para implementar más adelante. Este documento no aplica cambios SQL, frontend ni datos.
Ambiente inicial: desarrollo. Producción únicamente tras validación y autorización de despliegue.

## Objetivo

Administrar desde Configuración si la recaudación de una cuenta suma al Saldo Banco, eliminando las listas hardcodeadas en SQL y frontend. Mantener los flujos de registro, pago, match, derivación y cierre; no alterar movimientos ni saldos transaccionales para corregir una regla de presentación/cálculo.

Reglas de negocio propuestas:

- Disponible: la recaudación se muestra en Caja Recaudación y suma al Saldo Banco.
- Retenida: la recaudación se muestra en Caja Recaudación, pero no suma al Saldo Banco.
- La política no cambia por sí misma comisiones, gastos, ganancias, salidas, estados de operaciones ni fechas de abono.
- El alcance inicial reproduce la exclusión actualmente aplicada por cuenta; cualquier distinción futura por tipo de servicio requiere definición y pruebas explícitas.

## Situación actual y conceptos que deben mantenerse separados

- `src/features/operaciones/efectivizacion/bancaria/utils/saldo-banco.ts` mantiene una lista de empresa:banco:cuenta.
- `f_get_tb_recaudacion_cuenta_flag_retenida` contiene combinaciones equivalentes en `12.recaudacion_cortes_abonos.sql`.
- Los lectores KPI de `05.ruta_operacion_y_cajas.sql` también contienen condiciones hardcodeadas; se requiere inventario completo antes de reemplazarlas.
- `tb_recaudacion_regla_abono` ya configura cortes, días hábiles y liberaciones. No equivale a la disponibilidad de recaudación para el Saldo Banco.
- `flag_retenido` de una operación representa otra condición operativa. No debe activarse o desactivarse masivamente para aplicar esta política.
- SafetyPay tiene un lector específico y reglas propias. Su modificación no está incluida automáticamente en este plan.

## Alternativas evaluadas

| Alternativa | Ventaja | Limitación |
|---|---|---|
| Indicador en la cuenta bancaria | Sencillez | Sin versionado, cambios actuales podrían reinterpretar históricos |
| Ampliar reglas de abono | Reutiliza administración existente | Acopla disponibilidad bancaria con cortes y liberación |
| Política independiente con vigencias | Una fuente de verdad y trazabilidad temporal | Mayor implementación inicial |

Recomendación: política independiente con vigencias y contexto de apertura/cierre protegido.

## Modelo propuesto

Nombre tentativo: `tb_recaudacion_politica_cuenta`.

Datos mínimos a diseñar:

- Identificador de versión de política.
- Cuenta bancaria y ruta normalizada.
- Modalidad: DISPONIBLE o RETENIDA.
- Vigencia desde/hasta, con intervalos sin solapamiento.
- Usuario autenticado responsable, fecha y motivo del cambio.
- Estado administrativo y trazabilidad de sustitución de versiones, sin borrar versiones utilizadas.

La empresa y el banco se obtienen o se validan contra la cuenta bancaria. No aceptar una combinación arbitraria enviada por el navegador. Verificar la necesidad de ruta en la clave según los usos reales de una misma cuenta; asegurar unicidad y ausencia de vigencias superpuestas en base de datos.

Registrar la política aplicable a cada apertura y conservarla en el cierre o en una relación versionada equivalente. Precisar el diseño físico después de revisar tablas de caja y consumidores: no añadir columnas redundantes sin necesidad.

No convertir la política en un nuevo punto de contención: consultar con índices por cuenta/ruta/vigencia y resolver por contexto, sin actualizar la fila de configuración en cada pago o match y sin una RPC por operación de la bandeja.

## Configuración en frontend

Acceso propuesto: Configuración → Política de recaudación.

- Mostrar empresa, cuenta y banco del contexto seleccionado.
- Mostrar modalidad vigente y próxima modalidad programada.
- Permitir seleccionar Disponible o Retenida.
- Mostrar desde qué apertura aplica y solicitar motivo.
- Explicar el efecto: conservar Caja Recaudación y excluir/incluir el componente correspondiente de Saldo Banco.
- Mostrar historial de cambios y responsable.
- Invalidar/refrescar el contexto de configuración cuando corresponda; no usar listas estáticas como fallback silencioso ante errores.

La configuración de cortes/liberación permanece separada, aunque pueda enlazarse desde el mismo menú.

## Vigencia y protección de históricos

Predeterminado recomendado: cambios desde la siguiente apertura, sin recalcular cierres anteriores.

- Una caja abierta conserva su política asignada.
- Un cambio inmediato sobre caja abierta sería una capacidad adicional, pendiente de decisión: requeriría autorización, motivo y vista previa del efecto antes/después.
- Pendientes arrastradas, ingresos cerrados y pagos posteriores necesitan casos explícitos; el simple cambio de política no debe reabrir recaudación de ciclos anteriores.
- Conservar snapshots y reportes existentes. Una política vigente hoy no debe reinterpretar automáticamente toda la historia.
- No usar una actualización global de importes, estados o movimientos como mecanismo de migración.

Antes de implementar, acordar si el negocio requiere la opción de cambio inmediato; no asumirla autorizada por este documento.

## Backend y contrato de lectura

Crear RPC de lectura, programación de cambio e historial (nombres/firma definitivos pendientes). Validar identidad y permisos en servidor, no confiar en un ID de administrador enviado por el cliente.

Inventariar y alinear, al menos:

- `f_get_tb_recaudacion_cuenta_flag_retenida` y sus consumidores.
- `f_get_tb_ruta_operacion_kpi_operaciones_v2` y variantes históricas.
- `f_get_tb_ruta_operacion_gastos_salida_v2`: verificar su dependencia real antes de modificarla; no añadir cambios sin necesidad.
- Lectura de empresas/cuentas/contexto que ya devuelve `flag_retencion_cuenta`.
- Cierres, reaperturas, reportes PDF/Excel y cualquier ruta que calcule saldo disponible.
- Frontend: `saldo-banco.ts`, KPI grid, página bancaria y reporte de cierre.

Preferir cálculo autoritativo en backend o una política explícita devuelta con el contexto/KPI, compartida por todos los consumidores. Elegir y documentar el contrato antes de implementarlo. Los nuevos campos o RPC requieren despliegue coordinado; no prometer que no habrá cambios de request/response.

## Seguridad

- Edición propuesta solo para administradores; otros perfiles según permiso explícito de consulta.
- Proteger tablas mediante privilegios y RLS según el modelo de autenticación existente.
- Las RPC deben validar al actor autenticado y su permiso real, incluyendo si utilizan SECURITY DEFINER.
- Fijar search_path y calificar objetos en funciones con privilegios elevados; limitar EXECUTE a roles necesarios.
- No exponer credenciales administrativas ni service_role al frontend.
- Auditoría atómica de valor anterior/nuevo, vigencia, actor y motivo.
- Controlar ediciones concurrentes de configuración para evitar sobrescrituras silenciosas.

Referencia: https://supabase.com/docs/guides/database/postgres/row-level-security
Referencia: https://supabase.com/docs/guides/database/functions

## Migración inicial

Combinaciones actuales que deben conservarse (IDs a revalidar en cada ambiente):

| Empresa ID | Banco ID | Cuenta ID | Referencia |
|---:|---:|---:|---|
| 5 | 3 | 33 | Existente, Scotiabank |
| 8 | 3 | 7 | Existente, Scotiabank |
| 7 | 4 | 16 | Existente, BanBif |
| 5 | 2 | 4 | Existente, BCP |
| 6 | 2 | 5 | Existente, BCP |
| 4 | 2 | 3 | Impulsa Capital Corp S.A., BCP |
| 11 | 2 | 12 | Habita Express S.A., BCP |
| 12 | 2 | 14 | Abitex S.A., BCP |

- Sembrar versiones RETENIDA para estas combinaciones de forma idempotente, sin sobrescribir configuraciones posteriores.
- Definir el comportamiento DISPONIBLE de cuentas no listadas de manera explícita.
- No inferir vigencias históricas reales a partir de la fecha de migración. Preservar el comportamiento anterior mediante snapshots/contextos o una estrategia de compatibilidad documentada.
- Retirar los hardcodes solo cuando todos los consumidores estén migrados y los resultados comparados.

## Etapas de trabajo

1. Inventario de dependencias y definición de vigencia, pendientes y contratos.
2. Captura de línea base en desarrollo: KPI, cierres, reportes y permisos.
3. Tablas, restricciones, índices, auditoría y RPC seguras.
4. Migración idempotente de reglas actuales y vinculación de contextos de apertura.
5. Migración de lectores SQL y pruebas de equivalencia.
6. Interfaz Configuración y eliminación de la lista fija del frontend.
7. Pruebas integrales, históricas, de seguridad, rendimiento y concurrencia en desarrollo.
8. Revisión del diff acotado y plan de despliegue/restauración; producción y Git solo con autorización posterior.

Respetar AGENTS.md: DDL junto a creación de cada tabla, evolución trazable en su archivo, funciones después y consulta generadora de DROP al final con funciones realmente afectadas. Esa consulta no autoriza ejecutar DROP sobre producción.

## Pruebas y criterios de aceptación

- Las ocho combinaciones conservan la exclusión vigente; cuentas no configuradas conservan su comportamiento disponible.
- Modificar una cuenta no afecta otra empresa/banco/cuenta ni otra ruta fuera del alcance definido.
- Caja Recaudación conserva su importe al cambiar disponibilidad; el Saldo Banco aplica solo la política del contexto correspondiente.
- Creación y desactivación/programación de reglas, recarga de página e invalidación de caché funcionan sin recompilar frontend.
- Nuevas empresas/cuentas pueden configurarse sin editar listas SQL/TypeScript.
- No se recalculan cierres históricos por cambiar la política vigente.
- Verificar reapertura, múltiples cierres, pendientes arrastradas, derivaciones y pagos después del cierre de ingreso.
- Pantalla, PDF y Excel muestran la misma política y cálculo.
- Usuario no autorizado no puede cambiar reglas por RPC directa, aunque manipule parámetros o el frontend.
- Doble edición de configuración no pierde cambios silenciosamente.
- Pagos y matches paralelos no incorporan bloqueos de escritura sobre configuración; medir consultas y latencia respecto de la línea base.
- Fallo de lectura de configuración se muestra explícitamente, sin asumir que la cuenta es disponible y exponer un saldo incorrecto.
- Procedimiento de reversión probado, conservando versiones y auditoría sin borrar movimientos financieros.

## Fuera de alcance de este documento

- Implementación, compilación, cambios de datos, commit/push y despliegue.
- Cambio de las reglas de abono/liberación automática o de retención individual de operaciones.
- Correcciones retroactivas o conciliación de saldos contables.
- Cambios específicos de SafetyPay no derivados de un análisis y autorización separados.
