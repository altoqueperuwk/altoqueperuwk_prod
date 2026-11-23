# 06 · Ola 2 · Integración y QA

Empieza cuando A, B y C terminan e integran. Secuencial, con el usuario.

## 1. Verificación técnica

| Paso | Comando | Esperado |
| --- | --- | --- |
| Tipos | `npx tsc --noEmit -p tsconfig.app.json` | Sin errores |
| Pruebas de Compensaciones | `npx vitest run src/features/compensaciones` | Verde; las pruebas flojas por timeout se repiten solas antes de fallar |
| Componentes compartidos | `npx vitest run src/components` | Verde |
| Formato | Prettier solo sobre los archivos tocados | Sin diferencias |

## 2. Matriz de perfiles (navegador, desarrollo)

| Perfil | Qué se mira | Esperado |
| --- | --- | --- |
| **Facturación** | Menú completo, Dashboard con Origen y flecha, las 9 rutas, URL directa a Mis Bonos y Evidencias | Menú = 00 §2; URLs retiradas denegadas o redirigidas; ninguna flecha rota |
| Administrador | Colaboradores, Evidencias, Mis Bonos, Auditoría de Pagos | Sin cambios respecto de antes |
| ATC | Colaboradores, Asistencia, Dashboard, Incidencias | Sin cambios: "Colaboradores" conserva su nombre |
| Jefe de Sede | Dashboard, Incidencias, Referidos | Sin cambios |
| Pagos y Marketing | Dashboard, Auditoría (Pagos), Referidos | Sin cambios; Origen vacío esperado hasta que se orqueste su paquete |

El usuario inicia sesión en cada perfil o entrega las credenciales de desarrollo en el chat; no se escriben en archivos.

## 3. Pantallas a ver con captura o texto

Dashboard, Auditoría de Pagos (filtro y tabla con un registro liquidado), Mi ficha, Incidencias del equipo, Centro de Trabajo. Revisar también ancho de laptop (sin scroll vertical interno en la tabla) y modo oscuro.

## 4. Cierre

- Informe final en `informes/cierre.md`: qué se verificó de verdad, qué no, decisiones abiertas.
- Actualizar [08](08-seguimiento.md) y `../perfiles-facturacion-pagos-marketing/README.md` (estado de Facturación: implementado).
- El commit lo decide el usuario.

## 5. Ola 3 · Refinación conjunta

Ajustes de textos y visual viendo cada pantalla con el usuario. No se anticipa en la Ola 1.
