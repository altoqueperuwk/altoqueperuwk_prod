# Plan por Rol: Facturación

Actualizado: 02/11/2026. **Bloques 1, 2 y 3 implementados y verificados en desarrollo; no acredita producción ni cierre de las precisiones económicas pendientes.**

[Índice vigente](../README.md) · [Contrato transversal](../00-contrato-transversal.md) · [Planes por rol](README.md)

Ejecución por partes: [Facturación en tres bloques](facturacion-tres-bloques.md). Bloque 1: Menú, Centro de Trabajo, Dashboard y Asistencia. Bloque 2: Auditoría Operativa con SQL86. Bloque 3: Bonos y Descuentos, consolidación y pruebas integrales con SQL87. Ver [validación del bloque 3](../../avances/facturacion-orquestacion-3-20261102.md).

## Alcance y Tareas

- **Ámbito:** Propio y auditoría funcional autorizada.
- **Trabajo:** Registra errores de datos/supervisión/pagos y Operación Extra; documenta descuadres y controles autorizados.
- **Límites:** Auditoría no otorga jefatura laboral ni ejecución bancaria. Administración revisa sus premios y casos graves.
- **Accesos de trabajo propuestos:** Error de Datos, Error de Supervisión, Errores de Pago, Descuadre, Cuadre Perfecto y controles diarios según permiso; Operación Extra.
- **Secuencia del rol:** Fuentes operativas → detección/regularización → revisión independiente → consecuencias vinculadas.

Capturas propias identificadas en el Excel: Errores de Pago, Operación extra, Propuesta de innovación, Referidos.

## Menú y Centro de Trabajo

Las opciones específicas siguen en el sidebar. Las cards del centro conducen a las mismas páginas, con el mismo permiso y ámbito. Filtrar tareas de registrar/revisar/consultar según función; ser beneficiario de un concepto no habilita a registrar o aprobar su incidencia. Un afectado consulta su caso/descargo autorizado sin abrir una bandeja global.

Ver [navegación completa](../28-menu-y-accesos.md) y [caso único](../26-opciones-especificas-e-incidencias.md). Alias de rutas anteriores preservan vínculos y datos, sin duplicar formularios ni permisos de bancos.

## Conceptos y Responsables del Rol

Las filas conservan criterios/escalones de la fuente. El registrador/revisor indicado puede ser otra persona; esta tabla no es una lista de botones autorizados al beneficiario.

