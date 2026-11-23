> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 14. Cierre Mensual

Plan de implementación · 31/10/2026 · Fase F5. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Cerrar el periodo económico de forma reproducible, controlada y sin perder historia.

- Nombre transversal de menú: **Cierre Mensual**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/cierres`.
- Situación: Existente; distinguir de cierre diario de carteras.
- Criterio de acceso: Solo Administración.
- Alcance funcional: Validar pendientes, liquidación y pagos; congelar importes y versión de reglas. Archivo generado desde el cierre y consulta posterior sin perder trazabilidad.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Cierre mensual**. Pendientes, detalle congelable e historial. Se consultó mes abierto y cerrado; se observó Reabrir Mes, sin cerrar, reabrir ni pagar.

Elementos abiertos durante el levantamiento: Octubre abierto; Detalle congelable e historial; Setiembre cerrado, periodo restaurado a octubre. Scroll/pie: Abierto: 2885 px, pie 2217 px. Cerrado: 2806 px, pie 2138 px.

Límite de evidencia: Cerrar mes aparece bloqueado hasta marcar sueldos y comisiones pagados; el cerrado ofrece Reabrir mes. No se ejecutó ninguno. No es cierre bancario diario. No se observó aquí Archivar y limpiar mes, referido por Archivo Mensual. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe de Tienda | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Facturación | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe Superior de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Operador de Alta Demanda | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Encargada de Cartera Media | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Asistente Virtual de Pagos | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Diseño y Marketing | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Administrador | Sí | Prevalida, cierra, consulta integridad y gestiona ajustes con segregación de funciones. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R01 · Fuentes y vigencia | P+A+I | Acuerdos explícitos prevalecen; PDF define importes por rol. La ficha individual validada conserva su vigencia. Migrar prospectivamente sin recalcular meses cerrados. |
| R18 · Liquidación y archivo | A+I | Solo Administración liquida/paga/cierra. Guardar snapshot inmutable y archivo consultable al cerrar; corregir después mediante ajuste trazable. Historial incluye a Admin; sin borrar registros fuente. |


Esta opción no es origen primario de una nueva tarifa del PDF. Consume o gestiona resultados de otras fuentes; no crear un bono adicional por el hecho de incorporar esta pantalla.

Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Periodos Abiertos \| Bloqueos \| Liquidaciones Validadas \| Pagos Registrados. |
| Filtros | Periodo \| Estado \| Buscar \| Limpiar \| Actualizar. |
| Datatable | Periodo \| Versión \| Estado \| Colaboradores \| Total Bonos \| Total Descuentos \| Pagos \| Fecha de Cierre \| Acciones. |
| Registro / Editor | Acciones contextuales Prevalidar, Cerrar y Solicitar Ajuste; confirmación con periodo y resumen de bloqueos. Motivo obligatorio para reapertura excepcional. |
| Detalle / Acciones | Separar incidencias, fuentes sin validar, parámetros sin importe, premios pendientes, pagos y huella de integridad; acceso a Archivo Mensual. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Prevalidar sin cerrar: reglas completas, fuentes disponibles y casos independientes resueltos.
2. Verificar nómina y pagos según el criterio de cierre configurado; los pendientes bloqueantes son visibles.
3. Cerrar una versión en transacción y capturar fuentes, reglas, beneficiarios e importes.
4. Generar archivo consultable e integridad; repetir la solicitud no duplica cierre ni movimientos.
5. Correcciones posteriores generan ajustes trazables en periodo abierto; reapertura excepcional conserva versión anterior.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Usar periodo/version y bloqueo transaccional para impedir cierre simultáneo o pago concurrente incompatible.
- Snapshot inmutable con hash y referencias a versiones; integridad se comprueba también al exportar.
- No recalcular un mes cerrado al cambiar salario, equipo o tarifa actual.
- Registrar autor, fecha, motivo y aprobación de ajustes/reaperturas; no conceder permiso de cierre por ser jefe de sede.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_tb_compensacion_ajuste`
- `f_get_tb_compensacion_ajuste_catalogo`
- `f_get_tb_compensacion_cierre`
- `f_get_tb_compensacion_cierre_prevalidar`
- `f_get_tb_compensacion_cierre_validar_integridad`
- `f_post_tb_compensacion_ajuste`
- `f_post_tb_compensacion_ajuste_anular`
- `f_post_tb_compensacion_ajuste_decidir`
- `f_post_tb_compensacion_cierre`
- `f_post_tb_compensacion_cierre_reabrir`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/cierres/cierres-page.tsx](../../../src/features/compensaciones/cierres/cierres-page.tsx)
- [src/features/compensaciones/cierres/cierre-mes-detalle.tsx](../../../src/features/compensaciones/cierres/cierre-mes-detalle.tsx)
- [src/features/compensaciones/cierres/cierre-detail-modal.tsx](../../../src/features/compensaciones/cierres/cierre-detail-modal.tsx)
- [src/features/compensaciones/cierres/ajuste-popup.tsx](../../../src/features/compensaciones/cierres/ajuste-popup.tsx)
- [src/features/compensaciones/cierres/cierres.service.ts](../../../src/features/compensaciones/cierres/cierres.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/19.compensaciones_liquidaciones_cierres_reportes.sql](../../../backend/backend_implementacion/19.compensaciones_liquidaciones_cierres_reportes.sql)
- [backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql](../../../backend/backend_implementacion/32.compensaciones_cierres_ajustes_funciones.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Cierre Mensual», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] ATC, Jefe, Facturación y Pagos reciben denegación del endpoint de cierre aunque conozcan URL/ID.
- [ ] Repetir Cerrar devuelve el mismo cierre o un conflicto explicable, sin duplicar pagos.
- [ ] Cambiar una tarifa vigente no altera el archivo de un mes cerrado.
- [ ] Un ajuste mantiene referencias a la línea original y al periodo que lo reconoce.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Sueldos](../04-sueldos.md), [Reportes](../20-reportes.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
