# Carril B · Opciones personales
Rutas: asistencia, colaboradores (Mi ficha), referidos, otros-bonos/bono_puntualidad, otros-bonos/propuesta_innovacion, incidencias (lectura).   Perfiles probados: Facturación, ATC, Pagos, Marketing, Jefe, Administrador (por pruebas de carpeta; no en navegador).

Cambios:
- `colaboradores-page.tsx`: título "Mi ficha" (antes "Mi Ficha") para Facturación y ATC; prueba de Facturación ahora comprueba el título.
- `incidencias-page.tsx`: para Facturación, título "Incidencias del equipo" (igual al menú), sin formulario de registro ni aviso "No hay reportes para registrar", tarjeta "Penalidades Aprobadas" en lugar de Descuentos, sin "Bonos a Reportantes", y filtro de Estado solo Pendiente/Aprobado/Rechazado. Prueba nueva.
- "Importe" visible reemplazado por "monto" en `colaborador-popup-content.tsx`, `colaboradores.service.ts` (+ prueba), `bono-automatico-page.tsx`, `innovacion-info-dialog.tsx` (+ prueba).
- `referidos-page.tsx`: tarjeta "Comisión Validada" pasa a "Monto validado" (vocabulario Bono/Penalidad).
- Sin cambio (ya cumplían): Asistencia (no muestra montos; tardanza sin tarifa en front), Referidos (0.40 % y 1 % en el diálogo informativo, cabecera Monto efectivizado), Puntualidad (Monto por servidor), Innovación (estados Pendiente/Aprobado/Rechazado), `colaborador-card` (solo lectura para Facturación), tablas con `CompensacionDataTable` sin scroll vertical interno.

Verificado de verdad: `tsc --noEmit -p tsconfig.app.json` limpio. `vitest` de asistencia, colaboradores, incidencias y evidencias (referido, puntualidad, otros-bonos, innovacion, bono-automatico): todo verde con `--testTimeout=30000 --maxWorkers=2` (con el timeout por defecto hubo 7 timeouts por carga de los otros agentes, no fallos).
No verificado / límites: nada visto en navegador (sin usuario Facturación a mano). El detalle de incidencia sigue ofreciendo "Presentar descargo" si el servidor lo permite al responsable (no se tocó). Los textos 0.40 %/1 % del diálogo de Referidos son texto fijo del diálogo, compartido por todos los perfiles.
Pedidos a compartidos: B-1 (cabeceras "Trabajador"/"Asesor" -> "Colaborador" en `incidencia-columns.tsx`).
Decisiones para el usuario: (1) ¿Se renombra "Mi Ficha" a "Mi ficha" también en el título de ATC? Se hizo para ambos. (2) Filtro de Estado de Incidencias para el resto de perfiles repite etiquetas (Borrador=Pendiente, Anulado=Rechazado) y mantiene Liquidado; no se tocó porque el servidor filtra por valor exacto. (3) Prettier reescribió `incidencias-page.tsx` en 3 bloques de formato.
