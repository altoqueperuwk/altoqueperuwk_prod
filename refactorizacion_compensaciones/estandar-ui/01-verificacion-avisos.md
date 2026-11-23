# 01 · Verificación de Avisos

Fecha: 17/11/2026. Alcance: avisos de Compensaciones; no certifica la homologación de estados, tablas, filtros ni modales de los pasos siguientes.

## Resultado implementado

- Centro por página con los cinco tipos del contexto maestro, títulos y duraciones existentes.
- Cola aprobada por el usuario: errores primero, validaciones después y los demás por orden de llegada; sin duplicar avisos pendientes.
- Los mensajes declarativos se retiran cuando desaparece su causa. Los controles de reintento y las confirmaciones con botones se conservan.
- Texto corrido, sin listas; los mensajes de error del servidor se conservan. Se eliminaron los estados locales que solo presentaban mensajes.
- El panel QR compartido usa el centro en Compensaciones y conserva su presentación anterior en Atención al Cliente.
- Inventario vigente: [01-inventario-avisos.md](01-inventario-avisos.md). No quedan `addToast`, `useToast` ni `InlineAlert` en los componentes de Compensaciones. El `role="alert"` de la confirmación de cuentas se conserva porque solicita una decisión.

## Comprobaciones automáticas

- `npx tsc --noEmit` y `npx tsc -p tsconfig.app.json --noEmit`: sin errores.
- Prettier aplicado a los archivos tocados, conservando los finales de línea originales.
- Ejecución amplia de `src/features/compensaciones`, `src/components` y `src/features/atencion/mi-enlace-qr`: 1461 pruebas correctas, dos fallos de expectativas de texto y 14 omisiones de integración. Los dos fallos buscaban mensajes sin el punto final del estándar. Se corrigieron únicamente esas expectativas y se repitieron completas ambas suites: 35 pruebas correctas, cero fallos. No se presenta esta comprobación en dos ejecuciones como una única ejecución completamente verde.
- Comparación contra el estado anterior sin ocultar ni descartar cambios del usuario: había ocho fallos de expectativas antiguas en `incidencia-formulario`, `cliente-autocompletar` y `marketing-routing`; esas expectativas se actualizaron sin cambiar las reglas. Las pruebas de Liderazgo y SafetyPay pasaron en esa comparación; no se atribuyen regresiones nuevas a timeouts previos.
- Se comprobó la compatibilidad del QR fuera del centro de Compensaciones con su proveedor clásico.

Las pruebas de integración que requieren una conexión PostgreSQL explícita permanecen desactivadas. No se ejecutó SQL ni se modificaron registros reales.

## Comprobaciones visuales realizadas

La sesión de Jefe de Sede fue iniciada por el usuario. En Llamadas se pulsó Guardar sin datos y se comprobó el aviso real de validación, sin crear un registro. Se comprobó esa pantalla a 1280 px sin desborde horizontal.

Un banco temporal, con los componentes reales y sin servicios ni conexión a datos, permitió verificar éxito, validación, error, aviso e información, cierre manual y barra de autocierre. Se revisó a 1280 px en tema claro y a 1024 px en tema oscuro, sin desborde horizontal ni errores nuevos de consola.

![Aviso de validación del componente real en tema oscuro](verificacion/01-aviso-validacion-oscuro.jpg)

**Pendiente visual:** provocar éxito, validación y error en cada ruta y perfil, y comprobar cada pantalla real a 1024 px. El banco compartido y las pruebas automatizadas no sustituyen esa revisión. Por ello, el criterio visual por pantalla del documento 07 no se marca como completado globalmente.

## Alcance protegido y continuidad

Se compararon hashes de 225 archivos protegidos de Operaciones y SQL: sin cambios respecto al inicio de esta tarea. También permanecen intactos los 76 archivos `.ts` de dominio de Compensaciones comparados; no se cambiaron cálculos, servicios ni políticas de permisos. No se activó la identidad marino/dorado en rutas nuevas. No se hicieron commits ni push.

El paso 02 exige presentar el diccionario global de estados y esperar aprobación del usuario antes de aplicarlo. Su inventario y propuesta están preparados, sin cambios de código de estados. Los pasos 03–06 permanecen sin iniciar.
