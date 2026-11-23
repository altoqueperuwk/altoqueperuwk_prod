> Antecedente del plan anterior. Las inferencias, permisos y menús de este archivo NO son el contrato vigente. Consultar el [plan actualizado](../README.md) y el Excel aceptado del 02/11/2026. Enlaces relativos reajustados; no es evidencia nueva de ejecución.

# 19. Historial de Cambios

Plan de implementación · 31/10/2026 · Fase F0. Estado: **pendiente de ejecución**, con reutilización de código local inventariado.

[Índice](../README.md) · [Contrato transversal obligatorio](../00-contrato-transversal.md) · [Secuencia y validación](../24-secuencia-y-validacion.md)

## Objetivo y Ubicación

Auditoría transversal de quién cambió qué y por qué, incluyendo Administrador.

- Nombre transversal de menú: **Historial de Cambios**; igual para todos los roles autorizados.
- Ruta objetivo: `/compensaciones/historial`.
- Situación: Ruta propuesta; reutilizar historiales existentes y cubrir todas las mutaciones.
- Criterio de acceso: Solo Administración.
- Alcance funcional: Auditar todos los actores, incluido Administrador, con antes/después y motivo. El legacy excluye Admin; corregir esa brecha en el destino.

## Estructura Legacy y Diferencias del Destino

Origen legacy: **Historial de cambios**. Ocho categorías y comparación Antes/Después; incluye eventos automáticos. La pantalla declara excluir acciones de Admin General.

Elementos abiertos durante el levantamiento: General, Asistencias, Aprobados, Rechazados, Creados, Modificados, Eliminados y Sistema; Una muestra Ver cambio por categoría, esperando su carga. Scroll/pie: Sistema con detalle abierto: 3114 px; pie comprobado en 2446 px.

Límite de evidencia: Filtros incluyen registros, pagos, sueldos, calendario, configuración y cierres. Muestras con Antes/Después. La exclusión declarada de Admin General impide asumir auditoría íntegra. No se reejecutó ni revirtió ningún evento. Las acciones económicas se identificaron sin ejecutarlas; no son casos aprobados ni prueba de permisos de los otros perfiles.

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
| Administrador | Sí | Consulta auditoría global saneada; no elimina ni modifica eventos desde UI. |


La ausencia de menú también se valida en servidor. El acceso a otro módulo no implica poder llamar una RPC administrativa de este. Revisor distinto del beneficiario/implicado; si faltan permisos o identidad válida, denegar con motivo, no ampliar alcance por defecto.

## Reglas y Conceptos

| Regla | Base | Criterio Aplicable |
| --- | --- | --- |
| R01 · Fuentes y vigencia | P+A+I | Acuerdos explícitos prevalecen; PDF define importes por rol. La ficha individual validada conserva su vigencia. Migrar prospectivamente sin recalcular meses cerrados. |
| R12 · Incidencias y hallazgos | P+I | Reporte + evidencia + revisión independiente. Sin descuento por denuncia pendiente; sin autoaprobación. Un caso puede tener responsable, jefe y detector distintos solo si cada regla del PDF lo permite. |
| R18 · Liquidación y archivo | A+I | Solo Administración liquida/paga/cierra. Guardar snapshot inmutable y archivo consultable al cerrar; corregir después mediante ajuste trazable. Historial incluye a Admin; sin borrar registros fuente. |


Esta opción no es origen primario de una nueva tarifa del PDF. Consume o gestiona resultados de otras fuentes; no crear un bono adicional por el hecho de incorporar esta pantalla.

Para seguimientos mensuales, calcular estado provisional diario y consolidar al cerrar. Faltan datos no equivale a incumple. Toda comisión, sanción o ajuste conserva fuente, regla vigente y decisión; ver excepciones y reglas completas en el contrato común.

## Frontend y Experiencia de Usuario

