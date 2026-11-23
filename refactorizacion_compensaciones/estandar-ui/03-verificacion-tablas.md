# 03 · Verificación de Tablas

17/11/2026. El usuario eligió scroll dentro de la tabla, altura máxima y cabecera fija. No autorizó activar marino/dorado en rutas nuevas.

## Implementación

- `compensacion-formato.ts` centraliza nombres en mayúsculas, servicios, moneda y vencimientos próximos. Se extrajo el comportamiento del piloto; vencido o exactamente a 24 horas no se marca como «vence pronto».
- `NombreCell`, `MontoCell` y `VenceCell` viven en `compensacion-cells.tsx`; Registro Nuevo las importa. Los nombres mixtos conservan su forma, el nombre original permanece en `title` y los importes ausentes no se convierten en cero.
- `DataTable` incorpora `stickyHeader` y `maxBodyHeight` opcionales, desactivados por defecto. Sus opciones anteriores se conservan y la prueba de compatibilidad comprueba ambos modos.
- Las 45 páginas/componentes de Compensaciones que importaban `DataTable` usan el adaptador `CompensacionDataTable`: cabecera fija, altura máxima de 60vh, densidad compacta y scroll horizontal cuando hace falta. Los importes y conteos se alinean a la derecha por sus claves; documento, cuenta y código se conservan como texto.
- Siete tablas propias recibieron cabecera fija y contenedor con scroll; se conservaron sus campos, controles y contratos. El acento de fila usa el token de marca ya activo, sin habilitar una identidad nueva.

## Comprobaciones realizadas

- Primeras pruebas dirigidas de componentes, compartidos y Atenciones: 640 correctas, dos integraciones omitidas.
- Ejecución amplia: 1754 pruebas correctas, cero fallos y 14 integraciones PostgreSQL omitidas. Después se ajustó el ancho mínimo y la presentación de valores libres; las verificaciones dirigidas dieron 640 correctas con dos omisiones y 33 correctas sin omisiones, respectivamente.
- Tipos de raíz y aplicación sin errores. Prettier aplicado conservando los finales de línea originales.
- Banco de tabla real con 30 filas sintéticas: a 1280 px el contenedor midió 480 px para 1448 px de contenido. Tras desplazarlo 960 px, la cabecera permaneció en y=99 px.
- A 1024 px y en oscuro: sin desborde horizontal de página; cabeceras de texto a la izquierda y Monto a la derecha. Sin errores de consola en el banco. No se insertaron filas ni se realizaron aprobaciones o pagos.
- Tabla sintética de 14 columnas a 1024 px: contenido de 1960 px dentro de una región de 959 px, con scroll horizontal. Cero badges fuera de su celda y cero desborde horizontal de página. El ancho mínimo de 140 px es exclusivo del adaptador de Compensaciones; los otros módulos conservan su comportamiento anterior.

![Después del scroll interno, a 1024 px y en oscuro](verificacion/03-tabla-1024-oscuro.jpg)

Las capturas `03-tabla-1280-antes-scroll.jpg` y `03-tabla-1280-despues-scroll.jpg` documentan el desplazamiento del componente nuevo, no un antes/después del diseño anterior. La aceptación visual de todas las pantallas reales y sus comparativas se debe completar por ruta; este banco no las sustituye.