| Concepto / Tipo | Monto PDF | Opción específica | Quién registra | Quién revisa |
| --- | --- | --- | --- | --- |
| [Bono Puntualidad y Disciplina](../27-matriz-conceptos-y-responsables.md#c01)<br>Bono (+) | S/ 50.00 | Asistencia | Sistema desde marcaciones; jefe/administrador corrigen incidencias | Jefe de Tienda del equipo / Administrador |
| [Detección Error Pago](../27-matriz-conceptos-y-responsables.md#c30)<br>Bono (+) | S/ 20.00 | Errores de Pago | Facturación que detectó error de monto/cuenta | Administrador autorizado como Gerencia |
| [Operación Extra](../27-matriz-conceptos-y-responsables.md#c17)<br>Bono (+) | S/ 0.20 | Operación extra | Facturación que detectó la omisión | Administrador autorizado como Gerencia |
| [Bono por Propuesta de Innovación](../27-matriz-conceptos-y-responsables.md#c14)<br>Bono (+) | S/ 50.00 | Propuesta de innovación | Colaborador proponente | Administrador autorizado como Gerencia |
| [Referido](../27-matriz-conceptos-y-responsables.md#c03)<br>Comisión (+) | 0.4% | Referidos | Colaborador que refiere al cliente | Jefe no implicado; Administrador si afecta al jefe o beneficia al revisor |
| [Tardanza](../27-matriz-conceptos-y-responsables.md#c02)<br>Penalidad (-) | S/ 0.70 | Asistencia | Sistema desde marcaciones; jefe/administrador revisan ajustes | Jefe de Tienda del equipo / Administrador |
| [Error con solución](../27-matriz-conceptos-y-responsables.md#c37)<br>Penalidad (-) | S/ 100.00 | Error con Solución | Administrador autorizado como Gerencia | Administrador autorizado como Gerencia |
| [Error sin solución](../27-matriz-conceptos-y-responsables.md#c38)<br>Penalidad (-) | S/ 200.00 | Error sin Solución | Administrador autorizado como Gerencia | Administrador autorizado como Gerencia |
| [Falta de Uniforme Completo](../27-matriz-conceptos-y-responsables.md#c19)<br>Penalidad (-) | S/ 10.00 | Falta de Uniforme Completo | Jefe de Tienda del equipo / Administrador | Jefe no implicado; Administrador si afecta al jefe o beneficia al revisor |
| [Indisciplina Recurrente Activa](../27-matriz-conceptos-y-responsables.md#c20)<br>Penalidad (-) | S/ 15.00 | Indisciplina Recurrente Activa | Jefe de Tienda del equipo / Administrador | Jefe no implicado; Administrador si afecta al jefe o beneficia al revisor |

<details>
<summary>Variantes y observaciones fuente por fila del rol</summary>

| Fila Cuadro | Concepto | Variante del rol | Observación PDF |
| --- | --- | --- | --- |
| 42 | Bono Puntualidad y Disciplina | Entrada 9AM, tolerancia 5 min. | Entrada 9AM (Tolerancia 5 min.) Se pierde por retraso o indisciplina. |
| 43 | Detección Error Pago | Error en el monto o en la cuenta, antes o después de ejecutarse el pago | Por hallar un error en el monto o en la cuenta antes o después de ejecutarse el pago. |
| 44 | Operación Extra | Operaciones reales no registradas por tienda o pagos | Por hallar operaciones reales no registradas por tienda o pagos. |
| 45 | Bono por Propuesta de Innovación | Idea que optimice la velocidad de cuadre o emisión de boletas en eFac (Toda Área) | Premio al aporte e idea creativa que optimice la velocidad de cuadre o de emisión de boletas en eFac. |
| 46 | Referido | Porcentaje sobre la efectivización del referido | Sujeto al 1% de efectivización del referido. |
| 47 | Tardanza | Por cada minuto de retraso | Por cada minuto de retraso |
| 48 | Error con solución | Error operativo que Facturación no vio en su filtro | Si Gerencia detecta un error operativo que Facturación no vio en su filtro. |
| 49 | Error sin solución | Error crítico que Facturación no vio en su filtro | Si Gerencia detecta un error crítico que Facturación no vio en su filtro. |
| 50 | Falta de Uniforme Completo | Por cada día sin polo / uniforme oficial | Descuento directo por cada día que el asesor asista sin el polo o uniforme oficial de la empresa, una vez perdido el bono de puntualidad mensual. |
| 51 | Indisciplina Recurrente Activa | Por cada incidencia detectada en cámaras o auditoría | Descuento por cada incidencia detectada en cámaras o auditoría por uso de celular para ocio (redes, videos, películas), dormir en tienda o conductas inapropiadas, una vez perdido el bono mensual. |

</details>

## Pendientes de Negocio del Rol

- Evaluación y monto del Asistente Virtual; condición por rol y periodo.
- Sin pendiente adicional de asignación; validar fuente y permisos al implementar.
- Criterio de omisión y momento de regularización.
- Tope de jefatura y acumulación con meta; editor legacy máx. 8 no resuelve la regla PDF.
- Confirmar primera operación o adicionales y base de 0.40%; el legacy permite Agregar efect.
- Precisar cómputo al superar tolerancia y excepciones, sin alterar el PDF.
- Criterios de con/sin solución y autoridad suplente en conflicto.
- Uniforme remoto requiere criterio explícito.

**Decisión confirmada para Facturación:** «Primer hecho pierde el bono; solo los posteriores descuentan». Se evalúan hechos confirmados y su orden temporal dentro del mes, incluyendo una tardanza anterior del mismo día. Los reportes pendientes no anteceden una penalidad; uniforme conserva una penalidad por día. Se preservan las reglas existentes de cálculo de tardanzas. Esta confirmación no extiende la política a otros roles ni resuelve uniforme remoto.

Un pendiente permite registrar evidencia y consultar su estado; no habilita por inferencia el efecto económico dependiente. Los pendientes transversales heredados que mencionan otros cargos no constituyen nuevas obligaciones de Facturación.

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
