# Estrategia de beta por inferencia y paridad con producción

Fecha: 2026-09-30

## 1. Decisión de producto

La beta debe conservar la forma de trabajo que el cliente ya conoce. No se presentará como un sistema conceptual completamente nuevo, aunque internamente use el nuevo backend de compensaciones.

Principio rector:

> Misma distribución mental y visual de producción; mejor trazabilidad interna; automatización según las reglas cerradas para la beta.

Esto permite inferir una parte importante del comportamiento sin interrumpir continuamente al cliente y reduce el riesgo de que se pierda durante las pruebas.

## 2. Qué se implementa directamente por inferencia

Se considera seguro inferir:

- Estructura de páginas, encabezados, tarjetas, filtros, tablas, badges y modales observados.
- Nombres operativos que el usuario ya reconoce.
- Separación mensual de datos y selector de periodo.
- Estados visibles como pendiente, aprobado, rechazado, pagado, cerrado y reabierto.
- Flujo de alta → revisión → aprobación/rechazo → liquidación → pago → cierre.
- Sueldo base y valores por cargo cerrados para la beta.
- Horario general, turnos part-time, tolerancia y exclusión de marcación del personal virtual ya aclarados.
- Cálculos básicos que la producción muestra de manera verificable: asistencia, tardanza, horas extra, sueldo, comisiones unitarias, descuentos, total y estados de pago.
- Filtros de búsqueda, sede, equipo, estado, fecha y mes.
- Descarga de reportes y consulta de historial como capacidades de lectura.

Estas inferencias deben configurarse con datos de desarrollo y nunca copiando información personal o importes individuales de las capturas.

## 3. Qué se implementa como ajuste manual

Cuando ESQUEMA 9 menciona un concepto pero no define una fórmula completa, la beta no debe inventar una automatización. Se manejará como concepto manual tipado:

- Bono por innovación.
- Colaborador del mes.
- Bono por video viral.
- Recuperación de cliente inactivo.
- Incidencias disciplinarias sin integración automática.
- Error crítico de pago y sus cuotas administrables según la deuda aprobada.
- Penalidad escalonada 30%/60%/90%: para la beta se aplican los tramos cerrados de 1, 2 y 3 o más errores aprobados.
- Ajustes extraordinarios autorizados por Gerencia.

Todo ajuste manual debe exigir:

1. Concepto.
2. Importe o porcentaje.
3. Periodo afectado.
4. Colaborador.
5. Motivo.
6. Evidencia o referencia opcional/obligatoria según el concepto.
7. Usuario que registra.
8. Usuario que aprueba.
9. Estado y fechas.

El objetivo es que el cliente pueda reproducir hoy su cálculo, aunque una regla avanzada todavía no esté automatizada.

## 4. Tratamiento de decisiones de alto impacto

La construcción no se detiene por decisiones económicas complejas. Para la beta se aplican estas protecciones:

- Los porcentajes utilizan las bases cerradas en la matriz de decisiones.
- Dos sanciones sobre el mismo hecho se registran como conceptos relacionados y se evita duplicar la misma penalidad.
- El error crítico crea deuda y cuotas administrables; no descuenta silenciosamente todo en un solo mes.
- La pérdida total de comisiones exige incidencia de fraude aprobada por Administración.
- Nadie aprueba su propio evento; Administración resuelve casos del jefe, fraude, reapertura y cierre.
- La reapertura conserva snapshot anterior y motivo.
- No existe integración con pagos bancarios reales durante la beta.
- Toda regla no automatizable utiliza un ajuste manual auditable.

Las diferencias señaladas por el cliente se recopilarán durante las pruebas iniciales como cambios de versión, retiro de reglas o refactorización.

## 5. Distribución funcional propuesta

```text
Compensaciones
├── Resumen
├── Colaboradores
├── Asistencia
├── Evidencias
├── Incidencias
├── Liquidaciones
├── Cierres
├── Configuración
└── Reportes
```

La estructura no copia literalmente los grupos GENERAL/PERSONAL/OPERACIONES/CONTROL/SISTEMA, pero cada opción debe conservar dentro de su contenido el patrón visual equivalente de producción.

### 5.1 Resumen

Referencia visual: Dashboard, Estadísticas y parte superior de Reportes.

Distribución:

