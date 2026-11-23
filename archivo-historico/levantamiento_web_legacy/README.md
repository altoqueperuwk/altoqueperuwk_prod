# Levantamiento del sistema web actual

**Antecedente histórico.** Las decisiones vigentes están en AGENTS.md y refactorizacion_compensaciones/contexto-actual/README.md. Este levantamiento no debe leerse por defecto al iniciar una tarea. Sus capturas se reubicaron en archivo-historico/levantamiento_web_legacy/capturas; los enlaces de estos documentos se actualizaron. Las prioridades de la beta descritas más abajo corresponden a su fecha original y no sustituyen las decisiones actuales.

Fecha de observación: 2026-09-29  
Sitio observado: <https://registros-atk.vercel.app/>  
Alcance: navegación autenticada de solo lectura con una cuenta administradora. No se registraron, editaron, aprobaron, eliminaron ni pagaron datos.

## Objetivo

Documentar la interfaz y los flujos que el personal ya conoce para que la migración replique sus convenciones antes de proponer cambios. Esta documentación describe lo visible en producción, no el código ni el modelo interno del sistema.

## Estado documental

La fase de levantamiento y consultas previas queda **cerrada para la beta**. `ESQUEMA_9.md`, las aclaraciones ya recibidas y la inspección DOM aportan información suficiente para implementar por inferencia sin solicitar nuevas definiciones al cliente antes de las pruebas iniciales.

Orden de precedencia cuando dos documentos difieran:

1. [Decisiones cerradas para la beta](10_decisiones_cerradas_beta.md): contrato funcional de implementación.
2. [Estrategia de beta por inferencia](09_estrategia_beta_por_inferencia.md): distribución, experiencia y controles.
3. [Comparación con ESQUEMA 9](08_comparacion_con_esquema_9.md): cobertura y brechas que debe resolver la nueva solución.
4. Documentos `01` a `07`: evidencia descriptiva de la web legacy observada.

Una ausencia o ambigüedad documentada en el legacy no abre una consulta: se resuelve con la decisión correspondiente del documento `10`. Las observaciones del cliente se recogerán durante las pruebas iniciales como ajustes, retiro de reglas o refactorizaciones versionadas.

## Navegación observada

```text
GENERAL
  Dashboard
  Estadisticas
PERSONAL
  Asistencia
  Sueldos
  Colaboradores
  Calificaciones
OPERACIONES
  Safetypay
  Tarjetas comerciales
  Referidos
  Llamadas
  Tarjetas erroneas
  Todos los Registros
CONTROL
  Reportes de penalidad
  Auditoría de pagos
  Cierre mensual
  Archivo mensual
  Alertas
SISTEMA
  Administracion
  Grupos por DNI
  Historial de cambios
  Reportes
```

La navegación se comporta como una aplicación de una sola página: al cambiar de opción, el contenido cambia sin que la URL visible deje de ser la raíz. El menú lateral permanece presente y tiene su propio desplazamiento.

## Documentos

- [Decisiones cerradas para la beta](10_decisiones_cerradas_beta.md)
- [Estrategia de beta por inferencia y paridad con producción](09_estrategia_beta_por_inferencia.md)
- [Comparación funcional con ESQUEMA 9](08_comparacion_con_esquema_9.md)
- [Inspección DOM, scroll y modales](07_inspeccion_dom_scroll_y_modales.md)
- [General y dashboard](01_general_y_dashboard.md)
- [Personal](02_personal.md)
- [Operaciones](03_operaciones.md)
- [Control](04_control.md)
- [Sistema y reportes](05_sistema_y_reportes.md)
- [Observaciones y brechas](06_observaciones_y_brechas.md)

Inspección DOM y scroll completada el 2026-09-29. Se revisaron vistas superiores/inferiores, scroll horizontal y modales; las referencias a capturas locales se incluyen en cada documento.

## Capturas

Las capturas de referencia se guardan en `capturas/` como archivos locales y se excluyen de Git porque las pantallas de producción pueden mostrar datos personales y financieros. No compartirlas ni versionarlas sin una revisión/redacción previa.

## Tratamiento de información

Los registros visibles contienen datos personales y compensaciones reales. Se omitieron nombres, DNI, cuentas, importes individuales, movimientos, credenciales y valores operativos del contenido de estos documentos. La contraseña compartida para esta sesión no se guarda aquí.
