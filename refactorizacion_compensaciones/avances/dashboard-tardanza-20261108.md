# Dashboard personal: detalle de tardanzas — 08/11/2026

## Corrección

La cantidad del concepto PENALIDAD_TARDANZA expresa minutos, no número de asistencias: el resumen ahora muestra la unidad min. El popup específico utiliza DataTable compacta con Fecha, Entrada Programada, Entrada Real, Tardanza, Pen. por Min. Tarde y Descuento. Elimina del detalle de este concepto las columnas genéricas de clientes/operaciones. Conserva filtros y paginación remotos, carga/error/reintento y alcance propio. Usa cabecera/pie compartidos y tokens de Compensaciones UI. Los demás conceptos conservan su presentación.

La proyección anterior omitía datos_origen.fecha y asignaba a las líneas de asistencia la fecha de inicio del mes. SQL108 actualiza únicamente f_private_compensacion_mis_bonos_datos, basado en SQL107: proyecta la fecha diaria antes del filtrado y añade solamente marcaciones propias, minutos e importe del motor y tarifa. SEGUIMIENTO consulta la jornada solo si pertenece al colaborador del contexto. LIQUIDADO conserva fecha, tarifa y horas disponibles en el snapshot, sin sustituirlas por marcaciones actuales; si no hay horas históricas se muestran vacías. No expone snapshots completos ni datos financieros de terceros. No cambia cálculos, tarifas, permisos, tablas o registros de asistencia.

## Verificación e instalación

- scripts/dashboard-tardanza-development.cjs compara las versiones antes de instalar. Sin --apply prueba en transacción revertida; --apply instala solo SQL108 en desarrollo con respaldo de la función previa. COMPENSACION_TEST_DOCUMENTO permite dirigir el fixture a un documento sin dejar datos personales en el script.
- Seis comprobaciones SQL aprobadas: conciliación cantidad/importe, fechas/horas propias, filtro diario idéntico, paginación, snapshot liquidado y rechazo de marcaciones ajenas. Las pruebas se revierten. El caso revisado concilia tres jornadas, 44 minutos y S/22.00.
- 32 pruebas frontend aprobadas entre bonos-descuentos-page y bonos-descuentos.service. La nueva prueba verifica min, fechas, horas en Lima y guiones para horarios ausentes. npm run build correcto; aviso habitual de tamaño de bundle.
- Instalado solo en desarrollo: refactorizacion_compensaciones/ejecuciones/dashboard-tardanza-2026-11-08T05-33-20-302Z contiene función previa y recibo sin identidad personal. No se actualizó asistencia ni liquidación, ni se ejecutaron acciones económicas.
- UI local verificada con el usuario activo: tabla de tres jornadas y totales conciliados. Captura: tmp/dashboard-detalle-tardanzas.png. Producción pendiente de SQL108 después de SQL107; la consulta DROP final es informativa.
