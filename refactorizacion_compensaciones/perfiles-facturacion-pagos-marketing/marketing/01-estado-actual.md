# Marketing · estado actual

Perfil: rol 6, cargo Diseño y Marketing (sueldo S/ 1,500). Sin acceso a Sistema, Reportes ni Dashboard de Operaciones.

## Menú real (sesión de desarrollo)

Centro de Trabajo, Dashboard, Asistencia, Referidos, Propuesta de Innovación, TikTok Live, **Campañas de Marketing**, **Alerta Temprana**. No tiene Operaciones.

Rutas permitidas por `marketing-route-policy.ts`: resumen, asistencia, mis-bonos-descuentos, referidos, video_viral, recuperacion_cliente, alerta_temprana, tiktok_live, propuesta_innovacion. (`mis-bonos-descuentos` está permitida pero se retira del menú.)

## Conceptos del catálogo (servidor)

| Código | Concepto | Tipo | Esquema 12 |
|---|---|---|---|
| BONO_PUNTUALIDAD | Bono Puntualidad y Disciplina | Bono | S/ 50 |
| BONO_VIDEO_VIRAL | Bono por Video Viral | Bono | S/ 50 (10,000 vistas, 500 likes, 5 comentarios) |
| BONO_INNOVACION | Propuesta de Innovación | Bono | S/ 50 |
| BONO_RECUPERACION | Recuperación | Bono | S/ 5 por cliente inactivo (+60 días) |
| COMISION_ALERTA_TEMPRANA | Co-Fiscalización / Alerta Temprana | Bono | S/ 0.50 por alerta; se descuenta al asesor responsable |
| COMISION_REFERIDO | Referido | Bono | 0.40 % |
| COMISION_TIKTOK_LIVE | TikTok Live | Bono | S/ 1.00 |
| MKT_UNIFORME | Falta de Uniforme Completo | Penalidad | S/ 10 |
| MKT_INDISCIPLINA | Indisciplina Recurrente Activa | Penalidad | S/ 15 |

Marketing **no tiene Tardanza** en el Esquema ni en el catálogo. Los nueve conceptos del esquema ya existen.

## Pantallas vistas

| Pantalla | Cabeceras | Observación |
|---|---|---|
| Dashboard | Fecha · Concepto · Tipo · Origen · Detalle · Estado · Monto · Acciones | Origen vacío |
| Campañas de Marketing | Fecha · Título · Detalle · Métricas · Estado · **Estado de validación** · Monto · Evidencia · Respuesta · Acciones | En una sola página: Registrar Campaña, Registrar Video, Clientes Recuperados. Filtro de Estado con "Pendiente" y "Rechazado" repetidos y "Liquidado" |
| Alerta Temprana | Fecha · Título · Detalle · Colaborador · Estado · **Estado de validación** · Monto · Evidencia · Respuesta · Acciones | Formulario con asesor, motivo (Error de Datos, Chat sin Respuesta, Conversación), título, evidencia, descripción |

## SQL y código

SQL 91–93, 96–97 (campañas, capturas, economía y revisión, consecuencias). Código: `marketing/`, `evidencias/otros-bonos-page.tsx`.
