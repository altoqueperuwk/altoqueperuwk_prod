# Jefatura: alcance por conceptos del PDF

Decisión e implementación: 09/11/2026. Esta entrega sustituye el alcance histórico de capturas de penalidad de Jefatura. No modifica importes ni cálculos económicos.

## Resultado

- Once destinos: Dashboard, Asistencia, Colaboradores, Registro Nuevo, Atención Calificada, Auditoría Activa del Equipo, Llamadas, Referidos, TikTok Live, Propuesta de Innovación y SafetyPay.
- Penalidades del jefe y bonos automáticos se consultan desde Resumen; no tienen entradas independientes. La nueva visualización para descargos queda expresamente pendiente.
- Menú, Centro de Trabajo y guard de rutas descartan permisos antiguos de Incidencias genéricas, Evidencias, Tarjetas Erróneas, Alerta Temprana, Puntualidad, Liderazgo y Mis Bonos independiente. Se conservan dependencias internas de lectura desde el Dashboard.
- Auditoría usa «Registrar Hallazgo», «Error Detectado» y «Comisión Prevista». Su bandeja contiene los hallazgos registrados por el propio jefe; no muestra Recibidos ni KPI/columnas de descuentos. El detalle no ofrece aprobación al jefe.
- Administración conserva catálogo y registro de penalidades. El jefe no registra REPO​RTE_PENALIDAD ni usa un tipo de Auditoría Activa para registrar uniforme, indisciplina o penalidades JEFE. Las modificaciones/envíos de reportes antiguos también se validan.

## Backend

SQL110 conserva las seis firmas/ACL existentes. Sustituye solamente política de rutas, contexto, catálogo, registro, validación de alcance y consulta de incidencias. Parte de las versiones revisadas de SQL93/98/86/97/82 y conserva el helper de equipo SQL109. Sin ALTER TABLE, DROP COLUMN ni ejecución de DROP FUNCTION; incluye la consulta informativa exigida por AGENTS.md.

Verificador `scripts/jefatura-alcance-pdf-development.cjs`: comprueba identidad de desarrollo y versiones base antes de ejecutar. Las pruebas instalan temporalmente el parche, invocan contratos reales con sesión de jefe y rol authenticated, crean un borrador de prueba y revierten la transacción. El modo `--apply` instala solo SQL110 después de las pruebas, con copia de las definiciones anteriores.

Instalación exclusivamente en desarrollo:
`../ejecuciones/jefatura-alcance-pdf-2026-11-09T15-00-03-049Z/resultado.json`.

## Verificación

- 160 pruebas frontend aprobadas en 10 archivos: políticas, navegación, acceso directo, centro, responsabilidades e incidencias/revisión administrativa.
- 9 grupos de comprobaciones SQL aprobados: capacidades del jefe, rutas retiradas, consultas de conceptos automáticos, catálogo, errores elegibles, rechazo de registro directo de penalidad, alta/consulta de hallazgo, imposibilidad de aprobar y conservación de Administración.
- `npm run build` correcto; conserva el aviso de tamaño de bundles.
- DOM local: Centro de Trabajo con 11 opciones; Auditoría con formulario de hallazgos y nombres actualizados; entrada directa a Uniforme redirige a 403. Resumen conserva su vista de resultados.
- Sin reportes persistentes de prueba ni cambios productivos. No se certificaron importes de nómina: el Dashboard de la sesión conserva el aviso previo de datos incompletos de Liderazgo (equipo al cierre del mes). No se modificó ese cálculo en esta tarea.
- Durante la recarga de archivos Vite/React Aria dejó temporalmente la vista vacía; se recuperó con recarga sin datos de captura ingresados. No se realizó una prueba de registro persistente por navegador.

Capturas locales: `tmp/jefatura-centro-pdf-20261109.png` y `tmp/jefatura-auditoria-pdf-20261109.png`.
