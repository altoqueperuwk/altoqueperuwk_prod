# Dashboard: de dónde nace cada Bono o Penalidad

Propuesta para mejorar el cuadro de resumen del Dashboard (`/compensaciones/resumen`). Hoy cada fila dice *qué* es (Concepto, Detalle) pero no *de dónde nace* ni *cómo se calculó*. Basado en el Esquema 12 y en "Todos los Registros" del legacy.

## 1. Qué hace el legacy en "Todos los Registros"

Una fila = **un hecho del cliente** (un Registro o una Operación). Muestra el origen, no el dinero.

| Columna legacy | Qué responde |
|---|---|
| Cliente · DNI | ¿De qué cliente nace? |
| Atención al cliente | ¿Qué colaborador lo atendió? |
| Tipo | ¿Fue un Registro o una Operación? |
| Modalidad · Plataforma | ¿Virtual o presencial, por qué canal (Web)? |
| Fecha · Subido | ¿Cuándo ocurrió y cuándo se cargó? |
| Estado | ¿En qué día de la ventana de 7 días está? (Día 0, Día 6, Expirado, Duplicado) |
| Aprobación | ¿Aún sin validar, Pendiente de aprobación, Validado, Rechazado? |
| Notas · Editar | Observaciones y corrección |

**Lo que el legacy no responde:** cuánto genera ese hecho, qué regla del esquema lo convierte en bono o penalidad y quién lo debe validar.

## 2. Lo que debe responder el nuevo cuadro

| Pregunta del usuario | Dato que se muestra | ¿Existe hoy? |
|---|---|---|
| ¿Qué me suma o me resta? | Concepto · Tipo · Monto | Sí |
| ¿De qué hecho nace? | **Origen**: cliente, DNI, operación, colaborador, minutos de tardanza, etc. | Parcial (texto en Detalle) |
| ¿Por qué esa regla? | **Regla**: la condición del esquema (ej. "opera dentro de 7 días") | No |
| ¿Cómo se calculó? | **Cálculo**: cantidad × tarifa (ej. 12 min × S/ 0.70) | No |
| ¿En qué va? | Estado: Pendiente, Aprobado, Rechazado | Sí |
| ¿Quién decide? | **Valida**: Jefe, Pagos, Facturación, Gerencia o Automático | No |
| ¿Dónde lo veo completo? | **Ir al origen**: enlace al módulo (Atenciones, Calificaciones, Asistencia…) | No |

## 3. Origen de cada Bono y Penalidad (según el Esquema 12)

