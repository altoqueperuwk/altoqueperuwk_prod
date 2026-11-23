# Matriz de brechas y decisiones de refactorización

## 1. Criterio

La prioridad no se basa únicamente en apariencia. Se evalúan cuatro factores:

- Familiaridad para el usuario legacy.
- Riesgo económico del flujo.
- Dependencia backend.
- Frecuencia de uso operativo.

Prioridades:

- **P0:** bloquea cálculos confiables o puede producir importes erróneos.
- **P1:** bloquea una prueba funcional reconocible por el cliente.
- **P2:** mejora control, eficiencia o paridad secundaria.

## 2. Matriz por opción

| Opción | Conservar | Refactorizar | Backend requerido | Prioridad |
|---|---|---|---|---|
| Resumen | Selector de periodo, estados, KPI financieros | Incorporar clientes nuevos, conversión, productividad, puntualidad, asistencia, metas por sede, ranking y enlaces a pendientes | RPC de resumen integral con alcance, periodo y sede; datos de cierre cuando esté cerrado | P1 |
| Colaboradores | Servicios CRUD, asignaciones, cuentas, drawer | Sustituir tabla principal por tarjetas legacy; acciones Renuncia/Inactivar/Ver-Editar; mostrar compensación y jornada sin abrir varias capas | Lectura agregada por tarjeta y acciones laborales auditables | P1 |
| Asistencia | Parser, importación, validación, solicitudes y KPI | Pestañas Resumen/Historial, encabezado del archivo, horario/tolerancia, selección masiva, columnas Entrada/Estado entrada/Salida/Estado salida | Resumen de carga, historial de correcciones, resolución por lote y estados separados | P1 |
| Evidencias | Ciclo genérico, adjuntos, aprobación y referencias | Pestañas Calificaciones, Llamadas, Referidos, Tarjetas y Otras; KPI y formulario propios por pestaña | Fachadas por categoría, validadores específicos y resumen por bandeja | P1 |
| Incidencias | Ciclo, descargo, referencias y auditoría | Separar Reportes de penalidad y Auditoría de pagos; tabs Recibidos/Enviados/Nuevo/Historial | Consultas específicas por origen y efectos vinculados bono/descuento | P1 |
| Liquidaciones | Motor, detalle, aprobaciones, pagos y reversas | Presentar como Sueldos: días pagables, tardanzas, penalidades, extras, sueldo, comisiones, total y estados de pago | Read model de sueldo mensual y pago por componente/lote | P0 |
| Cierres | Prevalidación, snapshots, reapertura y ajustes | Reordenar como legacy: estado y totales, pendientes antes de cerrar, resumen de dinero, detalle congelable; política avanzada secundaria | Prevalidación agrupada con enlaces a cada bloqueo y PDF del snapshot | P0 |
| Configuración | Vista operativa simple, versionado y modo avanzado | Igualar agrupación legacy; ocultar JSON/planes/conceptos; mostrar periodo de vigencia y ayudas simples | Fachada de parámetros operativos y guardado transaccional por borrador | P0 |
| Reportes | Seis consultas, tres formatos e historial | Entrada legacy General financiero/Por colaborador; KPI y gráficos similares; reportes avanzados secundarios | Resumen analítico consistente con snapshot y liquidación | P2 |

## 3. Brechas transversales

### 3.1 Contratos orientados a entidades

Muchas páginas componen su vista llamando a varias RPC genéricas. Esto aumenta estados de carga, errores parciales y conocimiento técnico en frontend.

Decisión: crear o ampliar fachadas RPC por pantalla que devuelvan `resumen`, `items`, `filtros` y `permisos_accion` en un contrato estable.

### 3.2 Permisos solo como acceso al menú

El menú está protegido, pero la interfaz todavía infiere acciones a partir del estado y espera que la RPC rechace operaciones no autorizadas.

Decisión: cada read model devolverá capacidades explícitas como `puede_crear`, `puede_aprobar`, `puede_pagar`, `puede_cerrar` y `puede_ver_totales`. El backend seguirá siendo la autoridad final.

### 3.3 Componentes excesivamente genéricos

`DataTable` y los popups comunes son útiles, pero no deben convertir todas las tareas en la misma pantalla.

Decisión: conservar los componentes compartidos y crear composiciones de dominio: `LegacyMetricCard`, `PeriodHeader`, `ApprovalTray`, `EmployeeCard`, `PayrollTable`, `CloseChecklist` y tabs de Evidencias/Incidencias.

### 3.4 Estado local y archivos grandes

Configuración supera las mil líneas y varias páginas concentran carga, filtros, transformación y acciones.

Decisión: separar hooks de consulta, adaptadores de DTO, secciones visuales y modales. Las rutas usarán carga diferida para reducir el bundle inicial.

### 3.5 Falta de pruebas por recorrido

La mayoría de los contratos existen, pero no hay pruebas frontend para los estados económicos ni recorridos completos.

Decisión: cubrir cada módulo con pruebas de transformación/estado y crear recorridos de integración para:

1. Usuario → colaborador → asignación.
2. Huellero → asistencia → corrección.
3. Evidencia/incidencia → aprobación.
4. Cálculo → revisión → pago.
5. Prevalidación → cierre → reporte.

## 4. Elementos que no se replicarán literalmente

- Eliminaciones físicas visibles del legacy: se reemplazan por anulación o regeneración auditada.
- Pago bancario real: la beta solo registra movimientos y comprobantes.
- Configuración técnica abierta a cualquier administrador: requiere permiso avanzado.
- Duplicación de módulos por cada concepto: los conceptos poco frecuentes permanecerán en “Otras evidencias”.
- Valores productivos tomados de capturas: solo se usan las reglas cerradas y semillas aprobadas para beta.

## 5. Criterio de paridad

Se considerará que una pantalla conversa con el legacy cuando el usuario pueda:

1. Reconocer el nombre y propósito sin explicación técnica.
2. Encontrar filtros y KPI en el mismo orden mental.
3. Ejecutar la tarea principal con igual o menor cantidad de pasos.
4. Ver el efecto económico antes de confirmar.
5. Acceder al detalle técnico únicamente cuando lo necesite.

La paridad no exige copiar píxeles; exige conservar jerarquía, lenguaje, densidad, orden y acciones conocidas.
