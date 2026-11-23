# Resultado DOM — evidencia redactada

Ambiente local de desarrollo, sesión ATC autenticada.

## Ruta administrativa

`/sistema/permiso-usuario` → 403. Encabezado visible: “No tienes permisos para acceder a esta página”. El contenido del editor administrativo no se carga.

## Vista propia ATC

`/compensaciones/atenciones` → pantalla “Mis atenciones”. Se ve el formulario permanente “Registrar atención”, filtros propios y tabla personal; no hay acciones de liberar, aprobar, configurar ni administrar. La consulta mostró un registro propio en el mes seleccionado. Se omiten código de operación, nombre y cualquier identificador del cliente.

## Vistas ya verificadas en la ejecución de seguridad

- Sesión Nicolle: acceso directo a ruta administrativa denegado (403); no aparece la evidencia de Ivonne en TikTok ni su operación SafetyPay.
- Storage: lectura/firma propia permitida y acceso cruzado Nicolle → evidencia de Ivonne rechazado; resultado HTTP y objetos están resumidos en `../seguridad-atc-2026-10-19/storage-resultados.json`.

No se guardó una captura nueva del registro personal porque contenía datos de cliente. La captura de la ruta 403 y los DOM anteriores se encuentran enlazados en el informe de seguridad histórico; el DOM en vivo se inspeccionó para esta iteración sin alterar filas.
