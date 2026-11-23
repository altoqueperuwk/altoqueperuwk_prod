# Plan por Rol: Administrador / Gerencia (gestión)

Actualizado: 04/11/2026. **Bloques 1–5 instalados en desarrollo. Aceptación funcional y producción pendientes.**

Ver [las cinco entregas](administracion-cinco-bloques.md) y [la evidencia del bloque 1](../../avances/administracion-orquestacion-1-20261103.md). El Dashboard administrativo muestra pendientes globales de los módulos asignados; no atribuye bonos al Administrador ni expone importes salariales. El Centro de Trabajo conserva las opciones específicas del menú.

[Índice vigente](../README.md) · [Contrato transversal](../00-contrato-transversal.md) · [Planes por rol](README.md)

## Alcance y Tareas

- **Ámbito:** Global autorizado, con separación de funciones.
- **Trabajo:** Mantiene identidades/equipos, reglas y permisos; decide casos escalados, adjudicación, ajustes y procesos salariales.
- **Límites:** No recibe tarifas PDF por ser administrador. No se autoaprueba ni omite evidencia; Gerencia es responsabilidad delegada explícita.
- **Accesos de trabajo propuestos:** Todas las páginas pertinentes al permiso administrativo; Centro de Trabajo no evita los controles de destino.
- **Secuencia del rol:** Identidad/permisos → fuentes y responsables → revisión independiente → parámetros/conciliación → liquidación y validación de cierre.

Administración no tiene filas económicas propias en el PDF; sus tareas son de gestión y decisión.

Sueldos y Cierre: [entrega del bloque 5](../../avances/administracion-orquestacion-5-20261104.md). Revisión y cierre versionados; pagos/reversas y ajustes idempotentes, saldos comprobados, catálogo de Cierres independiente y snapshots auditables. [Manual breve de operación](../../manuales/administracion-sueldos-cierre.md). Los datos de prueba se revirtieron; no se pagaron ni cerraron períodos reales.

Incidencias y Auditoría: [entrega del bloque 4](../../avances/administracion-orquestacion-4-20261104.md). Reportes y consecuencias se revisan de manera independiente, con descargo propio y protección de periodos consolidados. Control de Pagos no aplica una sanción por el simple vencimiento visual del plazo; requiere el hecho y su revisión.

Registros y Bonos: [entrega del bloque 3](../../avances/administracion-orquestacion-3-20261104.md). Revisión independiente con permisos por opción, motivos y fuentes actuales; procesos automáticos sin aprobación manual, Calificaciones con operación final válida e Innovación con implementación comprobada. La consulta no paga sueldos ni sustituye las fuentes externas pendientes.

## Menú y Centro de Trabajo

Las opciones específicas siguen en el sidebar. Las cards del centro conducen a las mismas páginas, con el mismo permiso y ámbito. Filtrar tareas de registrar/revisar/consultar según función; ser beneficiario de un concepto no habilita a registrar o aprobar su incidencia. Un afectado consulta su caso/descargo autorizado sin abrir una bandeja global.

Ver [navegación completa](../28-menu-y-accesos.md) y [caso único](../26-opciones-especificas-e-incidencias.md). Alias de rutas anteriores preservan vínculos y datos, sin duplicar formularios ni permisos de bancos.

## Conceptos y Responsables del Rol

Gestiona el catálogo completo según [la matriz de conceptos](../27-matriz-conceptos-y-responsables.md). Registra/revisa casos de jefes o sin responsable asignado, adjudicaciones y excepciones; conserva autoridad suplente cuando exista conflicto. Mantiene equipo/cargo/sede/vigencia y no inventa beneficiarios, DNI o sueldos.

## Pendientes de Negocio del Rol

- Asignar revisor suplente autorizado; resolver pendientes económicos de la matriz antes de habilitar cada cálculo dependiente.

Un pendiente permite registrar evidencia y consultar su estado; no habilita por inferencia el efecto económico dependiente. Las políticas antiguas de primer hecho, uniforme remoto, desempate o base de pérdida no se consideran confirmaciones nuevas.

## Trabajo Frontend y Backend

1. Contrastar identidad, cargo, permisos y fuentes de este rol con contratos instalados; no deducirlos por username o banco.
2. Reutilizar componentes/servicios de las opciones existentes. El destino específico fija concepto/familia y carga campos pertinentes; no crear una tabla económica por página.
3. Validar estado, ámbito, evidencia y decisión en servidor. Consultas y cards no escriben ni generan sanciones; paginación y agregados del mismo alcance.
4. Una incidencia enlaza consecuencias y beneficiarios. Reintentos y concurrencia no duplican registros, multas, premios o pagos.
5. Homologar Untitled UI conforme al contrato: título → KPI → captura inline → filtros → tabla compacta, acciones con tooltip y formularios acordes a datos.

## Criterios de Aceptación

- [ ] Menú/card del mismo destino equivalentes; acceso negado por URL, RPC, exportación y evidencia ajenos.
- [ ] Registrar, revisar, consultar y liquidar son permisos distintos; sin autoaprobación ni ampliación de ámbito por filtro.
- [ ] Fuentes auténticas y condiciones por cargo; datos faltantes son revisión/no aplica, no ceros inventados.
- [ ] Pago Deuda final validado cuando corresponda; reversa, vencimiento, duplicados y cambio de documento probados en entorno de pruebas.
- [ ] El resultado propio no expone salarios o cuentas de terceros. Evidencia y decisiones conservan trazabilidad.
- [ ] UI en ancho reducido/amplio, teclado y ambos temas; no validar dominio con pruebas que solo repitan clases CSS.
- [ ] Documentar por separado SQL preparado, instalado en pruebas, validación ejecutada y producción. No marcar terminado por tener menú visible.
