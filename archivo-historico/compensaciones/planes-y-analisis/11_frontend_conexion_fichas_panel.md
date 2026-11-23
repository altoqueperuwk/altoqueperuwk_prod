# F1/F2 — Conexión frontend de fichas y panel de asistencia

Fecha: 2026-10-03. Entrega parcial: conexión de consultas y presentación mínima de los nuevos datos; no es la aceptación completa del rediseño legacy.

## Consultas conectadas

| Consumidor | RPC | Contrato |
|---|---|---|
| `colaboradoresService.getList` | `f_get_tb_compensacion_colaborador_ficha` | `B2_01` |
| `asistenciaService.getJornadas` | `f_get_tb_asistencia_panel` | `B2_02` |

Se conservan filtros, búsqueda, rango y paginación. El adaptador de colaboradores admite fecha de referencia opcional; la pantalla sigue utilizando la fecha por defecto del backend. El selector de colaboradores de Evidencias comparte `getList`: conserva sus campos de identidad y asignación y también requiere B2_01. No se cambia el registro de evidencias.

Una versión de contrato incompatible produce un error explícito. No hay fallback silencioso a las consultas viejas ni a un archivo global sin relación con las filas visibles.

## Colaboradores

- La ficha recibe jornada, compensación, reglas de referencia, versión de matriz, excepción vigente, cuentas vigentes enmascaradas y permisos por fila.
- Un sueldo mensual nulo permanece nulo: una tarifa diaria o una matriz sin publicar no se presenta como S/ 0.00.
- La ficha etiqueta la compensación como referencia, **no liquidación**, y muestra horario configurado, tolerancia, refrigerio y cuentas enmascaradas.
- Las cuentas de referencia tienen un DTO distinto del formulario editable. No se inventan titular, estado o números completos.
- Crear/editar dependen de capacidades booleanas explícitas del backend. La edición inline se habilita solo si todas las filas actuales permiten editar; la mutación también comprueba la fila. La RPC sigue siendo la autoridad final.
- `FilterBar.hideNew` es opcional y conserva el comportamiento anterior en los otros módulos.
- Los flujos existentes de asignación y cuentas conservan sus RPC; esta entrega no rediseña sus permisos específicos ni los acepta como validados integralmente.

## Asistencia

- La cabecera proviene del mismo panel autorizado y filtrado que la tabla. La pantalla **deja de llamar `getCargas()`** para construirla; no se elimina ese método independiente.
- Se distingue ausencia de carga vinculada, acceso restringido y error de consulta.
- La fecha mostrada corresponde a confirmación; la actualización de jornadas se presenta por separado.
- Se muestran jornadas visibles vinculadas al archivo, no totales globales de filas válidas/duplicadas que este contrato no entrega.
- Si hay varias cargas, se explica que el archivo mostrado es el más reciente y no el origen de todas las filas.
- Los horarios se etiquetan como configurados actualmente. No se reconstruye una jornada histórica ni se recalcula tardanza desde la tolerancia actual.
- La tabla presenta `estado_entrada` y `estado_salida` entregados por backend, además del estado del día. No cambia cálculos, marcas ni autorización de extras.
- Importación y solicitud/resolución de correcciones mantienen las RPC anteriores.

Ambas pantallas descartan respuestas obsoletas y respuestas posteriores al desmontaje. La cabecera se limpia al iniciar otra consulta para no mostrar el archivo del filtro anterior.

## Verificación ligera

Sin `npm run build`, sin fixtures persistentes y sin llamadas a producción.

```powershell
npx vitest run src/features/compensaciones/colaboradores/colaboradores.service.test.ts src/features/compensaciones/colaboradores/colaboradores-page.test.tsx src/features/compensaciones/asistencia/asistencia.service.test.ts src/features/compensaciones/asistencia/asistencia-page.test.tsx
npx tsc -p tsconfig.app.json --noEmit --pretty false
```

30 pruebas focalizadas aprobadas: adaptadores RPC y pantallas React con respuestas simuladas. Cubren parámetros, valores nulos, cuentas enmascaradas, permisos, errores/versiones, restricciones PROPIO, varios horarios/cargas, estados separados y respuestas obsoletas. Las pruebas de pantalla aíslan componentes visuales y formularios: **no reemplazan la inspección DOM del navegador, una prueba HTTP real ni las pruebas CRUD**.

## Despliegue y pendientes

No se modificó ni compiló SQL en esta entrega. Los contratos backend ya fueron aplicados previamente en desarrollo; producción sigue pendiente de migración autorizada según los documentos B2-01/B2-02. Desplegar este frontend exige esas dos RPC en el destino; conservar las consultas anteriores para otros consumidores.

Siguiente bloque: tarjetas de Colaboradores y distribución visual legacy, revisión de acciones laborales/historial, presentación completa de reglas de compensación y pruebas DOM con datos controlados de desarrollo. La integración con respuestas simuladas no prueba un recorrido operativo real en una base vacía. No publicar matrices ni crear colaboradores/cargas en producción para completar esta validación.
