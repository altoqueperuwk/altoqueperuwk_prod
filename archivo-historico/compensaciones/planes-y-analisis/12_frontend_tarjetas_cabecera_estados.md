# F1/F2 — Tarjetas de Colaboradores y cabecera/estados de Asistencia

Fecha: 2026-10-03. Continuación de la conexión documentada en `11_frontend_conexion_fichas_panel.md`.

## Implementación visual

Colaboradores sustituye la tabla por tarjetas responsive: una columna en móvil, dos desde `sm`, tres desde `xl` y cuatro desde `2xl`. Se conserva la búsqueda, estado, sede, cargo, actualización y paginación 20/50/100 con “Página X de Y”. No se muestran PK.

Cada tarjeta agrupa identidad/avatar/estado, información laboral, compensación, jornada y cuentas para depósito. Utiliza Avatar, Badge, Button y Select de Untitled UI, tokens semánticos y `motion/react`. La información sigue viniendo de B2_01; no hay datos copiados desde producción.

- Sueldo mensual: valor de referencia, o mensaje explícito de configuración ausente/restringida. Nulo no equivale a cero.
- Puntualidad/cuadre: se muestran únicamente montos de reglas `FIJO`. Tardanza muestra la regla `POR_MINUTO`. Otras fórmulas remiten a la ficha sin inventar un cálculo.
- Excepciones vigentes producen una advertencia; la tarjeta no liquida ni aplica ajustes.
- Jornada: horario configurado, días, tolerancia y refrigerio. El código de jornada virtual vigente se presenta como “Sin marcación obligatoria”; no se infiere esa condición desde una modalidad genérica.
- Cuentas: se conservan números enmascarados, cuenta principal y cantidad de cuentas vigentes.
- “Ficha laboral” y “Ver / Editar” respetan las capacidades y abren los flujos existentes. El estado sigue siendo editable en el formulario; se retira la edición inline propia de la tabla sustituida.

No se inventa una columna Área: el contrato agregado actual no la entrega. Tampoco se añaden botones de renuncia/inactivación con efectos no implementados o sin confirmación; el flujo laboral dedicado continúa pendiente.

Asistencia conserva los KPI y la tabla, reorganizando la cabecera en título/avatar, actualización de jornadas y tarjeta de archivo/horarios. “Subir Excel” queda junto a los filtros de “Asistencia por día”. La confirmación de archivo y la actualización de jornadas tienen fechas distintas; horarios mixtos, múltiples cargas, vacío y acceso restringido se comunican explícitamente.

Los estados de entrada/salida/día se traducen mediante un componente compartido de esta opción: A tiempo, Tarde, Sin entrada, Sin salida, Salida anticipada, No aplica, Revisar marcaciones y estados especiales. Un estado ausente se muestra como “Sin información”, no como una incidencia inventada. Colores semánticos y etiquetas aportan información sin depender únicamente del color. No se recalcula ninguna jornada ni importe.

## Validación

- 46 pruebas focalizadas aprobadas en seis archivos: contratos, pantallas, tarjetas y estados.
- TypeScript `tsc -p tsconfig.app.json --noEmit --pretty false`: aprobado.
- No se ejecutó `npm run build`, no se modificó SQL y no se escribió en ninguna base de datos.
- Las pruebas de tarjetas incluyen referencias no publicadas, permisos financieros, cuentas enmascaradas, fórmulas no fijas y jornada virtual. Las pruebas existentes siguen cubriendo carreras de consultas y cabecera filtrada.

No se declara paridad visual completa ni aceptación F1/F2: todavía falta inspección DOM en navegador con datos controlados de desarrollo, incluyendo resoluciones de escritorio/móvil, scroll de tabla y formularios. La base vacía no demuestra un recorrido operativo poblado.

## Pendientes del siguiente bloque

Preparar/autorizar los datos controlados de desarrollo y revisar por DOM las tarjetas, cabecera, estados, filtros y modales. Después completar historial/acciones laborales y las tareas de revisión en lote, sin publicar matrices o probar escrituras en producción.
