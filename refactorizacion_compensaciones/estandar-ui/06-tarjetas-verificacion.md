# 06 · Tarjetas Erróneas · Verificación

17/11/2026. Frontend implementado. SQL130 **instalado solo en desarrollo tras confirmación explícita**; una conexión independiente de solo lectura confirmó la versión aplicada. No se extendió la marca de Referidos.

## Implementación

- Reutilizados `NombreCell`, centro de avisos, validación en una oración, tabla compacta, selector mensual y chrome de Adjuntar. Se conservan columnas, campos, permisos y cálculos.
- DNI/Nombre indican sus requisitos existentes y se marcan solo tras intentar guardar. Cancelar elimina las marcas. Fecha conserva su ancho y es el último campo antes de las acciones.
- La validación reúne también fecha/evidencia en el mismo aviso, sin modificar sus criterios. Se mantienen carga de imagen al guardar, enlaces HTTPS, claves de reintento y eliminación del archivo temporal al cancelar tras un fallo.

## Comprobación técnica

- Pruebas dirigidas: 24 correctas, cero fallos y sin omisiones. Incluyen validación agrupada/restablecimiento, normalización de nombres y pruebas existentes de permisos, reintentos, archivos y respuestas tardías.
- Tipos de raíz y aplicación sin errores. Prettier en los archivos tocados, conservando los finales de línea anteriores.
- Suite de Evidencias y componentes: 548 correctas, cero fallos y siete integraciones optativas omitidas. Los conteos incluyen las pruebas dirigidas; no se suman. Evidencia en `verificacion/06-tarjetas-pruebas.json`.

## Navegador: Atención al Cliente

- 1280 px oscuro y 1024 px claro: sin desborde de página; DNI de 144 px y botones de captura de 36 px. La tabla conserva desplazamiento interno cuando no caben sus columnas.
- Guardar vacío mostró una oración con DNI, nombre y evidencia; dos campos marcados. Cancelar retiró las marcas. Adjuntar abrió su popup y Escape lo cerró, sin subir archivos ni registrar hechos.
- Periodo cambió a octubre y Limpiar lo devolvió a noviembre de 2026. No aparece consulta de todos los meses. Consola: cero errores y advertencias observados. Tema oscuro y viewport habitual restaurados.
- La consulta real estaba vacía: no se revisaron visualmente filas, estados ni detalle reales. Éxito/error, permisos y archivos se comprobaron en pruebas automatizadas; no se hicieron registros/aprobaciones reales.

## SQL130: instalado en desarrollo

`130.compensaciones_tarjetas_busqueda_documento_exacto.sql` modifica solo `f_get_tb_compensacion_evento`. Parte de SQL129 y amplía sus dos condiciones de documento exacto a `TARJETA_TERCERO`; mantiene Llamadas y el comportamiento previo de otras categorías. Sin cambios de firma/defaults, propietario, ACL, configuración, alcance, importes, resumen o paginación. Sin ALTER TABLE ni DROP ejecutados; la consulta DROP final es informativa.

`scripts/verificar-tarjetas-ui.cjs` comprueba que el cuerpo solo difiere en esas dos condiciones, compila en transacción, analiza el SELECT con PREPARE y ejecuta 24 casos sintéticos. Comprueba contrato y reversa a SQL129; finaliza con ROLLBACK y verifica que no hubo cambio persistente ni escritura de filas de negocio. Tras la confirmación del usuario se ejecutó `--apply`: 24 casos correctos, contrato preservado y COMMIT solo de la función. Una conexión independiente de solo lectura confirmó el cuerpo aplicado; no se escribieron filas de negocio ni se ejecutó la reversa persistente. Evidencia: `verificacion/06-tarjetas-instalacion.json`. Esto no equivale a ejecutar la RPC con todos los perfiles.

```powershell
# Prueba reversible:
node refactorizacion_compensaciones/scripts/verificar-tarjetas-ui.cjs --pg-module=<ruta-pg>
# Solo tras confirmación del usuario:
node refactorizacion_compensaciones/scripts/verificar-tarjetas-ui.cjs --pg-module=<ruta-pg> --apply
# Reversa a SQL129 cuando se solicite:
node refactorizacion_compensaciones/scripts/verificar-tarjetas-ui.cjs --pg-module=<ruta-pg> --revert
```

![Después, 1280 px oscuro](verificacion/06-tarjetas-despues-1280-oscuro.jpg)

![Después, 1024 px claro](verificacion/06-tarjetas-despues-1024-claro.jpg)
