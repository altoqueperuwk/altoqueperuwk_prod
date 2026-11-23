> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 06. Calificaciones

Plan de implementación · 31/10/2026 · Fase F2. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Capturar la respuesta del cliente y su operación elegible en un flujo coherente por rol.

- Nombre transversal de menú: **Calificaciones**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/calificaciones`.
- Situación: Existente; unificar Mi Enlace y QR y conservar tablas de operaciones vinculadas.
- Criterio de acceso: ATC/Jefe: atención propia; Pagos: registro asistido.
- Alcance funcional: QR y enlace integrados. Vincular DNI a operaciones elegibles; revisión independiente, una atención no multiplica comisiones por cada operación seleccionada.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Calificaciones**. Cinco vistas de estado, ranking y estrellas; editor de asesor, DNI y comentario. Las acciones Aprobar/Rechazar se observaron sin ejecutarlas.

Elementos abiertos durante el levantamiento: Todas, Pendientes, Aprobadas, No válidas y Rechazadas; Resumen: ranking y estrellas; Más acciones de calificación; Editar calificación, cancelado. Scroll/pie: Resumen abierto: 1739 px; pie comprobado en 1071 px.

Límite de evidencia: Fecha, estrellas y sede aparecen deshabilitadas al editar. No se aprobó, rechazó, eliminó ni modificó una respuesta; no se probaron permisos de otros roles. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

Conservar el sentido y la organización funcional del legacy; la apariencia destino es la aprobada en Atenciones. No copiar sus brechas de seguridad, aprobación automática o acumulación de menús por cada bono.

## Acceso y Acciones por Rol

| Rol | Acceso al Menú | Ámbito y Acciones |
| --- | --- | --- |
| Atención al Cliente | Sí | Ve QR, respuestas propias y vincula operaciones permitidas; no aprueba su beneficio. |
| Jefe de Tienda | Sí | Atención propia y revisión independiente de ATC de su sede; propios escalan. |
| Facturación | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Jefe Superior de Pagos | Sí | Solo registro/validación presencial asistida y trazable, no beneficio S/2 por ser Pagos. |
| Operador de Alta Demanda | Sí | Registro/validación presencial real según aporte. |
| Encargada de Cartera Media | Sí | Registro/validación presencial real según aporte. |
| Asistente Virtual de Pagos | Sí | Apoyo remoto documentado a una atención presencial real, sin simular presencia. |
| Diseño y Marketing | No | Sin acceso a esta opción ni a sus RPC reservadas. Si es beneficiario de un concepto, consulta únicamente su resultado/detalle autorizado en Dashboard. |
| Administrador | Sí | Gestiona políticas, revisión y casos de conflicto; audita token/operaciones. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R10 · Calificaciones y presencial | P+A+I | QR identifica al asesor; DNI vincula operaciones elegibles. S/2: 4/5 estrellas y Efectivización general 1/2% o Pago Deuda finalizado. S/0.30 reconoce registro presencial verificable, sin duplicarlo al mismo beneficiario. |


Estas son las **7 filas primarias** del levantamiento económico asignadas a esta opción. El identificador Cxxx es referencia del plan, no PK visible del sistema. La condición adoptada prevalece sobre propuestas antiguas de la matriz; no confundir importe de referencia con pago automático.

| Ref. | Rol | Concepto del PDF | Tipo | Monto / Tarifa Fuente | Observación Fuente | Definición Adoptada |
| --- | --- | --- | --- | --- | --- | --- |
| C050 | Atención al Cliente | Atención Presencial Calificada | Comisión (+) | S/ 2.00 | PDF: 4/5 estrellas y operación con comisión general o pago de deuda; excluye preferenciales/comunidades. (p. 2). | 4/5 estrellas, asesor identificado y Efectivización general 1/2% o Pago Deuda con comisión cobrada. Una comisión por atención, aunque enlace varias operaciones. [P+A+I; R10] |
| C051 | Jefe de Tienda | Atención Presencial Calificada | Comisión (+) | S/ 2.00 | PDF: 4/5 estrellas y operación con comisión general o pago de deuda; excluye preferenciales/comunidades. (p. 3). | 4/5 estrellas, asesor identificado y Efectivización general 1/2% o Pago Deuda con comisión cobrada. Una comisión por atención, aunque enlace varias operaciones. [P+A+I; R10] |
| C052 | Jefe de Tienda | Atención/Registro Presencial | Bono (+) | S/ 0.30 | PDF: atención presencial registrada en el sistema y calificada. (p. 3). | S/0.30 al participante que registra/valida una atención presencial real y calificada; no acumular con S/2 al mismo beneficiario por esa misma atención. [P+I; R10] |
| C053 | Jefe Superior de Pagos | Atención/Registro Presencial | Bono (+) | S/ 0.30 | PDF: atención presencial registrada en el sistema y calificada. (p. 5). | S/0.30 al participante que registra/valida una atención presencial real y calificada; no acumular con S/2 al mismo beneficiario por esa misma atención. [P+I; R10] |
| C054 | Operador de Alta Demanda | Atención/Registro Presencial | Bono (+) | S/ 0.30 | PDF: atención presencial registrada en el sistema y calificada. (p. 6). | S/0.30 al participante que registra/valida una atención presencial real y calificada; no acumular con S/2 al mismo beneficiario por esa misma atención. [P+I; R10] |
| C055 | Encargada de Cartera Media | Atención/Registro Presencial | Bono (+) | S/ 0.30 | PDF: atención presencial registrada en el sistema y calificada. (p. 6). | S/0.30 al participante que registra/valida una atención presencial real y calificada; no acumular con S/2 al mismo beneficiario por esa misma atención. [P+I; R10] |
| C056 | Asistente Virtual de Pagos | Atención/Registro Presencial | Bono (+) | S/ 0.30 | PDF: atención presencial registrada en el sistema y calificada. (p. 6). | Solo registro/validación remota documentada de una atención realmente presencial en sede; no declarar presencia física del asistente ni generar bono por su simple conexión. [P+I; R10] |


Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Recibidas \| Pendientes \| Aprobadas \| Comisión; fila de Ranking / Distribución de Estrellas / Mi Enlace y QR. |
| Filtros | Buscar \| Asesor autorizado \| Estrellas \| Estado \| Desde \| Hasta \| Periodo \| Limpiar \| Actualizar; ocultar Asesor cuando solo cabe identidad propia. |
| Datatable | Fecha \| Asesor \| Sede \| Estrellas \| DNI \| Cliente cuando esté disponible \| Comentario \| Estado \| Comisión \| Operaciones \| Acciones; mantener DNI antes de Cliente. |
| Registro / Editor | No alta manual de estrellas del asesor. Panel QR sin repetir nombre, sede o vigencia; Copiar QR y Descargar QR debajo, enlace con Copiar Enlace y Renovar bien alineados. |
| Detalle / Acciones | Agregar compacto abre popup con selección múltiple de operaciones por DNI; al guardar cambia a Visualizar. Sin input Conversación de Pancake. Revisión de estados con iconos/tooltip; comentario expandible cuando aporta detalle. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Generar token del asesor autenticado y mostrar URL pública configurada; no enlazar al dominio localhost en una entrega real.
2. Cliente abre formulario público con validación, envía estrellas/comentario y queda pendiente.
3. Asesor vincula operaciones del mismo cliente: solo Efectivización general 1/2% o Pago Deuda finalizado en paso 4.
4. Servidor valida elegibilidad, identidad de atención, no duplicidad y revisión; no multiplicar S/2 por cantidad de operaciones.
5. Publicar comisión y estado en Dashboard; S/0.30 por registro/validación real según rol sin duplicar al mismo beneficiario.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Token con caducidad/renovación, rate limiting y comprobación de captcha donde existe; RPC pública no enumera empleados ni eventos privados.
- Pagar solo 4/5 y servicio/tarifa permitido; POS/Link Web y tarifas preferenciales/comunidades no habilitan este concepto.
- Vinculación/selección de operaciones en transacción con control de propietario, DNI y estado financiero real.
- Rechazar actualización del asesor de estrellas o de identidad del titular; mantener auditoría y revisión independiente.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

RPC identificadas en servicios locales, **firmas y despliegue por contrastar antes de modificar**:

- `f_get_compensacion_calificacion_asesores`
- `f_get_compensacion_calificacion_operaciones`
- `f_get_compensacion_calificacion_propia_contexto`
- `f_post_compensacion_calificacion_enlace`
- `f_post_compensacion_calificacion_operaciones`
- `f_post_compensacion_calificacion_propia`

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/compensaciones/evidencias/calificaciones-page.tsx](../../../src/features/compensaciones/evidencias/calificaciones-page.tsx)
- [src/features/compensaciones/evidencias/calificacion-enlace.tsx](../../../src/features/compensaciones/evidencias/calificacion-enlace.tsx)
- [src/features/compensaciones/evidencias/calificacion-operaciones-modal.tsx](../../../src/features/compensaciones/evidencias/calificacion-operaciones-modal.tsx)
- [src/features/compensaciones/evidencias/calificacion-publica-page.tsx](../../../src/features/compensaciones/evidencias/calificacion-publica-page.tsx)
- [src/features/compensaciones/evidencias/calificacion-operaciones.service.ts](../../../src/features/compensaciones/evidencias/calificacion-operaciones.service.ts)
- [src/features/compensaciones/evidencias/calificacion-publica.service.ts](../../../src/features/compensaciones/evidencias/calificacion-publica.service.ts)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql](../../../backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql)
- [backend/backend_implementacion/36.compensaciones_calificaciones_administracion.sql](../../../backend/backend_implementacion/36.compensaciones_calificaciones_administracion.sql)
- [backend/backend_implementacion/62.compensaciones_calificaciones_operaciones.sql](../../../backend/backend_implementacion/62.compensaciones_calificaciones_operaciones.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes y contratos existentes; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Calificaciones», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] Copiar QR copia imagen y Copiar Enlace copia URL; Renovar invalida token previo y actualiza ambos.
- [ ] Tres operaciones seleccionadas prueban una atención, no generan tres comisiones.
- [ ] Pago Deuda sin comisión cobrada no aparece como operación elegible finalizada.
- [ ] Cliente público no accede a tabla privada; persona no se autoaprueba su beneficio.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Antes de cerrar esta opción: [Colaboradores](../05-colaboradores.md), [Administración](../17-administracion.md), [Historial de Cambios](../19-historial-de-cambios.md).

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
