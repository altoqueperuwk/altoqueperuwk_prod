# 06 · Llamadas · Verificación

17/11/2026. Frontend implementado y verificado. Tras la confirmación explícita del usuario se instaló SQL129 **solo en desarrollo**. Una conexión independiente de solo lectura confirmó el cuerpo aplicado. Llamadas queda cerrado para este alcance, con los límites de revisión visual indicados abajo. La siguiente ruta es Tarjetas Erróneas; su verificación visual espera el login de Atención al Cliente por el usuario.

## Implementación

- Paleta anterior, sin `atk-brand`. Se conservan seis columnas y Acciones. Cliente/Registrado por usan `NombreCell` solo dentro de la rama LLAMADA de la página compartida.
- Registrar Llamada y el vacío identifican esta tarea. DNI/Nombre muestran el requisito que ya exigía el guardado; Celular sigue opcional. Colaborador conserva su condición y opciones autorizadas.
- El filtro automático omite rangos invertidos y retoma la consulta al corregirlos. Actualizar conserva su validación anterior. El ajuste se limita a Llamadas; no cambia el filtro de Tarjetas.
- La descripción del acceso no fija un importe ni asigna un aprobador. Sin cambios en permisos, llamadas al servicio, revisión independiente o cálculos.

## Comprobaciones

- Evidencias/componentes: 546 correctas, cero fallos y siete integraciones omitidas. Tras añadir los indicadores de campos requeridos: 70 pruebas dirigidas correctas, cero fallos y sin omisiones. Los conteos se superponen.
- Pruebas nuevas: nombres/originales, ausencia de marca y omisión/reanudación del filtro con fechas inválidas/corregidas. Permisos y respuestas tardías cubiertos por las suites existentes.
- Tipos de raíz/aplicación sin errores; Prettier en código y documentos del estándar tocados.
- Navegador, sesión de Jefe de Sede: 1280 oscuro y 1024 claro, sin desborde horizontal de página. Comisión a la derecha; resto a la izquierda. DNI de 144 px y Guardar/Cancelar de 36 px; captura redistribuida a 1024 px.
- Guardar vacío mostró una oración y marcó DNI/Nombre, manteniendo Celular opcional. Cancelar retiró las marcas y la X cerró el aviso. No se registraron ni aprobaron hechos reales.
- Consulta real vacía: no se comprobaron visualmente filas ni el detalle de una llamada real. Estados, éxito/error y acciones se verificaron en pruebas; validación también en navegador.
- La pestaña abierta durante edición acumuló avisos de React por HMR al cambiar dependencias y recreación de raíz. Una pestaña nueva, con carga limpia, validación y cancelación, mostró cero errores/advertencias de consola. Se restauraron tema oscuro y viewport habitual; no se cambió el arranque global.

## SQL129: instalado en desarrollo

`129.compensaciones_llamadas_busqueda_documento_exacto.sql` afecta solo `f_get_tb_compensacion_evento`, partiendo de SQL84 contrastado con desarrollo. Dos expresiones CASE exigen documento exacto de cliente/colaborador solo en filas LLAMADA. Nombres y otros textos conservan su búsqueda; otras categorías mantienen los predicados anteriores. Se preservan firma/defaults, ACL, propietario, configuración, alcance, importes, resumen y paginación. Sin cambios estructurales ni DROP ejecutados; el DROP final es una consulta informativa.

`scripts/verificar-llamadas-ui.cjs` compila en transacción, analiza el SELECT con PREPARE y ejecuta 19 casos del predicado extraído sobre CTE sintéticos, incluidos controles de otras categorías. La prueba inicial verificó la reversa y terminó en ROLLBACK. Después de la confirmación del usuario se ejecutó `--apply`: 19 casos correctos, contrato preservado y COMMIT de la función. Una conexión independiente de solo lectura confirmó la versión aplicada. No se escribieron filas de negocio ni se ejecutó `--revert`. Producción no se utilizó. SQL128 de Referidos permanece instalado. Esto no constituye una ejecución de la RPC con todos los perfiles. Evidencia sin datos personales: `verificacion/06-llamadas-instalacion.json`.

```powershell
# Prueba reversible:
node refactorizacion_compensaciones/scripts/verificar-llamadas-ui.cjs --pg-module=<ruta-pg>
# Solo con confirmación del usuario:
node refactorizacion_compensaciones/scripts/verificar-llamadas-ui.cjs --pg-module=<ruta-pg> --apply
# Reversa persistente cuando se solicite:
node refactorizacion_compensaciones/scripts/verificar-llamadas-ui.cjs --pg-module=<ruta-pg> --revert
```

![Después, 1280 px oscuro](verificacion/06-llamadas-despues-1280-oscuro.jpg)

![Después, 1024 px claro](verificacion/06-llamadas-despues-1024-claro.jpg)
