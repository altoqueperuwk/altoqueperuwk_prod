# TikTok Live · 18/11/2026 · 🔄 Verificación parcial

Antes → después: al navegar desde Registro Nuevo se perdía `atk-brand`; el piloto compartido ahora la activa también en modo TikTok. La ayuda antes mostraba S/0.70 para todos; ahora ATC ve S/0.70, Jefe S/0.30 por cliente propio y Admin la configuración del beneficiario. Sin duplicar tabla, filtros, KPI ni estilos. Integración mínima del orquestador en `atenciones/clientes-nuevos-page.tsx` y `captacion-info-dialog.tsx`.

| Criterio | Resultado y evidencia |
| --- | --- |
| 1 Identidad | ✔ `html.atk-brand` observado; capturas claras/oscuras. |
| 2–4 Estados, vocabulario, servicio | ✔ Implementación compartida del piloto y pruebas; ✖ sin comprobar todos los estados con filas reales en pantalla. |
| 5 Avisos | ✔ Validación y éxito en pruebas simuladas; ✖ error y éxito no provocados en navegador. |
| 6–7 Tabla y filtros | ✔ DataTable compartido, periodo mensual y filtros del piloto. |
| 8 Modales | ✔ Ayuda abierta y cerrada con X en ATC, Jefe y Admin; tarifas por perfil. Adjunto obligatorio verificado por prueba. |
| 9 KPI | ✔ Mismos componentes del piloto. |
| 10 Responsive | ✔ 1280/1024 claro/oscuro sin desborde del documento en ATC. |
| 11 Perfiles | ✔ ATC/Jefe con captura; Admin sin Guardar, ayuda de beneficiario. ✖ No se ejecutaron altas/aprobaciones reales por perfil. |

Pruebas dirigidas: 22 correctas, 1 omitida (backend con entorno externo), incluidas tres tarifas/ayudas por perfil; avisos React `act` en pruebas del piloto. Tipos de aplicación sin errores. No se tocaron fixtures persistentes. Capturas recortadas antes de las filas para evitar datos personales.

Evidencia: [1280 claro](1280-claro.jpg), [1280 oscuro](1280-oscuro.jpg), [1024 claro](1024-claro.jpg), [1024 oscuro](1024-oscuro.jpg), [Jefe](jefe-1280.jpg), [ayuda Jefe](jefe-ayuda-1280.jpg), [Admin](admin-1280.jpg). Los ✖ mantienen la opción en 🔄.