Aplicar íntegramente el [contrato visual y técnico](../00-contrato-transversal.md#3-composición-visual-obligatoria). Composición específica:

| Elemento | Definición |
| --- | --- |
| KPI | Cambios \| Cambios de Reglas \| Decisiones Económicas \| Exportaciones. |
| Filtros | Buscar \| Actor \| Módulo \| Acción \| Desde \| Hasta \| Limpiar \| Actualizar. |
| Datatable | Fecha \| Actor \| Rol Funcional \| Módulo \| Acción \| Referencia \| Motivo \| Acciones. |
| Registro / Editor | Sin edición de eventos; detalle lateral con diferencias antes/después. |
| Detalle / Acciones | Reconstruir cadena desde fuente hasta movimiento y liquidación. Enmascarar PII y excluir contraseñas, tokens, PAN o archivos de evidencia completos. |


Estados visuales: carga inicial, actualización conservando información previa, vacío orientado a la acción permitida, error con reintento y datos incompletos. Cabeceras text-xs/font-medium/text-tertiary y una sola separación; contenido frontal bg-primary. Controles según longitud real, no columnas iguales sin criterio. Guardar/Cancelar/Limpiar/Actualizar con iconos y colores comunes; acciones compactas con tooltip. En tablas de clientes, DNI antes de Cliente y documento sin pill. Comisión Pendiente cuando aún no se habilita; totales KPI pueden mostrar S/0.00.

## Flujo Funcional

1. Registrar auditoría en la misma transacción que la mutación.
2. Conservar actor real, función, ámbito, correlación, motivo y referencia de entidad.
3. Consultar con filtros y paginación de servidor.
4. Abrir diferencias saneadas y navegar al origen si tiene permiso.
5. Auditar accesos sensibles, exportación y cambios del propio administrador.

No equiparar estado de la operación del cliente, elegibilidad del bono y desembolso de Sueldos. Una reversa afecta resultado abierto; después de cierre requiere ajuste. Para acciones con efecto económico, volver a validar en servidor dentro de transacción.

## Backend y Contratos

Cambios necesarios del destino:

- Inventariar tablas _his existentes, normalizar consulta y añadir cobertura faltante sin duplicar innecesariamente cada evento.
- Impedir UPDATE/DELETE directo de historia por usuario operativo; política explícita de retención y acceso administrativo.
- No excluir actor Admin como ocurre en la brecha detectada en legacy.
- El log no depende solo de código frontend ni almacena secretos.

Contrato mínimo: lista paginada con total y fecha de corte, resumen del mismo ámbito, detalle bajo demanda y mutaciones con clave de idempotencia/versión cuando corresponda. Empresa, identidad y autorización provienen de sesión. No usar parámetros de usuario/sede como prueba de permiso. Ver [estados y seguridad](../00-contrato-transversal.md#4-estados-y-contrato-de-datos).

No se identificó un servicio dedicado en los archivos seleccionados. Proponer las capacidades descritas sobre fuentes existentes; el nombre/firma definitivo se fija después de contrastar tablas y permisos, sin presentar un endpoint ficticio como implementado.

## Reutilización y Archivos de Referencia

Frontend / servicios existentes:

- [src/features/sistema/usuario/usuario-history-drawer.tsx](../../../src/features/sistema/usuario/usuario-history-drawer.tsx)
- [src/features/sistema/permiso-usuario/permiso-usuario-history-drawer.tsx](../../../src/features/sistema/permiso-usuario/permiso-usuario-history-drawer.tsx)
- [src/features/compensaciones/evidencias/referido-historial.tsx](../../../src/features/compensaciones/evidencias/referido-historial.tsx)

SQL local relacionado — referencia para analizar y modificar de forma acotada, no lista de scripts para ejecutar completos:

- [backend/backend_implementacion/17.compensaciones_personal_configuracion.sql](../../../backend/backend_implementacion/17.compensaciones_personal_configuracion.sql)
- [backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql](../../../backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql)
- [backend/backend_implementacion/19.compensaciones_liquidaciones_cierres_reportes.sql](../../../backend/backend_implementacion/19.compensaciones_liquidaciones_cierres_reportes.sql)

Si un contrato exige tabla nueva, definirla expresamente en la implementación, con su historial/índices pertinentes; no asumir que ya existe por esta lista. Seguir tabla → funciones → generador DROP y resumen por archivo de AGENTS.md.

## Pasos de Implementación

1. Contrastar ruta y permisos actuales con este plan. Inventariar los componentes reutilizables y crear la ruta propuesta; no dar por desplegado el SQL citado.
2. Fijar contratos de datos, estados, unicidad y alcance de los nueve roles antes de cambiar el menú. Resolver dependencias indicadas y ampliar auditoría transaccional.
3. Implementar primero validaciones/consultas/mutaciones de servidor necesarias de la sección Backend; migraciones de tablas solo en su archivo de creación, con vigencia y comparación de datos.
4. Homologar frontend con CompensacionPanel y Untitled UI: orden KPI/registro/filtros/tabla, anchos reales, acciones y avisos descritos. Extraer un componente solo si hay reutilización efectiva.
5. Conectar filtros/paginación/exportación al servidor, manejar carga/error/respuestas tardías y actualizar el resumen tras una mutación confirmada.
6. Aplicar catálogo de nombre transversal «Historial de Cambios», guard de ruta y alias seguros. Probar enlaces antiguos y el acceso directo sin menú.
7. Ejecutar los criterios específicos y la calidad común; documentar diferencias, migración, evidencia y reversión antes de publicar.

Migración: preservar identificadores, evidencias, vínculos y periodos cerrados. Comparar resultados antiguos/nuevos con corte de vigencia; los cambios de menú no eliminan fuentes. Alias y filtros llegan al mismo dato autorizado. Reversión mediante feature flag/ruta anterior y migración compatible, sin borrar historia ni deshacer pagos confirmados.

## Criterios de Aceptación Específicos

**Pruebas por ejecutar al implementar; no ejecutadas por redactar este plan.**

- [ ] Cambio por Admin aparece con el mismo nivel de trazabilidad que otro actor.
- [ ] Mutación fallida no deja una entrada que simule éxito.
- [ ] Logs/exportaciones no exponen contraseña, token ni tarjeta completa.
- [ ] Un usuario operativo no puede borrar o consultar historial global.
- [ ] Aplicar los nueve perfiles de la tabla de acceso a menú, URL directa, RPC, exportación y detalle; ninguna columna privada llega al cliente sin permiso.
- [ ] Verificar escritorio/laptop pequeña/móvil, temas, teclado, estados de carga/error/vacío y distribución de cabeceras con el patrón aprobado.
- [ ] Reintentos, respuestas tardías y cambios de periodo no duplican movimientos ni muestran datos de otro usuario o filtro.

## Dependencias y Entrega

Fundación transversal: puede iniciarse antes que los módulos funcionales; su cobertura se amplía con cada mutación implementada.

Entregables: frontend conectado y revisado visualmente; consultas/mutaciones con permisos probados; migración y alias compatibles; evidencia de criterios anteriores; SQL acotado con resumen si cambió. La aprobación de este plan no prueba que esos entregables ya existan.
