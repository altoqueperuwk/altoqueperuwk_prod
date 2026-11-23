# 09 · Decisiones del perfil Facturación

Todas resueltas por el usuario el 19/11/2026 (con la recomendación indicada). Para la definición completa ver `../perfiles-facturacion-pagos-marketing/facturacion/03-pendientes.md`.

| # | Decisión | Respuesta | Fecha |
| --- | --- | --- | --- |
| F1 | Mis Bonos y Penalidades | Se retira del menú y de la política de rutas | 19/11/2026 |
| F2 | Evidencias | Se retira | 19/11/2026 |
| F3 | Colaboradores | **Se mantiene como "Mi ficha"** (cargo, horario y cuenta de pago propios). Corrige la decisión anterior de retirarla, que partía de creer que era de apoyo | 19/11/2026 |
| F4 | Estados de Auditoría de Pagos | Solo Pendiente, Aprobado y Rechazado; "Estado de operación" deja de ser estado | 19/11/2026 |
| F5 | Registros liquidados | Estado Aprobado más marca "Liquidación" (Sí/No); el filtro Aprobado incluye los liquidados | 19/11/2026 |
| F6 | Validador de Detección de Error de Pago y Operación Extra | "Gerencia" en pantalla; en el sistema revisa Administración (sin cambio de permisos) | 19/11/2026 |
| F7 | Vista antigua `vista=responsabilidades` (FacturacionPage) | Se elimina junto con su prueba | 19/11/2026 |
| F8 | Reparto del trabajo | Ola 0 + tres carriles (A Auditoría de Pagos, B opciones personales, C Dashboard y accesos) + QA | 19/11/2026 |
| F9 | Ubicación del paquete | `orquestacion-facturacion/`; Pagos y Marketing serán carpetas hermanas que reutilizan la Ola 0 y el protocolo | 19/11/2026 |
| F10 | Orden del menú | Patrón de ATC y Jefe (General, Personal, Registros, Bonos, Control) | 19/11/2026 |

## Reglas heredadas del paquete ATC/Jefe que siguen vigentes

- Dashboard solo informativo; la edición se hace en la opción de origen.
- Tres estados de aprobación; Monto y Monto efectivizado; sin scroll vertical interno en las tablas.
- La identidad visual (marino y dorado) no se activa globalmente: sigue como está hoy.
- No `git worktree`, no commit sin pedido del usuario, nada bajo `/operaciones/*`.

## Decisiones de la Ola 4 (19/11/2026, orquestador)

- Facturación: el filtro de estado de Referidos e Innovación se mantiene por clave exacta del servidor; los estados ocultos (Anulado, Borrador, En revisión) se ven con "Todos". No se agrega SQL.
- Marketing: "Conversación" del formulario de Alerta Temprana es la referencia obligatoria del chat, no un motivo; no se cambia.
- Marketing: la primera falta de Uniforme/Indisciplina del mes no descuenta (regla del servidor); el Dashboard lo muestra como "Pierde Puntualidad".
- Marketing: la Recuperación aprobada de prueba queda "En revisión" porque su fuente no cumple; se conserva como ejemplo del bloqueo.
- Pagos: la ayuda con monto por cargo cubre penalidades; los bonos se quedan solo con la regla (su tarifa vive en reglas de cálculo, no en un monto fijo).
- Pagos: no hay Asistente Virtual en desarrollo; se verificó por simulación dentro de ROLLBACK.
- Rendimiento: las RPC miden 0.2–2 s; picos de 20 s en el navegador coinciden con recargas de esquema de PostgREST tras instalar SQL. Sin cambios.
