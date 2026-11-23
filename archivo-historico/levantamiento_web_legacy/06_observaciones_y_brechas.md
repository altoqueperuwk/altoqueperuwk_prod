# Observaciones y brechas para la migración

## Convenciones que conviene conservar

- Menú lateral persistente, organizado en GENERAL, PERSONAL, OPERACIONES, CONTROL y SISTEMA.
- Pantallas de trabajo con resumen arriba y bandeja/tabla filtrable debajo.
- En acciones de revisión se mantiene explícito el estado y las decisiones disponibles (aprobar/rechazar); en formularios, el alta se separa visualmente de la lista.
- Los periodos mensuales son un filtro transversal recurrente.
- Personal usa tarjetas densas para fichas; las bandejas operativas y reportes usan tablas.
- La interfaz está en español y usa soles, sedes, DNI, fechas y periodos locales.

## Diferencias resueltas para el diseño beta

1. El menú actual contiene “Grupos por DNI”, que no aparecía en las capturas iniciales.
2. “Archivo mensual” especifica carga de JSON archivado, no se observó el Excel mencionado informalmente.
3. “Safetypay” combina metas por sede, auditoría Excel y registro/consulta de códigos; no es únicamente un panel de métricas.
4. “Tarjetas comerciales” es un flujo de carga/contabilidad con exportación Excel; conviene distinguirlo de “Tarjetas erroneas”.
5. “Todos los Registros” es una vista global paginada con filtros y edición, distinta de los tableros analíticos.
6. Asistencia depende de importar marcaciones Excel y muestra estado del archivo, horario base y tolerancia junto al resumen.
7. Las capturas anteriores y esta instancia pueden corresponder a distintos estados/versiones; tomar la vista autenticada observada el 2026-09-29 como evidencia puntual, no como contrato inmutable.

## Límites del levantamiento

- Se revisaron las 21 pantallas del menú, DOM/etiquetas accesibles, dimensiones de scroll, formularios visibles, tablas, filtros y varios modales. La descripción de cobertura y capturas está en [Inspección DOM, scroll y modales](07_inspeccion_dom_scroll_y_modales.md).
- La sesión fue exclusivamente de lectura: no se guardaron formularios, no se aprobaron/rechazaron casos, no se pagaron conceptos, no se cerró el mes ni se importaron/exportaron archivos.
- No se inspeccionaron llamadas de red, base de datos, código fuente ni reglas ocultas. Ver una etiqueta o un indicador no demuestra por sí solo la lógica de backend.
- Algunos paneles son asíncronos; el levantamiento refleja el estado que terminó renderizándose durante la sesión. Los conteos, estados y datos de las capturas son variables.
- Las capturas se guardan localmente y están excluidas de Git porque incluyen datos personales y financieros. La documentación evita transcribir PII, cuentas bancarias y valores de nómina.

## Mapa de dependencias funcionales visibles

| Origen | Qué produce o administra | Dónde vuelve a aparecer |
|---|---|---|
| Asistencia | Marcaciones importadas, correcciones, tardanzas, ausencias y minutos extra | Sueldos, Cierre mensual, Reportes |
| Colaboradores | Perfil laboral, usuario asociado, cargo, jornada y cuentas de depósito | Sueldos, filtros por personal y reportes |
| Operaciones | Registros, llamadas, referidos, SafetyPay, tarjetas y calificaciones | Comisiones/bonos, Alertas, Sueldos y Reportes |
| Reportes de penalidad / Auditoría de pagos | Decisiones de aprobación/rechazo y penalidades | Descuentos/bonos del cierre, según los textos de pantalla |
| Administración | Parámetros económicos, metas por sede, valores por cargo y catálogo de penalidades | Formularios, cálculos, vistas de sueldo y reportes |
| Cierre mensual | Consolidación y congelamiento del periodo | Archivo mensual, auditoría y PDF financiero |

La tabla representa las relaciones visibles del legacy. Las fórmulas y contratos funcionales de la beta se completan con [Decisiones cerradas para la beta](10_decisiones_cerradas_beta.md), que prevalece ante cualquier ambigüedad visual.

## Aclaraciones importantes para la réplica

- El menú está segmentado para orientar tareas distintas: operación diaria, aprobación/control, administración de reglas y lectura analítica.
- Las acciones “Aprobar”, “Pagar”, “Cerrar mes”, “Guardar”, “Eliminar”, “Inactivar” e importaciones son escrituras con efectos potenciales. La réplica debe reflejar permisos, confirmación, estados y auditoría, no solo la apariencia.
- Debe separarse explícitamente valor calculado de estado de pago: Sueldos muestra importes y permite marcar por separado sueldo y comisiones; Cierre mensual usa ambos como prerrequisitos visibles.
- Las capturas muestran la versión productiva observada el 2026-09-29. Deben usarse como referencia de interacción y disposición, no como origen de datos ni como valores iniciales de configuración.

## Siguiente fase definida

Comparar este mapa con las opciones ya construidas en el frontend y los contratos del backend; etiquetar cada elemento como “conservar”, “adaptar”, “reemplazar” o “implementar por inferencia”. Las acciones sensibles usarán las reglas, permisos y controles cerrados para la beta.

El cruce detallado contra el documento de sueldos, bonos, comisiones y penalidades está en [Comparación funcional con ESQUEMA 9](08_comparacion_con_esquema_9.md). Allí se diferencia lo visible, parcial, no observado e inferido para beta, además de priorizar las brechas para la migración.

La decisión para construir la beta sin nuevas consultas previas está documentada en [Estrategia de beta por inferencia y paridad con producción](09_estrategia_beta_por_inferencia.md). La estrategia conserva el patrón visual del legacy, automatiza las reglas cerradas y deriva los conceptos no automatizables a ajustes manuales auditables.

Los valores, fórmulas, aprobaciones y excepciones que cierran la fase documental están en [Decisiones cerradas para la beta](10_decisiones_cerradas_beta.md). Ese documento prevalece para la implementación cuando una captura o ESQUEMA 9 sean ambiguos.
