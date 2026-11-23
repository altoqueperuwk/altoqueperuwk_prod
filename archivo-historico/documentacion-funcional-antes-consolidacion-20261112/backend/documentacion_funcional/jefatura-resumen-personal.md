# Jefatura: resumen personal de bonos y descuentos

Este documento detalla SQL59 y el helper de identidad de SQL55. Referencia funcional: ESQUEMA 12, página 3, revisada en `tmp/jefatura/pagina-3.png`. La integración y verificación en desarrollo están descritas en `jefatura-tienda-implementacion.md` y el ejecutor `jefatura-development.cjs`. No se alteran tablas ni se publica una matriz.

## Acceso y contrato

Se conservan las firmas públicas:

- `f_get_compensacion_mis_bonos_descuentos(date,text,text,text,integer,integer)`.
- `f_get_compensacion_mis_bonos_descuentos_detalle(date,text,text,integer,integer)`.

Ambas obtienen usuario y colaborador del contexto `MIS_BONOS/CONSULTAR`, exigen `PROPIO`, usuario y colaborador activos, vínculo del usuario con `auth.uid()` y rol 3 o 4. Rechazan administrador, superadministrador, otros roles, colaborador ajeno y contexto de sede/global. No admiten identidad, sede ni rol como parámetros públicos. El permiso de ruta lo valida SQL20.

Se añade la sobrecarga privada `f_private_compensacion_mis_bonos_catalogo(bigint)`. El rol 4 delega en el catálogo original sin argumentos, conservado íntegro; el rol 3 obtiene su catálogo propio. Otros roles no obtienen conceptos. El marcador interno `perfil_rol` se elimina en ambas respuestas públicas; las firmas, campos, filtros y paginación 20/50/100 se mantienen.

## Catálogo del Jefe

| Código de salida | Tipo | Fuente económica |
| --- | --- | --- |
| `BONO_PUNTUALIDAD` | BONO | Mismo código |
| `BONO_META_SEDE` | BONO | Mismo código; no agrega la bolsa ATC `BONO_META_AREA` |
| `BONO_INNOVACION` | BONO | Mismo código |
| `BONO_REGISTRO_PRESENCIAL` | BONO | Mismo código |
| `BONO_LIDERAZGO` | BONO | Mismo código |
| `COMISION_REGISTRO_EFECTIVIZACION` | COMISION | Mismo código |
| `COMISION_CALIFICACION_PRESENCIAL` | COMISION | Solo ese código; separado del bono presencial |
| `COMISION_AUDITORIA_ACTIVA` | COMISION | `COMISION_AUDITORIA_ACTIVA` y `BONO_REPORTE_INCIDENCIA` |
| `COMISION_LLAMADA` | COMISION | Mismo código |
| `COMISION_REFERIDO` | COMISION | Mismo código |
| `COMISION_TIKTOK_LIVE` | COMISION | Mismo código |
| `PENALIDAD_TARDANZA` | DESCUENTO | Mismo código |
| `JEFE_ERROR_SUPERVISION` | DESCUENTO | Código del tipo de penalidad |
| `JEFE_ABANDONO_SOLIDARIO` | DESCUENTO | Código del tipo de penalidad |
| `JEFE_QUEJA_TARDIA` | DESCUENTO | Código del tipo de penalidad |
| `JEFE_UNIFORME` | DESCUENTO | Código del tipo de penalidad |
| `JEFE_ERROR_CUADRO` | DESCUENTO | Código del tipo de penalidad |
| `JEFE_INDISCIPLINA` | DESCUENTO | Código del tipo de penalidad |

El prefijo real del catálogo fuente SQL17 es `JEFE_*`, aunque se haya abreviado como `JEF_*` durante la coordinación. No se crean códigos alternativos.

La referencia PDF indica puntualidad 70, meta de sede 200, innovación 50, registro presencial 0.30, liderazgo 30 por subordinado elegible, registro nuevo 0.30, calificación 2, auditoría 1, llamada 0.20, referido 0.40% y TikTok 0.30. **SQL59 no fija estas tarifas ni multiplica cantidades**: presenta los importes entregados por las reglas publicadas o snapshots oficiales. Una tarifa faltante o condición incumplida no se suple con valores del PDF.

## Fuentes, estados y privacidad

`SEGUIMIENTO` llama una sola vez al simulador privado de SQL30 para el colaborador autenticado. `LIQUIDADO` lee únicamente su liquidación vigente `APROBADA`, `PAGO_PARCIAL` o `PAGADA`; no simula ni mezcla vistas. Las cantidades e importes salen de las líneas existentes, sin aplicar nuevamente tarifas o porcentajes. Los KPI siguen sumando antes de paginar sobre el conjunto filtrado.

Liderazgo ya llega desde el motor automático de SQL29 de liderazgo. Se expone su cantidad e importe propio. No se retorna `miembros`, liquidaciones fuente de subordinados, tramos, reglas, sueldos, snapshots ni el JSON completo de simulación. Para liderazgo, auditoría y descuentos del Jefe, la descripción proviene del catálogo y los campos de documento, cliente y operación quedan nulos, evitando arrastrar identidades ajenas desde títulos o snapshots. Las advertencias del Jefe se proyectan solo a `codigo` y `mensaje`; ATC conserva sus advertencias originales.

