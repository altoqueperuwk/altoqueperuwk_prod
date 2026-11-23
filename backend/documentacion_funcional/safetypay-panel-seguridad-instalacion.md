# SafetyPay: instalación acotada de seguridad del panel

**Naturaleza:** antecedente/entrega/propuesta con vigencia delimitada; ruta conservada para trazabilidad.

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Estado actual del área

PDF12 y decisiones actuales prevalecen sobre ESQUEMA9/Legacy. SQL115 agrega corrección/expediente/descargo y cuota diaria manual. Jefatura usa tres rutas directas; no reincorporar auditoría anterior ni penalidades como menús propios.

Las capturas, importes de ejemplo y pruebas anteriores no certifican el estado actual de una base ni amplían permisos.

Guía de reemplazo: [compensaciones-estado-vigente.md](compensaciones-estado-vigente.md). Para validar acciones o despliegue, usar [verificación vigente](verificacion-y-despliegue-vigentes.md).

## Contratos citados y fuentes actuales

Ubicaciones candidatas extraídas por nombre del SQL local; no equivalen a firma/ACL instalada. Sobre cargas y helpers revisar también el índice completo.

| Nombre citado | Definición candidata local |
| --- | --- |
| f_get_compensacion_atc_safetypay_panel | [53.compensaciones_safetypay_panel_sede.sql:89](../backend_implementacion/53.compensaciones_safetypay_panel_sede.sql) |
| f_post_compensacion_atc_safetypay_codigo | [53.compensaciones_safetypay_panel_sede.sql:154](../backend_implementacion/53.compensaciones_safetypay_panel_sede.sql) |
| f_private_compensacion_atc_safetypay_filas | [84.compensaciones_jefatura_supervision_comercial.sql:1065](../backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) |
| f_private_compensacion_safetypay_panel_contexto | [53.compensaciones_safetypay_panel_sede.sql:6](../backend_implementacion/53.compensaciones_safetypay_panel_sede.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/safetypay-panel-seguridad-instalacion.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.

## ACL de lectura del panel

El bloque siguiente es el procedimiento acotado para reinstalar la seguridad de lectura del panel. Se aplica después de crear las funciones privadas y antes de publicar el esquema; no otorga acceso a los helpers internos.

```powershell
$safetyAcl = @'
REVOKE ALL ON FUNCTION public.f_private_compensacion_safetypay_panel_contexto() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_safetypay_filas(date) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_atc_safetypay_panel(date,text,text,text,boolean,integer,integer,date,date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_atc_safetypay_panel(date,text,text,text,boolean,integer,integer,date,date) TO authenticated;
'@
```

El alta de registro mantiene su ACL en `53.compensaciones_safetypay_panel_sede.sql`; este bloque de lectura no redefine funciones ni altera datos de negocio.
