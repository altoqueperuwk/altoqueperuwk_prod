# Configuración simple 06 — Consumidores y protección de metas

Fecha: 2026-10-04. Entrega parcial aplicada solo en desarrollo.

## Cambios

- SQL 21, f_get_tb_compensacion_colaborador_ficha: lee reglas económicas efectivas y horarios por fecha, igual que el motor. Una captura efectiva puede proceder de un borrador; la ficha no exige publicación. Mantiene permisos financieros independientes, enmascaramiento, filtros y contrato B2_01. Estados de respuesta antiguos permanecen por compatibilidad, aunque su nombre técnico mencione matriz.
- SQL 23, f_post_tb_compensacion_meta_sede / f_patch_tb_compensacion_meta_sede: bloquean alta/edición en meses APROBADO o CERRADO. Al trasladar una meta se protegen tanto el mes de origen como el destino. Bloquean filas de periodo existentes durante la operación; no se certifica concurrencia con la creación simultánea de un periodo inexistente.
- SQL 28, f_post_tb_compensacion_referido_resolver: comprueba el tipo porcentual sobre la tarifa capturada al registro cuando existe política REGISTRO_V1. No vuelve al tipo actual de la regla mutable. Referidos antiguos conservan fallback anterior. No cambia elegibilidad, primera operación, importes ni duplicados.

Sin ALTER TABLE ni cambios de firmas/ACL, usuarios, operaciones productivas o semillas. Generadores DROP finales limitados a las funciones modificadas.

## Verificación y migración

Validación previa: ejecuciones/CONFIG-SIMPLE-06-2026-10-04T12-55-39-597Z/resultado.json, 116 comprobaciones, ROLLBACK. Aplicación: ejecuciones/CONFIG-SIMPLE-06-2026-10-04T12-57-14-768Z/resultado.json, 116 comprobaciones, COMMIT tras revertir fixtures.

Casos nuevos: referencia efectiva sin publicar, catálogo mutable que no cambia la referencia capturada, horario/tolerancia por fecha y protección de metas ante aprobación/cierre/traslado. Regresión de ficha B2_01, CONFIG-SIMPLE-05 y penalidades CONFIG-SIMPLE-04. B2_01 se aisló por documento ficticio y usuario disponible: ya existen cinco colaboradores DOM anteriores en desarrollo; no fueron borrados ni tratados como fixtures de esta ejecución.

El resolver de Referidos se compiló preservando firma/ACL; no se certifica aún su recorrido completo con operación pagada mediante DOM. Esa prueba monetaria sigue pendiente.

26 pruebas frontend focalizadas aprobadas en Colaboradores/Configuración. No hay cambios de componentes en esta entrega ni npm run build.

Orden: dependencias CONFIG-SIMPLE-01–05 y helpers del 22 → fachada del 21 → funciones de metas del 23 → resolver del 28. Ejecutar selectivamente, no archivos completos:

```powershell
node refactorizacion_compensaciones/scripts/aplicar-configuracion-simple-06.cjs <ruta_pg>
node refactorizacion_compensaciones/scripts/aplicar-configuracion-simple-06.cjs <ruta_pg> --apply-development
```

El script exige destino development en .env.example, verifica cuerpos anteriores/propuestos y contratos, respalda baseline.json/rollback.sql y recarga PostgREST. Rollback restaura cuatro definiciones, sin borrar datos. Producción requiere preflight y backups propios; no usar fixtures ni backup de desarrollo.

## DOM realizado

Se intentó npm run dev con puerto 5173 estricto; ya estaba ocupado. Se verificó que el proceso era Vite del mismo repositorio y se reutilizó la sesión autenticada localhost, sin terminar el servidor del usuario.

- Configuración: lectura de secciones, expansión de horarios, horario general/part-time/virtual, tolerancias y refrigerio.
- Cambio local de Llamada aprobada 0.2 → 0.21: aviso pendiente y Guardar habilitado. Restaurado a 0.2: Guardar deshabilitado. No se pulsó Guardar ni se alteraron tarifas de negocio.
- Desktop: región de cargos de 1118 px sin desbordamiento en ese viewport.
- Móvil 390×844: región 325 px con contenido 1050 px, overflow horizontal auto y desplazamiento observado. Viewport restaurado.
- Colaboradores: cinco fichas ficticias preexistentes, referencias salariales y cuentas enmascaradas. Detalle abierto, carga final confirmada y panel cerrado sin edición.
- Capturas en capturas/config-simple-06-desktop.jpg, config-simple-06-mobile.jpg y config-simple-06-ficha.jpg. No son una conciliación financiera integral ni cubren todos los módulos/modales.

## Brecha que sigue abierta

Metas todavía son catálogo editable del mes: protegerlo contra cierre no lo convierte en cálculo automático. La simulación salarial no consume tb_compensacion_meta_sede para BONO_META_AREA/BONO_META_SEDE. Antes de retirar configuración avanzada falta implementar captura mensual efectiva, cálculo por operaciones SafetyPay elegibles y distribución sin doble pago, con pruebas monetarias. Hay que conservar la procedencia de metas inferidas hasta validación de la beta.

Después: catálogo editable automático sin creación manual de borrador, consumidores diagnósticos restantes, retiro de controles técnicos y recorrido Configurar → Registrar → Revisar → Calcular → Pago → Cierre → Reporte. No declarar cerradas metas, configuración simple total ni validación integral.
