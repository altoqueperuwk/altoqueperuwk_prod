# Contexto de Operaciones y auditoría conceptual

Fecha de revisión: 07/11/2026. Fuente de verdad de este levantamiento: archivos
del workspace local. No se conectó a ninguna base de datos, no se ejecutaron RPC,
no se modificó código, no se compiló ni se publicó una solución.

## Lectura

1. [Mapa funcional](01_mapa_funcional.md)
2. [Inventario técnico](02_inventario_consultas_funciones.md)
3. [Modelo de datos](03_modelo_datos.md)
4. [Reglas financieras y cierre](04_reglas_financieras_cierre.md)
5. [Ciclo de vida](05_ciclo_vida.md)
6. [Visión conceptual](06_agente_conceptual.md)
7. [Vacíos y preguntas](07_vacios_preguntas.md)

Los anexos del inventario incluyen contratos y definiciones SQL completas para
trazar predicados y cálculos sin reducirlos a nombres. La extracción es estática:
una referencia léxica no prueba que una rama se ejecute ni que sea accesible.

**Verificado** significa visible en el código citado, no certificado mediante
operaciones reales. **Inferido** requiere confirmar ejecución o intención.
**Propuesto** pertenece a la visión futura. **Pendiente** expresa falta de evidencia.

El workspace tiene cambios de múltiples sesiones; este informe no certifica su
homologación con producción. Los documentos anteriores son antecedentes, no
prueba suficiente del comportamiento actual.

## Cobertura del inventario

90 archivos frontend/catálogos examinados, 119 nombres RPC referenciados,
145 nombres de función alcanzados transitivamente, 146 definiciones SQL y
31 nombres de tabla. No faltan definiciones de los nombres alcanzados dentro
del área SQL examinada. Hay dos definiciones de
`f_sync_tb_ruta_operacion_kpi_operacion`.

[inventario.json](inventario.json) conserva firmas, ubicaciones, consumidores y
dependencias para búsquedas dirigidas. El inventario Markdown incluye cuerpos
SQL completos desplegables para lectura; no son instrucciones para ejecutarlos.
Los enlaces llevan al workspace, por lo que dependen de mantener las fuentes
en esas ubicaciones. No se incluyen credenciales ni datos de clientes.
