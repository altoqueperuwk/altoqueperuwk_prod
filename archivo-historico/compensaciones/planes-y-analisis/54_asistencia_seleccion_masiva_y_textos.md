# Asistencia: selección masiva y textos

9 de octubre de 2026. Desarrollo; sin escrituras sobre legacy ni cambios SQL.

## Implementación

- Primera columna con checkbox por solicitud y checkbox de cabecera para todas las aprobables de la página.
- Contador, Aprobar seleccionadas y Deseleccionar. Deseleccionar no elimina registros.
- Las solicitudes propias, resueltas o sin permiso no se seleccionan. La selección se limpia al paginar o cambiar el tamaño de página.
- Confirmación con motivo antes de aprobar. Utiliza la RPC individual existente, sin saltarse permisos, bloqueo de períodos cerrados ni comprobaciones de versión.
- Procesamiento secuencial por solicitud, no transacción atómica global. Se informa de aprobadas y fallidas y quedan seleccionadas las fallidas para revisión. No se reintentan automáticamente las exitosas.
- Paginación independiente de solicitudes con tamaño 20/50/100.
- DataTable acepta cabecera ReactNode y modo optativo wrapText. El resto de tablas conserva el modo anterior.
- Ajuste de Persona, Solicitado por, Actual, Cambio pedido y Motivo; acciones en varias líneas. Asistencia diaria también utiliza ajuste de texto y mayor ancho para Persona.

## Verificación

- Suite final: 69 pruebas correctas y 2 omitidas, incluida la prueba integral de backend con rollback.

- Pruebas de lote: varias solicitudes, fallos parciales, ausencia de permiso, solicitud resuelta, selección vacía y motivo requerido.
- Pruebas de componente: selección solo de aprobables, deselección sin RPC, confirmación, paginación y conservación de fallidas.
- Prueba del modo ajustado de DataTable y su cabecera de selección.
- TypeScript comprobado con tsconfig.app.json.
- DOM local: ambas regiones de tabla sin desbordamiento horizontal a 1080/1082 píxeles de ancho. Captura archivo-historico/outputs/asistencia-editor-qa/seleccion-y-textos.jpg.
- La solicitud de Franco actualmente pendiente pertenece a la cuenta abierta y queda deshabilitada por autoaprobación. No se aprobó, rechazó ni borró esa solicitud para probar la interfaz. La ejecución masiva se verificó con pruebas automatizadas; no se realizó una aprobación masiva persistente por DOM.
