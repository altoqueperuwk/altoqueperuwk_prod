# Atención al Cliente — implementación y avance

Fecha: 17/10/2026. Referencia: mapa DOM y accesos 56.

## Medición del avance

Se definen diez paquetes de aceptación, con igual peso de 10 puntos. Solo se contabilizan paquetes cerrados; un avance parcial no suma puntos. Este porcentaje mide esta refactorización del perfil ATC, no el proyecto completo ni cobertura de pruebas.

| Paquete | Estado de esta entrega | Puntos |
|---|---|---|
| 1. Política compartida y presentación de menú/rutas ATC | Implementado: lista de 15 rutas, filtro del sidebar y denegación de URL directa en frontend; no modifica permisos persistidos. | 10 |
| 2. Detalle genérico sin revisión económica para ATC | Implementado: elimina Aprobar/Rechazar/Observar/base/comentario de revisión, incluso si un consumidor no pasa readOnly. Borradores propios de propuestas elegibles conservan envío/anulación. | 10 |
| 3. Asistencia personal y solicitud de corrección | Implementado: sin importación ni filtros de terceros, sin resolución de solicitudes; solicitud con motivo obligatorio por la RPC existente, no edición directa de marcaciones. | 10 |
| 4. Sueldo personal de consulta | Implementado: sin apertura/cálculo/reportes globales ni aprobación/pagos; indicadores desde la liquidación devuelta para el trabajador, detalle de consulta sin simulación administrativa. | 10 |
| 5. Adaptación de Resumen/Ficha/Calificaciones/Puntualidad | Completado: resumen sin totales globales y accesos solo concedidos; ficha sin catálogos administrativos, creación ni edición de asignaciones/cuentas; calificaciones sin selector de asesor, ranking ni revisión; puntualidad personal sin buscador de terceros. Verificación DOM con Ivonne y pruebas de componentes. No acredita conciliación económica del paquete 10. | 10 |
| 6. Flujos manuales completos ATC | Parcial: propuestas/TikTok con beneficiario propio automático y bloqueo de doble envío; backend rechaza beneficiario ajeno aunque se indique responsable propio. Incidencias limita revisión, borradores y descargo por identidad. Pendiente acreditar elegibilidad/plazos/atribución de todos los flujos especializados. | 0 |
| 7. Colaborador del mes y Meta SafetyPay propios | Parcial: nueva vista de avance SafetyPay desde operaciones pagadas y consulta propia del resultado provisional sin población ajena. Colaborador del mes señala fuente Pancake pendiente; no infiere ganador ni premio. Pendiente integración de fuente mensual y aceptación económica. | 0 |
| 8. Backend y permisos persistidos alineados | Completado en desarrollo en la continuación: política server-side, rechazo de altas/lotes/reactivaciones fuera de perfil, 16 asignaciones desactivadas con historial, árbol administrativo alineado y despliegue respaldado. Producción pendiente. Véase 58. | 10 |
| 9. Aislamiento entre cuentas/sedes y pruebas RPC negativas | Parcial: PostgreSQL con rollback verifica en ambos sentidos Ivonne/Nicolle: evento propio visible, ID ajeno sin filas ni contadores, filtros de colaborador/sede ajenos sin resultados, ficha ajena vacía y resolución no autorizada rechazada. Faltan todos los flujos, manipulación de beneficiarios al crear y exportaciones/comprobantes. | 0 |
| 10. Conciliación completa hasta sueldo/comprobante/cierre | Parcial: comprobante informativo HTML imprimible con conciliación de conceptos, cabecera, pagos y reversas, y bloqueo ante diferencias. PostgreSQL con fixture aislado comprueba simulación, prorrateo, cálculo persistido y detalle con rollback. Sin períodos reales disponibles; faltan aprobación/reversa/cierre y descarga DOM de una liquidación aprobada de prueba. | 0 |
| **Avance funcional de esta refactorización** | **6 de 10 paquetes cerrados** | **60/100** |

## Límites y seguridad

- Los filtros de datos existentes del backend y sus comprobaciones de aprobación continúan aplicándose. El documento 58 acredita el despliegue y pruebas específicas de esta política en desarrollo, no todos los flujos económicos.
- El filtro frontend es una restricción adicional; no se utiliza como prueba de seguridad RPC. La continuación 58 desactivó de forma auditada las 16 asignaciones excluidas, conservando sus IDs e historial.
- No se conceden rutas que no existan en los permisos de Sistema. La política ATC solo restringe rutas concedidas.
- Administrador y los otros roles conservan su comportamiento actual; no se declara completa la separación de los demás perfiles.
- No se crean pagos, liquidaciones, periodos, marcaciones ni evidencias reales para poblar una prueba visual.