1. Encabezado con usuario, rol/sede y periodo.
2. Avisos prioritarios con acceso a pendientes.
3. KPI de liquidación, evidencias pendientes, incidencias y cierre.
4. Metas/progreso por sede.
5. Rankings y productividad.
6. Tablas resumen por sede y colaborador.

Para la beta, los KPI deben enlazar a la bandeja filtrada correspondiente. Los rankings generarán una propuesta de bono con los criterios de desempate cerrados; Administración la aprobará antes de liquidarla.

### 5.2 Colaboradores

Referencia visual: tarjetas de Colaboradores y su modal Ver/Editar.

Se conserva:

- Búsqueda y filtros superiores.
- Tarjetas con identidad, información laboral, compensación, jornada y cuentas.
- Acciones Registrar renuncia, Inactivar y Ver/Editar.
- Modal grande con desplazamiento vertical.

Se añade sin alterar la familiaridad:

- Vigencia de cargo, sede, sueldo y jornada.
- Modalidad presencial/remota.
- Historial de cambios laborales.
- Cartera bancaria operativa cuando aplique a Pagos.

Los campos avanzados pueden ir en bloques plegables dentro del mismo modal.

### 5.3 Asistencia

Referencia visual: Control de Asistencia de producción.

Se replica casi directamente:

- Cabecera de archivo importado, fecha, horario y tolerancia.
- Pestañas Resumen e Historial.
- KPI de integrantes, tardanzas, faltas y días completos.
- Solicitudes pendientes y aprobación individual/masiva.
- Tabla diaria con los mismos estados y filtros.
- Modal Editar asistencia.

Se añade:

- Selección de jornada aplicable.
- Identificación de personal que no marca.
- Calendario/feriado/descanso.
- Advertencia cuando una corrección cambia una liquidación calculada.

### 5.4 Evidencias

Referencia visual: Calificaciones, Llamadas, Tarjetas erróneas, Referidos y registros operativos.

Pestañas recomendadas:

```text
Calificaciones | Llamadas | Referidos | Tarjetas | Operaciones | Otras evidencias
```

Cada pestaña mantiene el patrón conocido:

1. KPI pendiente/aprobado/rechazado.
2. Formulario de alta o importación cuando corresponda.
3. Filtros.
4. Tabla.
5. Acciones Aprobar/Rechazar/Editar.

“Otras evidencias” permite cargar los conceptos todavía manuales sin crear una pantalla nueva por cada bono del esquema.

### 5.5 Incidencias

Referencia visual: Reportes de penalidad y Auditoría de pagos.

Pestañas recomendadas:

```text
Recibidas | Enviadas | Nueva incidencia | Auditoría de pagos | Historial
```

Se conserva el flujo entre sedes y se amplía el tipo de incidencia para incluir uniforme, indisciplina, descuadre, vouchers, cierre incompleto, fraude y error crítico.

En la beta, las sanciones complejas se calculan como propuesta y requieren aprobación. Nunca deben descontarse silenciosamente.

### 5.6 Liquidaciones

Referencia visual: Sueldos y modal Detalle de sueldo.

Se conserva:

- Mes visible y estado abierto/cerrado.
- Búsqueda, filtros y descarga.
- Tabla con días, tardanzas, descuentos, sueldo, comisiones, total y estado.
- Modal con resumen, desglose de sueldo, desglose de comisiones y cálculo diario.
- Estado separado de sueldo y comisiones.

Se añade:

- Estado Borrador → Calculada → Observada → Aprobada → Pagada.
- Referencia de regla/evidencia en cada línea.
- Ajustes manuales auditables.
- Cuotas y saldos pendientes.
- Recalcular sin alterar periodos cerrados.

“Borrar mes” no debe replicarse como eliminación física. Debe sustituirse por regenerar borrador o anular liquidación con historial.

### 5.7 Cierres

Referencia visual: Cierre mensual.

Se conserva:

- Selector de mes.
- Estado y totales.
- Pendientes antes de cerrar.
- Resumen de dinero.
- Detalle congelable.
- Historial de cierres.

Se añade:

- Checklist explícito.
- Aprobadores y fechas.
- Motivo de reapertura.
- Comparación antes/después.
- Bloqueo de recalcular con reglas nuevas.

Para la beta se utilizará un único aprobador final de Administración, dejando trazabilidad y capacidad de agregar doble aprobación mediante configuración posterior.

