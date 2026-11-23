# 02 · Diccionario Aprobado

17/11/2026. El usuario aprobó la opción 1: **distinguir cada etapa**. Después aprobó conservar **Válida (verde)** y **Liberada (gris)** para atribuciones, explicando que Liberada permite reutilizar la atribución y no implica rechazo. Se implementa en `compensacion-estados.ts`, sin cambiar los códigos del servidor. Ver [inventario](02-inventario-estados.md) y [verificación](02-verificacion-estados.md).

## Opciones

1. **Distinguir cada etapa (recomendado):** usar la tabla siguiente; separar «Por aprobar», «En revisión», «Pago parcial» y «Pagado» evita confundir revisión con dinero recibido.
2. **Simplificar los pendientes:** mantener la tabla, pero mostrar «Pendiente» para los pendientes de aprobación, revisión, cálculo e implementación fuera de Registro Nuevo. El paso concreto iría en el tooltip. Registro Nuevo conserva siempre lo ya aprobado.

La aprobación de una opción autoriza textos y tonos de esta propuesta, no cambios de reglas, cálculos, permisos ni eliminación de columnas. Si aparece un código con otro significado durante el cruce de RPC, se presenta antes de incorporarlo.

## Aprobación, Registros y Consecuencias

El dominio define el significado: un mismo código no tiene que comunicar lo mismo en aprobación, asistencia y pagos.

| Dominio / contexto                           | Valor crudo                                                  | Texto propuesto | Tono  |
| -------------------------------------------- | ------------------------------------------------------------ | --------------- | ----- |
| Registro aún no enviado                      | `BORRADOR`                                                   | Borrador        | Gris  |
| Aprobación de registros, bonos y penalidades | `PENDIENTE`, `PENDIENTE_APROBACION`                          | Por aprobar     | Ámbar |
| Revisión                                     | `EN_REVISION`, `REQUIERE_REVISION`, `OBSERVADO`, `OBSERVADA` | En revisión     | Ámbar |
| Aprobación favorable                         | `APROBADO`, `APROBADA`, `VALIDADO`                           | Aprobado        | Verde |
| Aprobación desfavorable                      | `RECHAZADO`, `RECHAZADA`                                     | Rechazado       | Rojo  |
| Cancelación                                  | `ANULADO`, `ANULADA`                                         | Anulado         | Gris  |
| Evento ya incorporado a liquidación          | `LIQUIDADO`                                                  | Liquidado       | Verde |
| Corrección de hallazgo pendiente             | `PENDIENTE`                                                  | Pendiente       | Ámbar |
| Corrección de hallazgo registrada            | `CORREGIDO`                                                  | Corregido       | Verde |
| Ajuste incorporado                           | `APLICADO`                                                   | Aplicado        | Verde |

«Liquidado» no significa «Pagado». Cada consecuencia del hallazgo conserva su aprobación independiente. «Corregido» tampoco aprueba su comisión ni penalidades.

## Operación, Comisión y Registro Nuevo

Estas reglas conservan las decisiones de la sección 4 del contexto maestro.

| Dominio / contexto           | Valor crudo / condición                                                       | Texto propuesto    | Tono      |
| ---------------------------- | ----------------------------------------------------------------------------- | ------------------ | --------- |
| Estado de operación          | Sin operación                                                                 | Vacío              | Sin badge |
| Estado de operación          | `PAGADO`                                                                      | Pagado             | Verde     |
| Estado de operación          | Cualquier otro valor con operación existente                                  | Pendiente          | Ámbar     |
| Aprobación de Registro Nuevo | `APROBADO`                                                                    | Aprobado           | Verde     |
| Aprobación de Registro Nuevo | `RECHAZADO`                                                                   | Rechazado          | Rojo      |
| Aprobación de Registro Nuevo | `NO_ELEGIBLE`, `REQUIERE_REVISION`, `PENDIENTE_APROBACION`, nulo u otro valor | Por aprobar        | Ámbar     |
| Comisión de Registro Nuevo   | Importe presente según contrato actual                                        | Importe monetario  | Verde     |
| Comisión de Registro Nuevo   | Sin importe, aprobación no rechazada                                          | Pendiente          | Gris      |
| Comisión de Registro Nuevo   | Sin importe y aprobación rechazada                                            | No aplica          | Gris      |
| Identificación de operación  | Sin operación vinculada                                                       | Pendiente          | Gris      |
| Datos de canal y servicio    | General, TikTok LIVE, Referido, POS y demás servicios                         | Nombre normalizado | Gris      |

La excepción «cualquier otro valor de operación → Pendiente» se mantiene en Registro Nuevo; no se usa para ocultar un pago parcial en Liquidaciones. El monto de comisión no se fabrica ni recalcula en el cliente.

## Seguimiento de Elegibilidad y Bonos

