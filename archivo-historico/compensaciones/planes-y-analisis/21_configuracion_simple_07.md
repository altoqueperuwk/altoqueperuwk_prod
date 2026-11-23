# CONFIG-SIMPLE-07 — bono compartido automático

2026-10-04. Aplicado exclusivamente en desarrollo. Sin cambios estructurales, semillas ni usuarios. Los fixtures se revierten; el COMMIT conserva únicamente tres definiciones y los helpers privados sin acceso directo.

## Regla implementada

- BONO_META_AREA entra en la simulación/liquidación sin registrar una evidencia manual.
- Umbral configurable (80% si falta), bolsa fija efectiva al último día del mes y tope si existe. Meta inexistente/cero bloquea el cálculo.
- Fuente: EFECTIVIZACION pagada con ruta final safetypay. Fecha pagado → depósito → registro, calendario America/Lima. Excluye eliminadas, POS, otras rutas y pendientes.
- Identidad: gestor → registrador de tb_usuario, colaborador y asignación vigente en la fecha de operación. No modifica tb_usuario.
- Deduplicación de familia directa COALESCE(id_operacion_padre,id), priorizando el hijo pagado. Cadenas multinivel o matches sin padre necesitan conciliación posterior; no afirmar que están cubiertos.
- Población: Atención al Cliente presencial, activo/asignado al cierre del mes, al menos 15 días pagables en sede/plan y sin fraude digital aprobado. Asistencia pendiente de un candidato bloquea el reparto; ausencias/domingo no cuentan.
- Centavos sobrantes por id interno: suma exacta de la bolsa, sin exponer ids en pantalla.
- Bono manual aprobado del mismo concepto/beneficiario/mes bloquea el automático; requiere revisión, sin borrar registros históricos.
- Detalle con meta/regla/población en datos_origen; la función existente de guardado copia este JSON al snapshot. Pruebas del bloque verifican simulación, no todo el recorrido persistido/pago/cierre.

## Inferencias explícitas de beta

- Mes sin meta hereda la última activa conocida del plan/sede; se devuelve periodo_origen y meta_heredada. Para un mismo mes se prioriza borrador, luego versión más reciente. No exige publicar una versión ni reescribe liquidaciones previas.
- Bolsa mensual reconocida al fin del mes, sin prorrateo diario de cambios de tarifa. Recalcular la sede completa tras modificar meta/bolsa/asistencia antes de aprobar pagos.
- Atribución por gestor/registrador y sede histórica de asignación: la fuente no tiene sede operativa directa.

## Pruebas y migración

- [Resultado aplicado: 162 comprobaciones](ejecuciones/CONFIG-SIMPLE-07-2026-10-04T13-18-15-745Z/resultado.json).
- Nuevos casos: frontera 79.9/80%, uno/dos asesores, centavos, mínimo de días, asistencia pendiente, tope, fuentes excluidas, padre/hijo, eliminadas, gestor, falta de asignación, remoto, timezone, herencia y meta cero. Regresiones 04–06 y B2-01 incluidas.
- Helpers sin EXECUTE para PUBLIC/anon/authenticated; motor conserva controles existentes.
- Aplicación selectiva: SQL 23 meta_evaluar → SQL 30 meta_area_calcular → SQL 30 liquidacion_simular. No ejecutar archivos completos/semillas sobre producción.
- scripts/aplicar-configuracion-simple-07.cjs valida por defecto con ROLLBACK; --apply-development permite COMMIT solo si DATABASE_ENVIRONMENT=development. Baseline/rollback en carpeta del resultado. El generador DROP final solo consulta; no se ejecutaron DROP.
- Un intento intermedio falló por modalidad ficticia VIRTUAL. Se revirtió y corrigió a REMOTO antes del COMMIT válido.

## Pendientes reales

1. Jefatura: reforzar meta + calidad/cuotas al aprobar evidencia; no hay integración automática con Pancake.
2. Desactivar nuevas evidencias manuales de bolsa y conciliar existentes.
3. Consistencia por sede ante cambios concurrentes y operaciones tardías.
4. Catálogo editable automático, consumidores restantes y retiro de configuración avanzada sin perder accesos/horarios/conceptos.
5. Recorrido persistido Configurar → Actividad → Liquidación → Pago → Cierre → Reporte y DOM desktop/móvil.

Frontend: 19 pruebas de Configuración aprobadas. DOM confirmó los nuevos textos de metas y consola sin errores; no se guardaron parámetros ni se aprobaron/pagaron datos mediante UI. Esta observación no acredita el recorrido integral. npm run dev encontró 5173 ocupado; se verificó Vite del mismo proyecto (PID 22392) y se reutilizó. No build ni cambios productivos. Mantener estimación conservadora ~70% hasta cerrar brechas restantes; no eliminar matrices históricas.
