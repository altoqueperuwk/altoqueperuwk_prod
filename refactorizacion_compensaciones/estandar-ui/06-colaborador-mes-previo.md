# 06 · Colaborador del Mes · Revisión Previa

17/11/2026. El usuario confirmó el login con Administrador y se comprobó la pantalla en desarrollo. Este documento conserva la revisión previa. Después el usuario aprobó «Homologar ahora con los estados propuestos»; ejecución en [verificación](06-colaborador-mes-verificacion.md).

## Alcance real

`/compensaciones/otros-bonos/colaborador_mes_atenciones` monta `PancakeAdjudicacionPage` mediante `OtrosBonosPage`. Incluye configuración de páginas/identidades/mapeo, carga de originales, sustento, certificación y adjudicación; no es la ficha personal de ATC. ATC redirige esta opción al Dashboard. La variante administrativa de calificaciones comparte la misma página.

Se leyeron página, panel, servicio y los estados de SQL79. La captura previa muestra el formulario, sin importar archivos ni configurar/certificar/adjudicar datos. No se copiaron nombres o documentos de candidatos a este informe.

El paso 06 indica «Revisar con el usuario antes de empezar» para Pancake. Se solicita decisión antes de homologar este componente compartido. La autorización para instalar SQL130 no se extiende a este flujo económico.

## Propuesta de UI

- Reutilizar paneles, controles compactos, nombres, cifras alineadas y estados compartidos.
- Conservar todos los campos, seis columnas y ambas modalidades. No activar marino/dorado.
- Adjuntar el original mediante popup y conservar su selección local; mantener los requisitos actuales de configuración, mapeo, sustento y certificación.
- Agrupar validaciones de entrada sin cambiar sus criterios, ni alterar llamadas RPC, firmas, permisos, versión de ranking o decisiones de adjudicación.
- Aplicar el ajuste compartido a las dos entradas administrativas que ya montan esta página; documentar ese efecto, sin migrar otra pantalla independiente.

## Estados de ranking propuestos para aprobación

Estos estados describen la preparación del ranking, no aprobación ni pago del bono. La elegibilidad por puntualidad reutilizará el diccionario ya aprobado (`CONSERVA`, `PERDIDO`, `SIN_DATOS`, etc.), conservando sus motivos.

| Valor crudo      | Texto                | Tono  | Significado                                                                   |
| ---------------- | -------------------- | ----- | ----------------------------------------------------------------------------- |
| `SIN_FUENTE`     | Sin fuente           | Gris  | Faltan datos auténticos; no equivale a importe cero o pérdida.                |
| `EN_REVISION`    | En revisión          | Ámbar | Falta completar fuentes o confirmar elegibilidad.                             |
| `SIN_CANDIDATOS` | Sin candidatos       | Gris  | No hay candidatos elegibles según la evaluación.                              |
| `LISTO`          | Listo para adjudicar | Verde | Permite revisión/adjudicación administrativa; no significa aprobado o pagado. |

Decisión posterior: el usuario aprobó homologar ahora con estos estados, conservando campos, columnas, permisos y reglas. Sin activación adicional de marino/dorado.

![Pantalla administrativa actual](verificacion/06-colaborador-mes-antes-1280-oscuro.jpg)
