# 500 efectivizaciones adicionales en Hueso — desarrollo

Proyecto exclusivo: `ouehhtlrcvcixurgonrb`. Pantalla: `http://127.0.0.1:5173/operaciones/bcp`.

## Resultado

- 500 operaciones adicionales para Hueso Cash S.A., cuenta BCP 1.
- Códigos libres 8000–8499, cuatro dígitos y sin duplicados.
- 500 DNIs existentes activos de tipo DNI, seleccionados de `tb_cliente`.
- Montos de prueba variados entre S/100 y S/500.
- Todas permanecen Pendiente (ID 3), sin fecha de pago.
- Hueso pasó de 300 a **800 efectivizaciones pendientes**. Conserva las seis eliminadas previas; no se borró ni restauró ninguna.
- Capital Nova mantiene sus 300 efectivizaciones. No se ejecutaron pagos, derivaciones, matches o cambios de configuración.

El usuario mencionó un caso productivo de 878 operaciones; esta preparación agrega exactamente las 500 solicitadas, no ajusta silenciosamente la cantidad para obtener 878 ni reproduce por sí sola toda la distribución histórica productiva.

## Método DOM y cambio de vía de carga

Se crearon 13 operaciones desde el formulario manual y las 487 restantes mediante el importador de archivos existente en la misma pantalla, seleccionado para Hueso. No se ejecutó un script de INSERT ni una carga de RPC desde consola para crear estas 500 operaciones.

La vía manual presentó esperas/timeouts de interacción durante la automatización. Se esperó la búsqueda de cliente para estabilizar el formulario y se concilió por códigos contra BD antes de repetir un envío. No se atribuyen esos timeouts a deadlocks de PostgreSQL: no se capturó evidencia de bloqueo de BD en esta preparación.

Para completar el volumen se generó el archivo `hueso-pendientes-restantes.html`, con los encabezados BCP reconocidos por el parser y únicamente las 487 filas todavía no existentes. El archivo se cargó y procesó mediante el selector de archivos del navegador. Su contenido incluye DNIs de desarrollo: no publicarlo ni adjuntarlo en un repositorio compartido sin revisar esa información.

El DOM informó **487 procesadas, 0 omitidas y 0 errores**, y el contador Efectivización TC de Hueso mostró **800**. Las operaciones importadas conservan la trazabilidad de importación del sistema; no son indistinguibles de los registros manuales y no deben presentarse como 500 envíos individuales por el formulario.

## Verificación y evidencia

`manifest.json` relaciona los 500 códigos con sus IDs confirmados e importes, sin guardar los DNIs. Una consulta de solo lectura verificó una fila por código, empresa 2/cuenta 1, estado 3, tipo Efectivización, DNI y monto iguales al plan y ausencia de fecha de pago. No hay códigos duplicados ni envíos inciertos pendientes dentro de este conjunto.

`500-adicionales-hueso.jpg` muestra el resultado en el frontend. La preparación no es un benchmark concurrente ni demuestra resolución del problema de bloqueos: solo deja disponible el volumen para los escenarios que indique el usuario. Sin cambios de funciones/índices, build, commit/push o conexión a producción.
