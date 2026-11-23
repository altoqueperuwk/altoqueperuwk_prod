# Bloque 15 — Carga de meses y exportaciones financieras

Continuación del bloque 14. Alcance: frontend de Compensaciones y pruebas locales; sin cambios SQL ni escritura en bases de datos.

## Sueldos: estados de consulta

Se corrigió un mensaje engañoso durante la carga inicial: «No existe un período» aparecía antes de que respondiera la consulta de meses.

- La cabecera distingue «Cargando meses…», «Consulta no disponible» y un mes realmente ausente.
- Un fallo de permisos o red se muestra como error con «Reintentar», no como invitación a crear otro mes.
- Se bloquean apertura y cálculo mientras se consultan los meses o hay un error pendiente.
- Respuestas antiguas no reemplazan una consulta posterior; se invalida la petición al desmontar la pantalla.
- La selección se conserva solo si el mes continúa en la lista recibida.

Tres pruebas nuevas verifican carga pendiente, recuperación después de error y consulta del mes existente sin apertura automática.

## Exportación financiera

Se verificaron archivos CSV/XLSX generados por el exportador real con datos ficticios no persistidos:

| Sueldo | Bonos | Comisiones | Descuentos | Total | Pagado | Saldo |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1,250.00 | 150.50 | 25.25 | 30.75 | 1,395.00 | 500.00 | 895.00 |

Esto verifica transporte/presentación de importes, **no el cálculo del bono del backend**.

- CSV conserva DNI con ceros iniciales, comillas, comas e importes; neutraliza texto que podría interpretarse como fórmula.
- XLSX conserva importes numéricos sumables y DNI textual; añade formato de soles y porcentajes.
- Ausencias, valores vacíos y números no finitos no se convierten en cero: CSV/PDF muestran «—» y XLSX deja la celda numérica vacía. Un cero válido sigue siendo cero.
- CSV/PDF presentan fechas válidas en horario de Lima y evitan «Invalid Date».
- La preparación HTML del PDF escapa contenido y retira su contenedor tanto al completar como al fallar.
- Las pruebas del PDF usan un generador simulado: **no certifican paginación, renderización ni aspecto del PDF descargado**.

Cinco pruebas nuevas cubren CSV, XLSX y preparación/limpieza PDF. No se registraron exportaciones en el backend ni se iniciaron descargas mediante DOM.

## DOM y límites

La ruta real `/compensaciones/liquidaciones` sigue mostrando el mes ficticio del bloque 14: tres sueldos por S/ 5,250.00, pagado cero y estados por revisar. [Captura de escritorio](../archivo-historico/refactorizacion_compensaciones/capturas/frontend-finanzas-15/sueldos-carga-validada.png).

Se volvió a solicitar viewport 390 × 844, también sobre una pestaña nueva autenticada. La lectura real del DOM siguió siendo 1280 × 720. Se restauró el tamaño y se cerró la pestaña temporal. **El DOM móvil integrado continúa pendiente; no se declara cerrado.**

## Verificación

- Suite de Compensaciones: 142 pruebas correctas en 24 archivos.
- TypeScript sin errores.
- Sin `npm run build`, cambios SQL, cambios de autenticación, aprobaciones, pagos, cierres ni nuevos fixtures de base de datos.
- Continúan pendientes: DOM móvil efectivo, PDF visual descargado, conciliación de un mes real, cálculo backend de casos con bonos/comisiones/descuentos y aceptación funcional del cliente.

No se modifica producción ni se declara paridad funcional completa con el legacy.
