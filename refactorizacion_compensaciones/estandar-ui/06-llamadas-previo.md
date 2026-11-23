# 06 · Llamadas · Reporte Previo

17/11/2026. Segunda ruta, después del cierre de Referidos. Lectura y captura realizadas antes de los ajustes específicos.

Ruta `/compensaciones/llamadas`: `EvidenciasPage` con `category="LLAMADA"`, `LlamadaForm`, `LlamadasFiltros`, `LlamadaActions`, columnas y detalle de Evidencias. Se revisaron servicio, contexto y pruebas relacionadas. El cuerpo instalado de `f_get_tb_compensacion_evento` coincidió con SQL84.

| Área      | Situación y ajuste previsto                                                                                                                              |
| --------- | -------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Avisos    | Centro compartido, validación agrupada, bloqueo e idempotencia. Conservar requisitos y acciones autorizadas.                                             |
| Estados   | Diccionario aprobado; no cambiar valores ni significados económicos.                                                                                     |
| Tabla     | DNI, Cliente, Registrado por, Fecha, Comisión y Estado, más Acciones. Conservarlas y normalizar solo nombres completamente en mayúsculas.                |
| Filtros   | Búsqueda automática, Estado, Desde/Hasta, Periodo, Rango, Limpiar y Actualizar. Evitar consultas automáticas con fechas invertidas.                      |
| Registro  | Colaborador cuando está autorizado, DNI, Nombre, Celular opcional y acciones inline. Indicar los dos requisitos ya existentes, sin nuevas restricciones. |
| Texto     | Captura/vacío específicos de Llamadas y descripción sin fijar aprobador ni tarifa visual.                                                                |
| SQL       | Preparar documento exacto solo para filas LLAMADA; conservar otras búsquedas y categorías. Probar con reversión y pedir confirmación antes de instalar.  |
| Identidad | Conservar la paleta actual; marino/dorado fue aprobado solo para Referidos.                                                                              |

Consulta real del mes vacía, seis columnas más Acciones, sin desborde de página. Captura sin datos personales.

![Antes, 1280 px oscuro](verificacion/06-llamadas-antes-1280-oscuro.jpg)