Auditoría usa la línea del motor a favor del beneficiario/reportante; `BONO_REPORTE_INCIDENCIA` se clasifica visualmente como comisión de auditoría propia. SQL29 ya decide el importe y su snapshot `id_concepto_bono_reportante`; SQL59 no crea evento, recompensa ni línea adicional por el mismo hecho. La opción de captura coordinada es el wrapper de Incidencias, bandeja `ENVIADOS`, tipo `AUDITORIA_ACTIVA`, con penalidad `ATC_*`; no requiere un evento genérico `OTRO`.

Una auditoría pendiente del Jefe se cuenta únicamente si él es beneficiario, el responsable es diferente, la categoría es `PENALIDAD`/`AUDITORIA_PAGO` y el tipo de penalidad configura recompensa positiva con concepto reconocido. Su importe es nulo. El pendiente del responsable sigue una rama distinta. Los descuentos se muestran solo cuando el Jefe es el responsable de una línea económica; una penalidad del subordinado no se convierte automáticamente en otra penalidad del Jefe.

`JEFE_ERROR_CUADRO` sigue el importe reconocido por el motor y el mecanismo publicado de ajuste/aprobación. SQL59 no calcula la escala 30/60/90%, no deriva sanciones solidarias ni inventa descuentos sin línea reconocida. Un ajuste genérico sin código/tipo de penalidad identificable no puede asignarse a una fila `JEFE_*` por conjetura.

Los otros pendientes conservan los criterios existentes: eventos pendientes propios, clientes creados por el usuario dentro de 168 horas sin operación final pagada y TikTok propio. Se conserva la barrera `MATERIALIZED` que limita operaciones al cliente antes de resolver el estado financiero. Un cliente TikTok puede seguir cumpliendo también Registro Nuevo si ambas reglas existentes lo permiten; no se modifica esa semántica.

## Helper de clientes nuevos (SQL55)

`f_private_compensacion_cliente_nuevo_usuario()` consume el contexto de Atenciones de SQL44: exige `puede_registrar`, rechaza administrador y superadministrador y valida usuario y colaborador activos. ATC conserva su rama de rol 4. El rol 3 requiere además una asignación activa con cargo activo `JEFE_TIENDA`, vigente en la fecha actual de Lima. No abre otros roles por defecto.

El cambio beneficia a los consumidores existentes SQL55/56/58 sin modificar sus firmas, reglas de validación, creador del cliente, edición, fuentes de operación, atribución económica o ventana de siete días. Las demás funciones de SQL55 se mantienen íntegramente.

## Dependencias para la integración de main

- SQL20: contexto `MIS_BONOS/CONSULTAR` con alcance `PROPIO` para roles 3 y 4 y permiso de ruta activo. Con el contexto antiguo de sede para Jefe, estas RPC fallan de forma cerrada.
- SQL44: contexto de Atenciones ampliado por main a Jefe propio con cargo `JEFE_TIENDA` y permiso; administrador solo lectura. Con el contexto antiguo, el helper 55 continúa denegando al Jefe.
- SQL17/19/22 y las reglas efectivas existentes: códigos, asignaciones, versiones, liquidaciones y snapshots. SQL63 utiliza la configuración efectiva guardada por fecha; avisa si sólo queda un borrador sin configuración efectiva ni versión publicada. No publica versiones.
- SQL29 de liderazgo y de incidencias y SQL30 ya actualizado: producen liderazgo, descuento al responsable y recompensa al reportante. No se modificaron.
- SQL55/56/57/58: clientes nuevos, edición, estado final de operación y TikTok. Solo se modificó el helper autorizado de SQL55.
- Main conserva el control de permisos, habilitación de ruta a jefes autorizados en desarrollo y aplicación del SQL. No se cambiaron frontend, menú ni la captura de incidencias.

Los helpers siguen privados; solo las dos RPC de consulta tienen `EXECUTE` para `authenticated`. Los generadores finales de DROP se acotan a las funciones afectadas: SQL55 solo el helper; SQL59 la nueva sobrecarga de catálogo y los tres consumidores. Se excluye expresamente del generador la firma original de catálogo sin argumentos. No se añadieron `ALTER TABLE`, `DROP COLUMN` ni ejecuciones directas de `DROP FUNCTION`; los DROP antiguos de firmas obsoletas en SQL55 permanecen intactos.

## Pruebas y límite de validación

Ejecutar desde la raíz:

```powershell
node --test backend/backend_pruebas/jefatura-resumen-personal.test.mjs
```

Las 14 pruebas estáticas verifican catálogo PDF y códigos fuente, separación presencial/calificación, unicidad de fuentes, compatibilidad de auditoría, identidad y alcance propios, vistas independientes, filtros por rol, proyección privada, pendientes sin importe, ventana de 168 horas, guardas del helper 55 y permisos/generadores DROP. Dos hashes SHA-256 verifican contra el estado recibido el catálogo ATC original y el resto de SQL55, normalizando solo finales de línea.

Resultado de pruebas estáticas: 14/14 aprobadas. La integración añade verificaciones reales de PostgreSQL en desarrollo para ATC/Jefe, permisos, consulta propia, matriz y ausencia de cambios económicos permanentes; véase el reporte del ejecutor `jefatura-development.cjs`.
