# Prueba visual aislada

Con Vite iniciado mediante `npm run dev`, abrir:

`http://localhost:5173/refactorizacion_compensaciones/preview/finanzas.html`

Esta página usa las columnas, celdas, tokens y componentes de identidad/estado reales de Compensaciones con fixtures en memoria. La estructura de tabla y su pie son un arnés simplificado, no el DataTable completo: la paginación y los recorridos integrados se prueban por separado.

No importa servicios, no hace RPC, no registra pagos ni modifica la base. No está conectada a rutas ni menús de la aplicación y no es la pantalla operativa. Permite revisar temas, nombres largos, importes, estados y scroll móvil sin crear datos financieros.

No es una conciliación real ni certifica permisos o aceptación funcional. Los nombres, documentos e importes son ficticios.

## Referidos

`http://localhost:5173/refactorizacion_compensaciones/preview/referidos-movil.html`

Marco de 390 × 844 px con 23 operaciones en memoria. Usa las columnas y acciones reales de Referidos, pero una tabla/paginación simplificada. Revisar, rechazar o cambiar de registrador solo cambia los fixtures en memoria; el resolver de pruebas sustituye la RPC. Disponible solo con Vite en desarrollo, sin ruta ni menú productivos. No equivale a validar el DataTable completo ni un cierre financiero.
