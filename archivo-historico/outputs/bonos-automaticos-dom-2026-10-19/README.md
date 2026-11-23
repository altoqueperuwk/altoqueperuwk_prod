# Bonos automáticos: evidencia DOM y diagnóstico

**Resultado: NO FINALIZADO.** Evaluación del 18 de octubre de 2026 (Lima). Se comprobó la aplicación local con ATC y administrador, y se restauró la sesión ATC original. No se registraron operaciones, premios, pagos ni aprobaciones reales. Las instalaciones y consultas auxiliares de prueba en PostgreSQL se revirtieron.

## Bloqueos confirmados

1. Colaborador del mes por atenciones, administrador: la página muestra `Could not find the function public.f_get_compensacion_colaborador_mes_admin(...) in the schema cache`. El catálogo PostgreSQL confirma que **no existen** ni esa función ni `f_post_compensacion_colaborador_mes_validar`. No es solo un aviso de caché.
2. Colaborador del mes por calificaciones, administrador: la navegación termina en **403**. La ruta tampoco existe en el catálogo de menú. Deben desplegarse las funciones y catálogo del script 46 y asignarse los accesos correspondientes antes de la aceptación real.
3. El retorno idempotente del validador en el código fuente omite `importe`. El componente espera `result.importe`. Se reprodujo en DOM sintético un segundo clic que muestra **S/ NaN**. Esto es un defecto pendiente; no se aprobó un reconocimiento real para demostrarlo.
4. Meta SafetyPay, ATC: muestra **Período de sueldo pendiente**, monto S/ 0.00 y bono provisional “—”. No se pudo verificar una liquidación económica real con esos datos. La vista administrativa de esa ruta sigue mostrando una bandeja de evidencias manuales, no el cálculo automático por sede.

## Comprobaciones aprobadas y sus límites

| Comprobación | Evidencia | Resultado |
|---|---|---|
| Meta SafetyPay con ATC | Navegador real | Botón Registrar SafetyPay, tabla propia y seguimiento visibles |
| Formulario vacío | Navegador real | Rechaza sin código, no llama al registro de operación |
| Colaborador del mes con ATC | Navegador real | Contador personal, sin aprobación administrativa |
| Asistencia pendiente y disciplina | Componentes con fixtures sintéticos | No ofrece validación para los casos bloqueados |
| Empate | Componentes con fixtures sintéticos | Exige motivo de 10 caracteres y envía el motivo válido a un servicio simulado |
| Reparto económico | PostgreSQL, fórmula del motor instalado | S/ 300 entre 3 y 7 personas y S/ 100.01 entre 3 conservan el total exacto |
| Helper nuevo de reparto | PostgreSQL, instalación temporal revertida | Los mismos casos aritméticos pasan; el helper nuevo aún no está instalado permanentemente |
| Selección con código fuente 46 | PostgreSQL, instalación temporal revertida | Ambas variantes devuelven ASISTENCIA_PENDIENTE, con candidatos CONSERVA y SIN_DATOS; no se puede declarar ganador |

El motor económico **ya desplegado** usa una fórmula de centavos en línea equivalente al helper nuevo. La ausencia del helper, por sí sola, no demuestra que el reparto actual sea incorrecto. Se verificó su aritmética. Queda pendiente comprobar umbral, población elegible, bloqueos y llegada del importe al sueldo con datos completos en una prueba integral.

Pasaron 14 pruebas existentes de componentes y se ejecutaron 4 pruebas diagnósticas adicionales. Una de estas últimas está diseñada para reproducir el defecto NaN: que pase esa prueba significa que **el defecto se confirmó**, no que la aceptación sea satisfactoria.

## Galería real

### Meta SafetyPay, ATC
![Meta SafetyPay ATC](01-meta-safetypay-atc.jpg)

### Modal vacío: rechazo antes de registrar
![Validación del formulario](02-safetypay-validacion-vacio.jpg)

### Colaborador del mes, vista personal ATC
![Contador propio ATC](03-colaborador-mes-atc.jpg)

### Selección administrativa: función ausente
![Error administrativo de selección](04-colaborador-mes-admin-error.jpg)

### Reconocimiento por calificaciones: 403
![Sin acceso al reconocimiento por calificaciones](05-colaborador-calificaciones-admin-error.jpg)

### Meta SafetyPay, administrador
![Bandeja administrativa de evidencias](06-meta-safetypay-admin.jpg)

## Archivos verificables

- `backend-resultados.json`: catálogo real, fórmula instalada y resultados PostgreSQL.
- Archivos `*.dom.txt`: DOM capturado. `06-reintento-defecto-sintetico.dom.txt` contiene la reproducción con datos sintéticos; los demás corresponden al navegador real.
- `escenarios-dom.test.tsx`: cuatro pruebas diagnósticas reproducibles mediante `npm test -- outputs/bonos-automaticos-dom-2026-10-19/escenarios-dom.test.tsx`.
- `verificar-backend.cjs`: ejecución de desarrollo con rollback. Recibe la ruta a un módulo pg y usa el helper que exige DATABASE_ENVIRONMENT=development.

## Trabajo que falta para cerrar

Desplegar y verificar las funciones mensuales y la ruta administrativa; corregir y probar el contrato del reintento; completar los datos de asistencia/período y ejecutar selección, desempates y conciliación del bono en un entorno de prueba aislado. Las pruebas de hoy son diagnósticas: no se aplicaron correcciones al producto ni despliegues permanentes.