| Concepto del esquema | Tipo | Nace de | Módulo de origen | Cálculo | Valida |
|---|---|---|---|---|---|
| Bono Puntualidad y disciplina | Bono | Asistencia del mes sin tardanza, indisciplina ni falta de uniforme | Asistencia | Monto fijo del cargo | Automático al cierre |
| Bono Colaborador del mes | Bono | Ranking del mes (atenciones o calificaciones 4–5) | Calificaciones | Monto fijo | Administración |
| Bono por Propuesta de Innovación | Bono | Idea aprobada e implementada | Evidencias | Monto fijo S/ 50 | Gerencia |
| Seguridad tarjeta | Bono | Tarjeta de tercero detectada | Tarjetas erróneas | S/ 10 por tarjeta | Jefe |
| Meta de Sede (SafetyPay) | Bono | Sede alcanza la meta del mes y cumple el candado de calidad | SafetyPay | Monto fijo S/ 200 | Automático al cierre |
| Bono Liderazgo | Bono | Cada subordinado que gana Puntualidad y disciplina | Liderazgo | S/ 30 × subordinados | Automático al cierre |
| Registro Nuevo y efectivización | Bono | Cliente nuevo que opera dentro de 7 días | Atenciones | Cantidad × tarifa del cargo | Jefe |
| Atención Presencial Calificada | Bono | Atención con calificación 4 o 5 estrellas | Calificaciones | S/ 2.00 por atención | Jefe |
| Llamada / Contacto | Bono | Llamada entrante contestada | Llamadas | S/ 0.20 por llamada | Jefe |
| Referido | Bono | Efectivización de un referido (1 %) | Referidos | 0.40 % del monto efectivizado | Administración |
| TikTok Live | Bono | Cliente registrado en Live que opera en 7 días | Atenciones | Cantidad × tarifa | Jefe |
| Comisión de Auditoría Activa | Bono | Error de equipo que el Jefe detecta antes de que escale | Auditoría activa | S/ 1.00 por error | Facturación |
| Detección Error Pago / Operación Extra | Bono | Error o operación real no registrada hallada | Auditoría activa | S/ 20.00 · S/ 0.20 | Gerencia |
| Cuadre perfecto | Bono | Cierre diario sin descuadre | Control de Pagos | Monto fijo del cargo | Jefe de Pagos |
| Bono por Video Viral / Recuperación | Bono | Métricas del video · cliente inactivo que vuelve | Marketing | S/ 50 · S/ 5 | Marketing |
| Tardanza | Penalidad | Entrada después de la tolerancia | Asistencia | Minutos × tarifa por minuto | Automático |
| Falta de Uniforme | Penalidad | Día sin uniforme tras perder el bono mensual | Incidencias | Días × tarifa | Jefe |
| Indisciplina Recurrente Activa | Penalidad | Incidencia en cámaras o auditoría | Incidencias | S/ 15 por incidencia | Jefe |
| Error de Datos · Mal Flujo · Abandono · Proceso al aire · Registro manual | Penalidad | Hallazgo detectado por Facturación, Pagos o Jefe | Incidencias | S/ 2.00 por hallazgo | Quien lo detecta y el Jefe |
| Error Supervisión · Abandono solidario | Penalidad | Error del equipo que pasó el filtro del Jefe | Incidencias | S/ 2.00 por error | Facturación |
| Queja Tardía / Omisión de reporte | Penalidad | Queja antigua que llegó a Gerencia | Incidencias | S/ 50.00 | Gerencia |
| Descuadre · Cierre incompleto · Retraso de vouchers | Penalidad | Discrepancia entre Excel y banco, o cierre tardío | Control de Pagos | Monto fijo del cargo | Jefe de Pagos |
| Error de Pago Crítico | Penalidad | Error de ejecución detectado por Facturación | Incidencias | 100 %, mínimo S/ 40 | Facturación |
| Error en cuadro de comisiones | Penalidad | Errores en reportes administrativos | Cierres | 30 % · 60 % · 90 % | Administración |

## 4. Datos de ejemplo (Jefe de Sede, noviembre)

Mismos 10 registros para comparar las cuatro opciones.

| Fecha | Concepto | Tipo | Origen | Cálculo | Valida | Estado | Monto |
|---|---|---|---|---|---|---|---|
| 18/11 | Registro Nuevo | Bono | Jean Pierre Barrios · 72001725 · opera el día 2 | 1 × S/ 0.30 | Jefe | Aprobado | + S/ 0.30 |
| 17/11 | Atención Presencial Calificada | Bono | Rosa Medina · 5 estrellas · ATC Vanessa Fernandez | 1 × S/ 2.00 | Jefe | Aprobado | + S/ 2.00 |
| 16/11 | Tardanza | Penalidad | Entrada 09:12 (tolerancia hasta 09:05) | 12 min × S/ 0.70 | Automático | Aprobado | − S/ 8.40 |
| 15/11 | Error Supervisión | Penalidad | Facturación halló error de Valeria Lopez · op. A-48213 | 1 × S/ 2.00 | Facturación | Pendiente | − S/ 2.00 |
| 15/11 | Bono Liderazgo | Bono | Mariana Crisanto ganó Puntualidad y disciplina | 1 × S/ 30.00 | Automático | Pendiente | + S/ 30.00 |
| 14/11 | Referido | Bono | Cliente Carlos Rojas · efectivizó S/ 5,000 | 0.40 % × S/ 5,000 | Administración | Aprobado | + S/ 20.00 |
| 12/11 | Llamada / Contacto | Bono | Llamada de 47429230 vía Pancake | 1 × S/ 0.20 | Jefe | Aprobado | + S/ 0.20 |
| 10/11 | Abandono Chat (solidario) | Penalidad | Chat de Tomás Godoy sin respuesta 24 min | 1 × S/ 2.00 | Gerencia | Rechazado | S/ 0.00 |
| 05/11 | Falta de Uniforme | Penalidad | Sin polo corporativo (cámaras) | 1 × S/ 20.00 | Jefe | Aprobado | − S/ 20.00 |
| 01/11 | Bono Puntualidad y disciplina | Bono | Mes en curso: 1 tardanza registrada | Monto fijo S/ 70.00 | Automático | Pendiente | S/ 70.00 (si se mantiene) |