## Verificación de la fase inicial (40%)

Pruebas nuevas: política de 15 rutas y 8 exclusiones; bloqueo por URL con permiso antiguo; revisión genérica ATC sin readOnly explícito; Mi sueldo sin herramientas administrativas; detalle poblado de solo consulta sin simulación; Mi asistencia sin importación; solicitud con motivo obligatorio.

Resultado de la fase inicial: 8 archivos y 70 pruebas aprobados. En la ejecución amplia se aprobaron 409 pruebas y se omitió 1; el único fallo fue un fixture del test nuevo de Referidos sin `datos`, corregido y aprobado en la reejecución focalizada. Esa fase no ejecutó suites de backend; la continuación 58 sí incluye una prueba integral PostgreSQL con rollback.

DOM real con `atc_ivonne`: 15 enlaces de Compensaciones; Configuración por URL directa devuelve 403; Mi sueldo no muestra Calcular/Abrir período/Reportes globales; Mi asistencia no muestra Subir Excel ni filtro Persona; referido pendiente abierto desde Todos los registros no ofrece Aprobar/Rechazar/Observar. La sesión quedó en Mi sueldo para revisión visual.

Evidencias: [Mi sueldo personal](C:/Users/Lenovo/AppData/Local/Temp/atc-mi-sueldo-40.png) y [detalle genérico de solo consulta](C:/Users/Lenovo/AppData/Local/Temp/atc-detalle-solo-consulta.png). No hubo altas ni decisiones económicas durante la verificación DOM.

## Continuación: vistas personales y atribución de incidencias

- DOM real con Ivonne: Mi ficha muestra únicamente su registro, sueldo de referencia y jornada. Abrir el detalle y cambiar a Cuentas de pago no ofrece Cambiar asignación/Nueva cuenta/Editar cuenta.
- Mi puntualidad muestra una fila propia; sin asistencia queda Por evaluar y no presume un bono ganado. El mensaje pide confirmación a administración, no importación al asesor.
- Mis calificaciones conserva filtros de mes/estrellas/estado y detalle; no ofrece selección de otros asesores, ranking, edición de requisitos ni decisiones económicas.
- Mi resumen no muestra importes ni contadores globales, y conserva acceso personal aunque no existan periodos visibles. Los enlaces se intersectan con rutas_permitidas.
- Incidencias: sin Aprobar/Rechazar/Observar para ATC. Envío/anulación solo del borrador propio; descargo solo al responsable identificado por ID, no por nombre. Ante identidad incompleta se oculta la acción. Estos controles no sustituyen las validaciones RPC existentes.
- Prueba PostgreSQL ampliada aprobada, con dos eventos ficticios y rollback completo. No persiste evidencias ni decisiones económicas. Primera ejecución detectó un fixture incompleto de la respuesta de alta; se corrigió leyendo el evento completo antes de probar los filtros ajenos y se reejecutó aprobada.
- Evidencia visual: C:/Users/Lenovo/AppData/Local/Temp/atc-resumen-personal-60.png.

Siguiente prioridad: completar el paquete 6 (elegibilidad y atribución en todos los flujos), el 7 (fuentes y avances de reconocimientos/metas) y el 9. El paquete 10 necesita un periodo de desarrollo y conciliación económica controlada. No se han inventado ganadores, métricas Pancake, repartos ni pagos. Producción permanece pendiente.

Continuación del 18/10/2026: véase 59_atc_bonos_seguimiento_comprobante.md. Se mantienen 60 puntos: los paquetes parciales no se contabilizan como cerrados por incorporar solamente una parte de sus criterios.

Nueva definición del usuario: las atenciones se registran manualmente en web y se respaldan con una operación pagada exclusiva por asesor. Implementación y pruebas en 60_atenciones_operaciones_pagadas.md; sustituye el pendiente de importar Pancake para el contador. Aún no acredita ganador ni premio automático. Nueva ruta /compensaciones/atenciones, 16 rutas posibles ATC sujetas a permiso individual.
