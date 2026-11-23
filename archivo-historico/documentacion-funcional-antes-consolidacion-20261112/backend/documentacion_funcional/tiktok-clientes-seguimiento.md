# TikTok Live: cliente nuevo y operación en siete días

La ruta TikTok Live utiliza el seguimiento de Atenciones con una fuente independiente y la tarifa publicada del concepto TikTok. ATC valida automáticamente el documento, registra al cliente y adjunta una captura JPG/PNG/WEBP de hasta 5 MB. El cliente, el evento de origen y la referencia se guardan en una única transacción: un duplicado o una captura inválida no dejan clientes parciales.

La captura se almacena en el bucket privado existente. Solo se admite una ruta propia y un objeto real del formato/tamaño permitido. Se consulta mediante URL firmada y las políticas existentes; no se publica el archivo.

Estados calculados: Esperando operación, Operación pendiente, Bono habilitado y Bloqueado por vencimiento. El plazo es de 168 horas desde la fecha de registro del cliente, con extremos incluidos. Una operación previa al registro o pagada después del límite no habilita TikTok. Se utiliza la primera operación final pagada válida: Efectivización, POS, Link Pago/Web o Pago Deuda, con el mismo criterio de cierre y cobro de comisión de la dependencia 57. Operaciones adicionales no multiplican el bono.

La comisión se consulta desde la regla publicada vigente en la fecha efectiva de pago, con sus asignaciones, cargo, sede, prioridad, rangos y tope; no se fija un monto en JSX ni SQL. Un pago válido sin regla aplicable conserva comisión Pendiente y no genera línea económica. El KPI suma el mes de registro completo, independientemente de filtros/página.

El simulador de Sueldos añade una línea de origen OPERACION por cliente TikTok, en el período de su primer pago válido. Conserva regla, asignación, operación y evidencia en el snapshot. No aprueba ni desembolsa pagos. Los eventos de seguimiento no pasan por la aprobación manual y se excluyen de la fuente manual para evitar duplicación. Un nuevo registro TikTok por la RPC genérica de evidencias queda bloqueado.

El alta corresponde al perfil ATC. Los otros perfiles consultan el seguimiento según su alcance GLOBAL/SEDE/PROPIO. La edición reutiliza la restricción de Atenciones: cliente propio, dentro del plazo y sin ninguna operación vinculada; la captura de origen se conserva. Los registros manuales anteriores no se convierten retroactivamente: permanecen almacenados con su historial. Sus futuras validaciones exigen el pago final dentro de siete días; no se modifican liquidaciones cerradas ni pagos existentes.

Actualizar 58 antes del simulador 30. También actualizar en 27 el alta genérica, el validador TikTok y la búsqueda operativa. `refactorizacion_compensaciones/scripts/tiktok-clientes-development.cjs --apply-development` aplica exclusivamente estas funciones en desarrollo y revierte todos sus fixtures. No agrega ni modifica tablas. La consulta del seguimiento se actualiza cada minuto y al recuperar foco; el cálculo económico no depende de abrir esta pantalla.
