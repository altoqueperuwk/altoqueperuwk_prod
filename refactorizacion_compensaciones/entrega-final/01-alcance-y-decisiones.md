# 01 · Alcance y decisiones

## Qué se entrega

Un sistema de **bonos, comisiones y penalidades** del ESQUEMA 12, calculado sobre los datos del sistema de operaciones y la base de clientes. Incluye aplicación web, backend (funciones SQL y RPC) y frontend.

- 26 opciones de pantalla, repartidas entre 5 perfiles del esquema y Administración (hoja *Opciones entregadas* del Excel final).
- 39 conceptos distintos del esquema (109 concepto × perfil).
- Una pantalla nueva para el administrador: **Bonos del mes por colaborador**.

## Qué sale

| Sale | Motivo |
| --- | --- |
| Asistencia (marcaciones, huellero, correcciones, solicitudes) | El legacy ya lee la API de asistencia |
| Sueldos, liquidaciones, cierre mensual y ajustes de sueldo | Fuera del producto |
| Bono Puntualidad y Disciplina (8 perfiles) | Depende de asistencia; lo resuelve el legacy |
| Tardanza por minuto (7 perfiles) | Depende de asistencia |
| Bono Liderazgo | Se paga por subordinado con bono de puntualidad; lo resuelve el legacy |
| Sueldo base, jornada y cuentas de depósito | Son datos de sueldo |

## Decisiones tomadas

1. **Error en cuadro de comisiones (5 cargos):** el administrador aplica el descuento en bloques de 30/60/90% sobre los bonos acumulados del mes.
2. **Tolerancia Cero Digital:** el administrador aplica el descuento total desde la misma pantalla.
3. **Meta de Área:** solo cuenta con operaciones SafetyPay.
4. **Colaborador del mes:** se queda. El administrador confirma el requisito de puntualidad al aprobar el reporte, con la asistencia del legacy.
5. **Falta de Uniforme e Indisciplina (ATC):** se quedan; son registros propios. La condición "una vez perdido el bono" la confirma el administrador.
6. **Respaldo:** se elimina directamente, sin rama de respaldo. Los `.sql` se mueven a una carpeta de respaldo (documento 04).
7. **Producción:** Compensaciones no está aceptado en producción, por lo que el despliegue usa un baseline consolidado y no los 136 archivos incrementales.

## Preguntas abiertas

| N° | Pregunta | Quién | Impacto |
| --- | --- | --- | --- |
| 1 | ¿Sobre qué importe se aplica el %: bonos y comisiones brutos del mes, o también se netean las penalidades fijas? | Usuario | Fórmula de la pantalla nueva |
| 2 | ¿Si coinciden descuento por bloques y descuento total, gana el total? | Usuario | Regla de la pantalla nueva |
| 3 | ¿El reporte confirmado se puede reabrir? ¿Quién? | Usuario | Estados del reporte |
| 4 | ¿Los reportes siguen exportando a Excel/PDF o solo en pantalla? | Usuario | Se conserva o no `tb_compensacion_exportacion` |
| 5 | ¿El periodo mensual (`tb_compensacion_periodo`) se queda? | Fase 0 | Depende de si el motor lo usa |
| 6 | ¿"Bono automático", "Evidencias" y "Adjudicación Pancake" se quedan tal cual? | Usuario | Hoy están en el Excel como se mantienen |
| 7 | ¿Cómo se entrega el total del mes al legacy (reporte descargable, endpoint o ambos)? | Usuario | Punto de integración |

## Fuera de este plan

Operaciones, Pago Deuda, POS, Link de pago y bancos no se modifican. Solo se conservan los puntos donde Compensaciones los lee.
