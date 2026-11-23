# 04 · Colaboradores

Ruta: `/compensaciones/colaboradores`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `colaboradores/colaboradores-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| DNI | `numeroDocumento` | DNI | ya es común |
| Nombre Completo | `nombreCompleto` | **Colaborador** | G2 |
| Cargo | `cargo` | Cargo | ya es común |
| Sede | `sede` | Sede | ya es común |
| Horario | `horario` | Horario | ya es común |
| Estado | `estadoNombre` | Estado | ya es común |
| Vigencia Laboral | `vigencia` | Vigencia Laboral | ya es común |

## `colaboradores/cuentas-ficha.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Banco | `idBanco` | Banco | ya es común |
| Tipo | `tipoCuenta` | Tipo | ya es común |
| Nro. de Cuenta | `numeroCuenta` | Nro. de Cuenta | ya es común |
| Principal | `esPrincipal` | Principal | ya es común |

## `colaboradores/equipos-panel.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| Jefe Responsable | `jefeNombre` | **Jefe** | G4 |
| Colaborador | `subordinadoNombre` | Colaborador | ya es común |
| Desde | `fechaDesde` | Desde | ya es común |
| Hasta | `fechaHasta` | Hasta | ya es común |