| Dominio / contexto                  | Valor crudo                                                                                               | Texto propuesto   | Tono  |
| ----------------------------------- | --------------------------------------------------------------------------------------------------------- | ----------------- | ----- |
| Espera de operación                 | `ESPERANDO_OPERACION`, `ESPERANDO`                                                                        | Sin operación     | Ámbar |
| Operación por completar             | `OPERACION_PENDIENTE`                                                                                     | Pendiente         | Ámbar |
| Coincidencia de referido encontrada | `ENCONTRADO`                                                                                              | Por aprobar       | Ámbar |
| Datos o coincidencias por revisar   | `AMBIGUO`, `REQUIERE_DATOS`                                                                               | En revisión       | Ámbar |
| Plazo incumplido                    | `VENCIDO`                                                                                                 | Plazo vencido     | Rojo  |
| Cumple requisitos de bono           | `ELEGIBLE`, `HABILITADO`, `BONO_HABILITADO`                                                               | Cumple            | Verde |
| Incumple requisitos de bono         | `NO_ELEGIBLE`, `BLOQUEADO`, `PERDIDO`                                                                     | No cumple         | Rojo  |
| Resultado aún sujeto a confirmación | `PROVISIONAL`                                                                                             | Provisional       | Ámbar |
| Implementación por confirmar        | `EN_IMPLEMENTACION`                                                                                       | En implementación | Ámbar |
| Revisión de chats por resolver      | `PENDIENTE_REVISION_CHATS`                                                                                | En revisión       | Ámbar |
| Evaluación o meta pendiente         | `POR_EVALUAR`, `META_PENDIENTE`, `FUENTE_PENDIENTE`, `SIN_DATOS`, `SIN_TARIFA`, `SIN_META`, `SIN_PERIODO` | Pendiente         | Ámbar |
| No corresponde al concepto          | `NO_APLICA`                                                                                               | No aplica         | Gris  |
| Bono puntualidad conservado         | `CONSERVA`                                                                                                | Conserva          | Verde |
| Marcaciones por revisar             | `REVISAR`                                                                                                 | En revisión       | Ámbar |
| Sin asignación laboral              | `SIN_ASIGNACION`, `SIN_JEFE`                                                                              | Sin asignación    | Ámbar |
| Elección de colaborador del mes     | `PRESELECCION`, `PRESELECCION_VALIDABLE`                                                                  | Preselección      | Ámbar |
| Elección de colaborador del mes     | `EMPATE`, `DESEMPATE_ADMINISTRATIVO`                                                                      | En revisión       | Ámbar |
| Elección de colaborador del mes     | `SIN_CANDIDATOS`                                                                                          | Sin candidatos    | Gris  |
| Elección de colaborador del mes     | `ASISTENCIA_PENDIENTE`                                                                                    | Pendiente         | Ámbar |

«Cumple» comunica requisitos satisfechos; no equivale a aprobación ni a pago. El motivo de «Pendiente», «En revisión» y «No cumple» se conserva en tooltip y detalle. No se cambia la elegibilidad calculada por el servidor. En Registro Nuevo, la columna Aprobación sigue su regla específica anterior, aunque otro dominio use el mismo código `NO_ELEGIBLE`.

## Asistencia e Importación

| Dominio / contexto           | Valor crudo                                         | Texto propuesto                                | Tono  |
| ---------------------------- | --------------------------------------------------- | ---------------------------------------------- | ----- |
| Entrada dentro de horario    | `A_TIEMPO`                                          | A tiempo                                       | Verde |
| Jornada completa             | `COMPLETO`                                          | Completo                                       | Verde |
| Entrada tardía               | `TARDE`                                             | Tarde                                          | Rojo  |
| Salida antes de horario      | `ANTICIPADA`                                        | Salida anticipada                              | Rojo  |
| Ausencia                     | `AUSENTE`                                           | Ausente                                        | Rojo  |
| Marcación faltante           | `SIN_MARCACION`                                     | Sin entrada / Sin salida / Sin marcación       | Ámbar |
| Marcación faltante           | `FALTA_ENTRADA`, `FALTA_SALIDA`                     | Falta entrada / Falta salida                   | Ámbar |
| Configuración faltante       | `SIN_HORARIO`                                       | Sin horario                                    | Ámbar |
| Marcaciones inconsistentes   | `DATOS_INCONSISTENTES`                              | En revisión                                    | Ámbar |
| Jornada por confirmar        | `PENDIENTE`                                         | Pendiente                                      | Ámbar |
| Condición laboral autorizada | `JUSTIFICADO`, `VACACIONES`, `LICENCIA`, `DESCANSO` | Justificado / Vacaciones / Licencia / Descanso | Gris  |
| Marcación validada           | `VALIDA`                                            | Válida                                         | Verde |
| Marcación descartada         | `INVALIDA`                                          | Inválida                                       | Rojo  |
| Marcación repetida           | `DUPLICADA`                                         | Duplicada                                      | Gris  |

Tarde y salida anticipada pasan a rojo por incumplimiento; datos inconsistentes pasan a ámbar porque requieren revisión. Esta propuesta no determina descuentos ni quita justificaciones.

