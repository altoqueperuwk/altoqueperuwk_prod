# Puntualidad: pruebas DOM del 14 de octubre de 2026

## Alcance y entorno

- Pantalla: `/compensaciones/otros-bonos/bono_puntualidad` (Personal → Puntualidad).
- Supabase de desarrollo: `ouehhtlrcvcixurgonrb`, confirmado en la URL configurada.
- Navegador visible durante la prueba, sesión existente de Administrador.
- No se modificaron código de aplicación, SQL, permisos, cuentas ni contraseñas.
- No se aprobaron, liquidaron ni pagaron bonos. El enlace de sustento es sintético y está identificado como QA.

## Comprobaciones realizadas

| Caso | Resultado observado |
|---|---|
| Navegación Personal → Puntualidad | Carga la pantalla individual, sin combinar otros tipos de bonos. |
| Estado inicial | Tabla vacía, métricas en cero. |
| Guardar sin beneficiario | Mensaje «Selecciona al colaborador beneficiario»; no registra el caso. |
| Guardar con fecha vacía | Mensaje «La fecha del evento es obligatoria»; no registra el caso. |
| Borrador con título y descripción QA | Persiste y reinicia los campos del formulario. |
| Detalle del borrador | Muestra beneficiario, sede, autor, título, descripción y tarifa conservada de S/ 150.00. No es un importe aprobado. |
| Enviar borrador sin sustento | No avanza: conserva estado Borrador. La función SQL de envío exige evidencia para este concepto. La interfaz no expone el motivo concreto del error. |
| Guardar y enviar con sustento QA | Persiste en Pendiente, con un sustento y registro Enviado en el historial. |
| Rechazar sin comentario | Mensaje «Ingresa el motivo o comentario»; conserva estado Pendiente. |
| Intentar aprobar desde el mismo autor | No se aprueba; conserva Pendiente y S/ 0.00 aprobado. La interfaz muestra «No fue posible actualizar la evidencia». El SQL contiene la prohibición de autoaprobación; el mensaje genérico no permite confirmar desde DOM el detalle exacto de la respuesta backend. |
| Fechas de consulta invertidas | Mensaje «La fecha hasta no puede ser anterior a la fecha desde». |
| Buscar `QA DOM` | Muestra únicamente los dos registros QA principales. |
| Filtrar Pendiente y consultar | Muestra únicamente el registro enviado; las métricas se ajustan al filtro. |
| Recargar el documento | Los dos registros QA y el borrador técnico anulado siguen guardados. |
| Vista final | Búsqueda `QA DOM`, estado Todos y octubre de 2026: dos filas, una Pendiente y una Borrador. |

## Datos conservados para revisión visual

1. **QA PUNTUALIDAD 14-10-2026 · Borrador**: fecha de evento 14/10/2026 10:00, beneficiario Administrador. Sin sustento; permanece en Borrador.
2. **QA PUNTUALIDAD 14-10-2026 · Pendiente con sustento**: fecha de evento 14/10/2026 10:30, beneficiario Administrador. Enlace sintético `https://example.com/qa/puntualidad-2026-10-14`; permanece en Pendiente.
3. Un borrador técnico se creó durante la primera comprobación de vaciado de fecha: el primer método de interacción no vació el control. Se anuló exclusivamente ese registro propio, dejando motivo QA en el historial. No se eliminó ni valorizó. Se puede revisar limpiando el filtro de búsqueda.

Las descripciones aclaran que son pruebas de desarrollo, no acreditan asistencia o puntualidad reales y no deben liquidarse ni pagarse.

## Hallazgos de interfaz

- El autor todavía ve el botón Aprobar para su propio registro; el intento no cambia el estado, pero el mensaje es genérico. Conviene ocultar o deshabilitar esa acción y explicar el bloqueo.
- Los errores del servicio Supabase son objetos que no necesariamente son instancias de Error. Los manejadores usan mensajes genéricos y ocultan causas útiles, como el sustento requerido antes de enviar.
- El formulario no indica que el sustento sea obligatorio al enviar: aparece dentro de «Notas y sustento adicional». El borrador sí puede guardarse sin sustento.
- En el ancho actual del panel del navegador, la tabla requiere desplazamiento horizontal para ver Estado y Acciones. La vista final quedó desplazada hacia esas columnas.

## Pruebas automatizadas relacionadas

Se ejecutaron 25 pruebas existentes, todas correctas, en cuatro archivos:

- `otros-bonos-page.test.tsx`
- `otros-bonos-navigation.test.ts`
- `evidencia-tarifa.test.ts`
- `evidencia-jefatura.test.tsx`

Son regresiones relacionadas de navegación, tarifa y revisión; no equivalen a 25 pruebas nuevas o exclusivas de Puntualidad.

## Pendiente para cobertura integral

- Repetir registro y visibilidad con Atención al Cliente y jefe de sede; esta ronda DOM usó solamente la sesión Administrador.
- Aprobar/rechazar desde otro revisor autorizado, comprobar cálculo por cargo e historial completo.
- Comprobar reglas mensuales: duplicados aprobados, período cerrado, faltas/tardanzas, disciplina y relación con asistencia real.
- No se considera demostrada por esta ronda la elegibilidad mensual ni el pago del bono.

## Captura final

![Tabla con los casos QA en Pendiente y Borrador](D:/empresa/altoqueperuwk_prod/refactorizacion_compensaciones/ejecuciones/puntualidad-dom-2026-10-14/final.jpg)
