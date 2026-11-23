# Refactorización de Compensaciones — primera fase visual

Fecha: 17/10/2026. Referencia funcional: matriz 54 (PDF 12, legacy y sistema actual).

## Alcance implementado

- Encabezado compartido compacto, con la tipografía y los tokens del sistema. Se retira el icono decorativo grande de las pantallas; los iconos de navegación no se modifican.
- Las descripciones de encabezado son breves y visibles, sin control «Ayuda». Los errores y bloqueos siguen visibles.
- Referidos, Llamadas y Tarjetas erróneas muestran primero indicadores, filtros y tabla. El registro se abre desde «Nuevo referido», «Nueva llamada» o «Nueva tarjeta».
- Los bonos individuales y Todos los registros utilizan «Nuevo registro» y el diálogo existente. En una pantalla de bono fijo no se presenta un selector redundante de tipo.
- En Referidos, la condición económica se muestra junto al formulario, antes de guardar, en lugar de ocupar permanentemente la bandeja.
- Puntualidad conserva la tabla por colaborador y muestra sus reglas directamente. El cálculo no cambia.
- Por solicitud posterior del cliente, no se utilizan acordeones en el contenido de Compensaciones: resumen y preparación de Sueldos, simulación, opciones/historial/ajustes de Cierres, auditoría, cese laboral, historial de exportaciones, configuración y sustento de evidencias quedan en secciones visibles. Esto no cambia los grupos desplegables del menú lateral ni los permisos.
- Los diálogos bloquean el cierre mientras guardan, conservan la validación e identificadores de reintento de los formularios y refrescan la bandeja tras una respuesta exitosa.

## Límites de esta entrega

No modifica SQL, permisos persistidos, fórmulas, tarifas, periodos, aprobaciones ni registros. No se ejecutan pagos ni modificaciones en legacy. La revisión DOM local abre y cierra formularios sin guardar.

Esta entrega no completa las brechas económicas y de perfiles de la matriz 54. No implica que todos los bonos estén conciliados hasta el sueldo.

## Verificación

- Resultado de la fase inicial: 50 archivos de pruebas aprobados, 376 pruebas aprobadas y 1 omitida.
- Revisión sin acordeones: compilación correcta y 25 pruebas focalizadas aprobadas (Sueldos, encabezado/registro, Puntualidad y Configuración). La ejecución amplia aprobó los otros 48 archivos; sus dos fallos correspondían a una expectativa antigua de bloques plegados y a la comprobación inmediata de una tarjeta todavía en animación. Ambas pruebas se actualizaron y pasaron en la reejecución focalizada. Vite mantiene la advertencia de tamaño de bundles.
- Compilación TypeScript y Vite.
- Pruebas del registro: apertura bajo demanda, cierre sin guardar, permiso denegado, bloqueo durante guardado y actualización/reinicio tras éxito.
- Pruebas de bandejas: conservación de categoría y bono fijo, filtros y formularios específicos.
- Pruebas existentes de referidos, llamadas, tarjetas, puntualidad y demás pantallas de Compensaciones, sin ejecutar las suites de backend.
- Ajustes de pruebas: preparar catálogo de bancos en autocompletado y esperar la animación de salida antes de comprobar desaparición de una fila del historial.
- DOM local: Llamadas, Referidos, Colaborador del mes por atenciones y Puntualidad, usando la sesión existente. Sin altas de datos.

## Continuación funcional

1. Vistas por perfil en una misma ruta: propio para asesor, equipo autorizado para jefatura y global para administrador. Área de Pagos: consulta propia de asistencia/sueldos, según definición del cliente.
2. Contrastar permisos de ruta con alcance de datos y acciones en backend. No confundir visibilidad del botón con autorización.
3. Resolver discrepancias de reglas y fuentes identificadas en la matriz antes de modificar cálculos.
4. Conciliar cada concepto con la línea de sueldo, reversión y cierre usando datos de desarrollo identificados.

Las pantallas mantienen sus rutas y el menú autorizado actual; no se crean accesos nuevos en esta fase.