## 5. Opciones de implementación

| | A. Tabla plana ampliada | B. Tabla con fila expandible | C. Agrupada por concepto | D. Panel lateral |
|---|---|---|---|---|
| Qué es | Más columnas: Origen, Cálculo, Valida | Pocas columnas y detalle al desplegar | Una sección por concepto con subtotal | Clic en la fila abre una ficha |
| Columnas visibles | 9 | 6 | 5 por grupo | 6 |
| Responde "de dónde nace" | Sí, siempre visible | Sí, al desplegar | Sí | Sí |
| Responde "cómo se calculó" | Sí | Sí | Sí | Sí |
| Lectura rápida del total | Media | Buena | Excelente (subtotales) | Buena |
| Ancho en pantalla | Alto (se corta en laptop) | Bajo | Medio | Bajo |
| Familiar para quien viene del legacy | Muy | Media | Poca | Media |
| Complejidad de implementación | Baja | Media | Media | Alta |
| Datos nuevos del servidor | Origen, Cálculo y Valida | Origen, Cálculo, Valida y línea de tiempo | Ninguno nuevo | Origen, Cálculo, Valida y línea de tiempo |

## 6. Recomendación

**B + filtro por concepto del cuadro de resumen**, entregada en dos fases:

1. **Fase 1 (sin cambios de servidor):** fila expandible que muestra el Detalle ya existente ordenado en tres bloques (Origen, Regla, Cálculo) a partir de los datos que hoy devuelve el cálculo, más el enlace "Ir al origen" por concepto. Los KPI del resumen (Bonos, Penalidades, Neto, Pendientes) filtran la tabla.
2. **Fase 2 (con servidor):** agregar a cada registro los campos estructurados `origen`, `cantidad`, `tarifa`, `valida` y `modulo` en la función del Dashboard, de modo que Origen y Cálculo dejen de ser texto.

Motivo: mantiene la tabla limpia (6 columnas, igual que hoy), responde "de dónde nace" y "cómo se calculó" sin saturar el ancho, y evita el desborde horizontal que se ve en el legacy (Todos los Registros necesita desplazarse para ver Plataforma, Subido y Notas).

## 7. Decisiones pendientes

1. ¿Se aprueba la opción B?
2. ¿Se incluye la columna **Valida** (quién decide) en la vista principal o solo dentro del detalle?
3. ¿La Fase 2 requiere un SQL nuevo (139) en desarrollo? Se haría con las mismas reglas de seguridad del SQL 138.

## 8. Decisión final (reemplaza la opción B)

El desplegable resultó más complejo que útil. Se eliminó. El Dashboard queda plano y sin pasos extra:

| Fecha | Concepto | Tipo | **Origen** | Detalle | Estado | Monto | **Acciones** |
|---|---|---|---|---|---|---|---|

- **Origen:** la opción de Compensaciones donde vive el registro (Llamadas, Asistencia, Incidencias…).
- **Acciones:** flecha "Ver en <Origen>" que redirige a esa opción. Si el concepto no tiene opción de destino, queda el detalle interno o el expediente.
- **Concepto:** la regla del Esquema 12 aparece como ayuda al pasar el cursor.
- **Alcance:** solo Atención al cliente y Jefe de sede (`shared/compensacion-origen.ts`). Facturación, Marketing y Pagos se agregan cuando se definan sus rutas.
- **SQL 139:** descartado y revertido en desarrollo (el Dashboard vuelve al SQL138); no hace falta cambio de servidor.