## Periodos, Liquidaciones y Configuración

| Dominio / contexto                      | Valor crudo                                    | Texto propuesto | Tono  |
| --------------------------------------- | ---------------------------------------------- | --------------- | ----- |
| Periodo disponible                      | `ABIERTO`                                      | Abierto         | Gris  |
| Periodo reabierto                       | `REABIERTO`                                    | Reabierto       | Ámbar |
| Periodo en cálculo                      | `EN_CALCULO`                                   | En cálculo      | Ámbar |
| Liquidación calculada                   | `CALCULADA`                                    | Por revisar     | Ámbar |
| Periodo o liquidación en revisión       | `EN_REVISION`, `OBSERVADO`, `OBSERVADA`        | En revisión     | Ámbar |
| Periodo o liquidación aprobados         | `APROBADO`, `APROBADA`                         | Aprobado        | Verde |
| Liquidación sin pago registrado         | Según importes y reglas actuales               | Pago pendiente  | Ámbar |
| Liquidación parcialmente pagada         | `PAGO_PARCIAL` o pago parcial registrado       | Pago parcial    | Ámbar |
| Liquidación completamente pagada        | `PAGADA`                                       | Pagado          | Verde |
| Liquidación sustituida                  | `REEMPLAZADA`                                  | Reemplazada     | Gris  |
| Liquidación anulada                     | `ANULADA`                                      | Anulado         | Gris  |
| Liquidación excluida de pago            | `REEMPLAZADA`, `ANULADA`, en indicador de pago | No pagable      | Gris  |
| Periodo cerrado                         | `CERRADO`                                      | Cerrado         | Verde |
| Cierre vigente                          | `VIGENTE`                                      | Vigente         | Verde |
| Cierre revertido                        | `REVERTIDO`                                    | Revertido       | Gris  |
| Versión publicada                       | `PUBLICADA`                                    | Publicada       | Verde |
| Versión retirada                        | `RETIRADA`                                     | Retirada        | Gris  |
| Documento generado                      | `GENERADA`                                     | Generado        | Verde |
| Importación recibida                    | `CARGADA`                                      | Cargada         | Gris  |
| Importación validada, aún sin confirmar | `VALIDADA`                                     | Por confirmar   | Ámbar |
| Importación confirmada                  | `CONFIRMADA`                                   | Confirmada      | Verde |
| Error terminal de carga o exportación   | `ERROR`                                        | Error           | Rojo  |

En Liquidaciones se conserva la distinción entre aprobación y pago, incluso cuando ambos indicadores están dentro de una celda. No se elimina ninguna columna en este paso sin una aprobación adicional. Un periodo cerrado no certifica que todas sus liquidaciones estén pagadas.

## Datos Neutros y Valores Desconocidos

| Dominio / contexto                          | Valor crudo                                                | Texto propuesto        | Tono  |
| ------------------------------------------- | ---------------------------------------------------------- | ---------------------- | ----- |
| Personal                                    | `ACTIVO`, `INACTIVO`                                       | Activo / Inactivo      | Gris  |
| Tipo de concepto                            | Bono, comisión, descuento                                  | Nombre correspondiente | Gris  |
| Canal, servicio, modalidad y tipo de cuenta | Valor conocido                                             | Nombre normalizado     | Gris  |
| Otro estado no contemplado                  | Código desconocido o nulo, fuera de excepciones anteriores | Pendiente              | Ámbar |

Los desconocidos conservan su valor original en el detalle o tooltip. Se proponen badges rectangulares de Untitled UI, sin negrita y sin cortes dentro de palabras. No se activa la identidad marino/dorado en rutas nuevas.

## Antes de Implementar

Opción 1 aprobada por el usuario. La consulta de datos de desarrollo no certifica todos los posibles estados derivados de los RPC; los desconocidos usan el pendiente seguro aprobado y conservan su valor original en el tooltip. Cualquier futura ampliación con otro significado requiere aprobación.

## Ampliación Aprobada de Atribuciones

| Dominio    | Valor crudo                                    | Texto     | Tono  |
| ---------- | ---------------------------------------------- | --------- | ----- |
| Atribución | `VALIDA`                                       | Válida    | Verde |
| Atribución | `LIBERADA`                                     | Liberada  | Gris  |
| Atribución | `PENDIENTE` u otro resultado aún no confirmado | Pendiente | Ámbar |

## Adenda aprobada: ranking de Colaborador del Mes (17/11/2026)

El usuario aprobó el dominio `rankingMensual`: `SIN_FUENTE` → Sin fuente (gris), `EN_REVISION` → En revisión (ámbar), `SIN_CANDIDATOS` → Sin candidatos (gris), `LISTO` → Listo para adjudicar (verde). Describe preparación del ranking, no pago ni aprobación. Implementado solo en el bloque administrativo Pancake; elegibilidad conserva el diccionario anterior. Ver [verificación](06-colaborador-mes-verificacion.md).
