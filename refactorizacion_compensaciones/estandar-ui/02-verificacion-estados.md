# 02 · Verificación de Estados

17/11/2026. El usuario aprobó distinguir etapas y conservar Válida/Liberada. Las tablas de [diccionario](02-propuesta-diccionario.md) documentan textos y tonos autorizados.

## Implementado

- Diccionario por dominio en `src/features/compensaciones/shared/compensacion-estados.ts`; `estadoVisual` traduce solo presentación y `textosEstado` conserva las claves de filtros/RPC.
- `CompensacionEstado` utiliza el `StatusBadge` existente: forma rectangular, peso normal, sin cortes de palabra y detalle en tooltip. No se duplicó el componente base.
- Asistencia, registros, correcciones, bonos, referencias de operación, periodos, liquidaciones, pagos, cierres y exportaciones usan dominios separados. Corregir, aprobar, liquidar y pagar no se confunden.
- Datos como cargo, sede, códigos y tipo de concepto usan gris neutro. El piloto mantiene su excepción de aprobación y comisión. Se conservaron las condiciones y claves de negocio, columnas y acciones.
- Los valores desconocidos usan Pendiente/ámbar; la aprobación de Registro Nuevo conserva Por aprobar/ámbar. Un desconocido nunca se convierte en aprobado o pagado.

## Verificación

- Fundación y componentes dirigidos: 297 pruebas correctas; cubren códigos conocidos, desconocidos, normalización, excepciones por dominio, asistencia y estados financieros.
- Última ejecución amplia de Compensaciones, componentes y QR: 1720 pruebas correctas, 19 fallos y 14 omisiones de integración PostgreSQL. Los fallos correspondían a una importación ausente en Referidos y una expectativa de texto de Asistencia. Tras corregirlos se repitieron completas las tres suites afectadas: 56/56 correctas. No se presenta este resultado en dos ejecuciones como una única ejecución en verde.
- `npx tsc --noEmit` y `npx tsc -p tsconfig.app.json --noEmit`: sin errores tras corregir la importación. Ningún fallo nuevo se atribuyó a los timeouts históricos.
- Prettier aplicado conservando los finales de línea originales.
- Se comprobaron en navegador Llamadas y Error en Registro o Código con la sesión de Jefe de Sede; ambas tablas estaban vacías. No se crearon registros, aprobaron consecuencias ni cambiaron importes.
- Banco visual con componentes reales y valores genéricos: 1280 px claro y 1024 px oscuro, sin desborde horizontal; tooltip de Liberada comprobado. El tema oscuro se verificó con la clase real `dark-mode` del proyecto. Sin errores de consola en el banco.

![Estados en tema oscuro](verificacion/02-estados-1024-oscuro.jpg)

La comprobación visual del banco no sustituye la aceptación de cada ruta con registros y perfiles distintos. Esa cobertura sigue pendiente y se debe completar durante la migración por ruta. No se activó marino/dorado en rutas nuevas ni se hicieron commits o push.

La comparación de llamadas a servicios contra el respaldo anterior al paso 02 no detectó cambios. Los 225 archivos protegidos de Operaciones y SQL conservan sus hashes iniciales. No se ejecutaron escrituras en base de datos.
