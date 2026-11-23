# 07 · Chats por DNI

Ruta: `/compensaciones/chats-dni`

Levantamiento de cabeceras de datatable (estado actual) y cabecera común propuesta. Reglas `G…` definidas en [00-glosario-columnas.md](00-glosario-columnas.md).

## `chats-dni/chats-dni-page.tsx`

| Cabecera actual | Clave de datos | Cabecera común | Regla |
|---|---|---|---|
| DNI | `documento` | DNI | ya es común |
| Cliente | `cliente` | Cliente | ya es común |
| Fecha de atención | `fecha_atencion` | **Fecha** | G7 |
| ATC | `colaborador` | **Colaborador** | G2 |
| Estado | `estado` | Estado | ya es común |
| Acciones | `acciones` | Acciones | ya es común |

