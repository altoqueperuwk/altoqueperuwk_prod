# 09 · Decisiones

## Cerradas (por el usuario, en la definición de Marketing)

- Campañas se separa en dos entradas: **Video Viral** y **Recuperación**.
- Recuperación: Marketing registra al cliente con evidencia; el sistema verifica los 60 días de inactividad con las operaciones; **valida el Jefe de Tienda**.
- Alerta Temprana: **aprueba el Jefe de Tienda**; de su aprobación nacen el bono de Marketing (S/ 0.50) y la penalidad del asesor responsable.
- Se agrega **Puntualidad y Disciplina** al menú e **Incidencias de solo lectura** con sus propias incidencias; la flecha de Uniforme e Indisciplina lleva ahí.
- Métricas del video cargadas a mano con evidencia (sin API de redes sociales).
- TikTok Live reutiliza la pantalla compartida con la regla de Marketing (S/ 1.00).
- Un solo estado de acción (Pendiente, Aprobado, Rechazado); "Monto", no "Importe".
- SQL en desarrollo se instala directo; sin commit hasta que el usuario lo pida.

## Abiertas (no bloquean la Ola 0; se aplica la propuesta si no hay respuesta)

| Id | Tema | Propuesta por defecto |
| --- | --- | --- |
| D-1 | **Quién valida hoy Recuperación y Alerta Temprana en el servidor** (SQL 91–93) frente al Jefe de Tienda decidido | El carril D lo revisa e informa; no se cambia el servidor sin que el usuario lo confirme |
| D-2 | **Cómo se separa el menú**: dos opciones del servidor (`video_viral`, `recuperacion_cliente`) frente a una sola entrada que hoy oculta Recuperación cuando Video Viral está asignado (`compensacion-destinos.ts`) | Dos entradas visibles para Marketing (las dos rutas ya están permitidas); el filtro que oculta Recuperación deja de aplicar a este perfil |
| D-3 | **Datos de prueba persistentes** en desarrollo para Marketing (campaña, cliente de Recuperación, alertas, incidencia), marcados `PRUEBA-MARKETING` con `--limpiar` | Hacerlo, como en Pagos; pedir confirmación al usuario antes del carril D3 |

## Pendientes menores heredados

- Validadores de Uniforme e Indisciplina para Marketing: el patrón de Facturación mostró "Valida: Gerencia"; confirmar si aplica a Marketing (propuesta: igual, `valida: "Gerencia"`).
- Visual del Jefe de Tienda revisando Alerta Temprana: depende de datos y menús del usuario de Jefe de Sede en desarrollo.

## Decisiones de la Ola 4 (19/11/2026, orquestador)

- Facturación: el filtro de estado de Referidos e Innovación se mantiene por clave exacta del servidor; los estados ocultos (Anulado, Borrador, En revisión) se ven con "Todos". No se agrega SQL.
- Marketing: "Conversación" del formulario de Alerta Temprana es la referencia obligatoria del chat, no un motivo; no se cambia.
- Marketing: la primera falta de Uniforme/Indisciplina del mes no descuenta (regla del servidor); el Dashboard lo muestra como "Pierde Puntualidad".
- Marketing: la Recuperación aprobada de prueba queda "En revisión" porque su fuente no cumple; se conserva como ejemplo del bloqueo.
- Pagos: la ayuda con monto por cargo cubre penalidades; los bonos se quedan solo con la regla (su tarifa vive en reglas de cálculo, no en un monto fijo).
- Pagos: no hay Asistente Virtual en desarrollo; se verificó por simulación dentro de ROLLBACK.
- Rendimiento: las RPC miden 0.2–2 s; picos de 20 s en el navegador coinciden con recargas de esquema de PostgREST tras instalar SQL. Sin cambios.