### 5.8 Configuración

Referencia visual: Administración de producción.

Debe permanecer como una sola página vertical con tarjetas agrupadas, porque es el patrón conocido por el usuario. No se debe exponer inicialmente una matriz técnica de planes, condiciones y fórmulas.

Grupos visibles:

1. Parámetros generales de pago.
2. Bonos de jefatura y SafetyPay.
3. Tarjetas comerciales/referidos.
4. Metas por sede.
5. Valores por cargo.
6. Jornadas y tolerancia.
7. Penalidades.
8. Parámetros de cierre.

Comportamiento recomendado:

- Edición directa de valores simples.
- Un botón principal Guardar parámetros.
- Ayuda breve bajo cada grupo.
- Indicador del periodo desde el que aplicará el cambio.
- Sección “Configuración avanzada” plegada para condiciones especiales.
- Los cambios nunca modifican meses cerrados.

### 5.9 Reportes

Referencia visual: Reportes de producción.

Se conserva:

- Panel de selección de tipo, mes y sede.
- Totales de solo lectura.
- Descarga PDF.
- KPI operativos.
- Gráficos de distribución.
- Tablas por sede y colaborador.

Se añade progresivamente:

- Reporte de conceptos por colaborador.
- Reporte de ajustes manuales.
- Reporte de incidencias/descuentos.
- Reporte de saldos y cuotas.
- Conciliación entre calculado, aprobado y pagado.

## 6. Estados sugeridos para la beta

### Evidencias e incidencias

```text
BORRADOR → PENDIENTE → APROBADO / RECHAZADO → APLICADO
```

### Liquidación

```text
BORRADOR → CALCULADA → OBSERVADA → APROBADA → PAGADA → CERRADA
```

### Ajuste posterior

```text
SOLICITADO → APROBADO → APLICADO EN REAPERTURA O PERIODO SIGUIENTE
```

Los nombres que se muestren al usuario pueden conservar el lenguaje simple de producción; los estados internos aportan control técnico.

## 7. Política de cálculo inferido

Para cada concepto se aplicará este orden:

1. Regla cerrada en la matriz de decisiones de beta.
2. Configuración vigente del periodo.
3. Evidencia aprobada.
4. Cálculo automático cuando todos los datos estén disponibles.
5. Propuesta manual pendiente cuando falte una condición.
6. Exclusión del cálculo cuando no exista monto ni criterio confiable.

Nunca se debe convertir ausencia de información en monto cero silencioso. Debe mostrarse como “requiere ajuste” o “no aplicable”. Los conceptos manuales permanecen fuera del total hasta ser aprobados.

## 8. Controles de seguridad para pruebas del cliente

- Usar exclusivamente el entorno de desarrollo/beta.
- Mostrar claramente el periodo y si es simulación.
- Precargar las reglas cerradas para la beta, nunca datos personales tomados de capturas.
- Permitir recalcular borradores.
- Registrar toda aprobación, rechazo y ajuste.
- Pedir confirmación en pago, cierre, reapertura, eliminación lógica e importación masiva.
- No conectar todavía una acción de “Marcar pagado” con un banco real.
- Incluir datos de prueba que recorran tardanza, horas extra, part-time, bonos, penalidades y cuotas.

## 9. Criterio de aceptación de la beta

La beta estará lista para mostrarse cuando el cliente pueda ejecutar sin capacitación extensa este recorrido:

1. Reconocer el menú y la distribución visual.
2. Encontrar un colaborador y revisar su configuración.
3. Importar una asistencia de prueba y corregir una marcación.
4. Aprobar evidencias e incidencias de prueba.
5. Calcular una liquidación y comprender cada línea.
6. Agregar un bono o descuento excepcional con motivo.
7. Marcar componentes pagados en simulación.
8. Ver bloqueos y cerrar un mes de prueba.
9. Descargar un reporte y verificar sus totales.

Si el usuario completa este recorrido reconociendo el patrón de producción, la inferencia habrá cumplido su objetivo. Sus observaciones posteriores se procesarán como resultados de prueba, sin reabrir una fase previa de levantamiento.

Las fórmulas, valores y aprobaciones definitivas de la beta están en [Decisiones cerradas para la beta](10_decisiones_cerradas_beta.md).
