# 06 · Referidos · Verificación

17/11/2026. Frontend implementado y comprobado. El usuario confirmó la instalación de SQL128 **solo en desarrollo**; se aplicó y una conexión independiente de solo lectura confirmó el cuerpo instalado. La coincidencia exacta de DNI está activa en desarrollo. Referidos queda cerrado para este alcance con los límites de revisión visual indicados abajo.

## Cambios de la ruta

- Identidad marino/dorado aprobada **solo para Referidos**. `useAtkBrand()` vive en la página raíz. Al navegar a Llamadas se retiró la clase de marca; al volver se reactivó. No se extendió a otras rutas.
- Cliente y Subido por usan `NombreCell`: normaliza únicamente nombres completamente en mayúsculas y conserva el original en `title`. Notas usa la celda compartida de dos líneas con contenido completo en tooltip.
- Monto Vinculado usa moneda y tono neutro; Comisión conserva su lógica previa. Diez columnas de datos y Acciones permanecen. No se modificaron cálculos, filtros enviados al servicio ni reglas de autorización.
- Banco tiene 176 px y Estado 192 px desde `sm`; el DNI conserva 144 px. El selector Banco marca el borde de error después del intento, mediante una clase local a este formulario; no se modificó el Select global ni Operaciones.
- Se conservan registro inline, normalización de DNI, validación en una oración, bloqueo de doble envío, claves de reintento, revisión independiente y visor de historial con cierre por X.

## Verificación realizada

- Ejecución de Evidencias y componentes: 543 correctas, un fallo y siete integraciones omitidas. El fallo estaba en la prueba nueva que buscaba un `title` multilínea con el normalizador de espacios de Testing Library; se corrigió la comprobación. Repetición de las suites de Referidos y componentes: 83 correctas, cero fallos y sin omisiones. Son ejecuciones superpuestas, no conteos sumables.
- Tipos de raíz/aplicación sin errores y Prettier en archivos de frontend, script y documentos tocados. La nueva prueba comprueba normalización/nombre original y otra comprueba activación y retirada de la identidad.
- Navegador con la sesión de Jefe de Sede iniciada por el usuario: 1280 px oscuro y 1024 px claro, sin desborde horizontal de página. Tabla con cabecera sticky, máximo de 480 px en viewport de 800 px y scroll horizontal interno de 1470 px dentro de 1215 px a 1280. Montos a la derecha; las demás cabeceras a la izquierda.
- Banco mostró Scotiabank completo, con altura de 36 px; Guardar/Cancelar también midieron 36 px. A 1024, los campos se redistribuyeron y el DNI conservó 144 px. Guardar vacío mostró una oración y marcó tres inputs más el estado inválido/borde de Banco; Cancelar retiró las marcas.
- Notas abrió un popup con foco dentro, una X y Escape. Se escribió texto exclusivamente sintético y se descartó con Cancelar. Limpiar vació la búsqueda y mantuvo el mes actual; Periodo ofreció doce meses y ninguna opción de historial completo.
- Contraste del botón en claro: fondo `rgb(231, 186, 58)`, texto `rgb(3, 31, 76)`, conforme a los tokens de marca aprobados. Sin errores ni advertencias en la consola capturada.
- La consulta real del mes estaba vacía: no se validaron visualmente filas, todos los estados económicos ni el historial de un trabajador. Esos flujos se comprobaron con las pruebas existentes; éxito/error se verificaron en pruebas y validación también en navegador. No se crearon registros, aprobaron hechos ni hicieron pagos.

## SQL128: instalado en desarrollo

Archivo: `backend/backend_implementacion/128.compensaciones_referidos_busqueda_documento_exacto.sql`. Solo afecta `f_get_tb_compensacion_referido`, partiendo de SQL100, cuyo cuerpo se contrastó con desarrollo.

Los dos predicados de documento (cliente y colaborador) cambian de coincidencia parcial a igualdad con la búsqueda recortada. Los nombres siguen admitiendo coincidencia parcial. Firma, valores predeterminados, permisos, propietario, `SECURITY DEFINER`, volatilidad, configuración, alcance de usuario/sede, importes y paginación se conservan. Sin cambios de tablas ni DROP ejecutados; la consulta informativa DROP exigida por AGENTS queda al final del SQL.

`scripts/verificar-referidos-ui.cjs` usa el helper con candado de desarrollo. Por defecto compila la función en transacción, analiza el SELECT real contra el esquema con PREPARE, ejecuta nueve casos del predicado extraído sobre CTE sintéticos, comprueba la reversa y termina en ROLLBACK. No lee filas de trabajadores para esos casos ni inserta datos. No es una prueba de la RPC bajo todos los roles.

Prueba inicial: nueve casos correctos, firma/ACL/configuración preservadas y cuerpo original restaurado mediante ROLLBACK. Después de la confirmación explícita del usuario se ejecutó `--apply`: nueve casos correctos, contrato preservado y COMMIT de la función. Una conexión independiente de solo lectura confirmó su coincidencia con SQL128. No se escribieron filas de negocio ni se ejecutó `--revert`. Producción no fue utilizada. Evidencia sin datos personales: `verificacion/06-referidos-instalacion.json`.

```powershell
# Prueba reversible; <ruta-pg> apunta al módulo pg instalado fuera del proyecto.
node refactorizacion_compensaciones/scripts/verificar-referidos-ui.cjs --pg-module=<ruta-pg>
# Solo después de la confirmación del usuario:
node refactorizacion_compensaciones/scripts/verificar-referidos-ui.cjs --pg-module=<ruta-pg> --apply
# Reversa persistente, cuando sea solicitada:
node refactorizacion_compensaciones/scripts/verificar-referidos-ui.cjs --pg-module=<ruta-pg> --revert
```

## Evidencia visual

![Antes, 1280 px oscuro](verificacion/06-referidos-antes-1280-oscuro.jpg)

![Después, 1280 px oscuro](verificacion/06-referidos-despues-1280-oscuro.jpg)

![Después, 1024 px claro](verificacion/06-referidos-despues-1024-claro.jpg)
