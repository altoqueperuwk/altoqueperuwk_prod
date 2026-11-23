# Retiro del lote [FICTICIO DOM]

7 de octubre de 2026, hora Lima. Solicitado por el usuario para realizar sus propias pruebas. Aplicado exclusivamente en desarrollo.

Se retiraron cinco colaboradores sintéticos, cinco asignaciones, cinco cuentas ficticias, 110 jornadas, dos cargas, el plan/version separado y 13 reglas del lote `DOM_BETA_FICTICIO`. También el mes financiero ficticio de octubre de 2026 (ID 9), sus tres liquidaciones calculadas, tres tramos, tres detalles y un registro de exportación PDF de ese mes. Se retiraron los snapshots históricos únicamente de esos registros.

No se eliminaron usuarios, permisos, clientes, operaciones, configuración general, pagos ni cierres. Se verificaron todas las FK entrantes antes de borrar; dependencias ajenas abortan. Se compararon hashes de los demás registros de Compensaciones/Asistencia y de usuarios antes/después. Ensayo con rollback previo y aplicación en una transacción serializable.

- [Resultado aplicado](ejecuciones/LIMPIEZA-FICTICIO-DOM-2026-10-08T01-07-19-354Z/resultado.json): `fixtures_removed`, `committed: true`.
- [Respaldo de las filas retiradas](ejecuciones/LIMPIEZA-FICTICIO-DOM-2026-10-08T01-07-19-354Z/respaldo-fixtures.json). Permite recuperación manual controlada; no es una papelera automática.
- [Runner acotado](scripts/limpiar-ficticio-dom.cjs): rollback por defecto; escritura solo con `--apply-development`. La validación exige el lote original completo y no está pensada para ejecutarse de nuevo después de limpiarlo.

Una consulta independiente posterior al COMMIT confirmó cero colaboradores, planes y meses marcados `[FICTICIO DOM]`, y cero jornadas de esas cinco fichas. No se ejecutó build ni se accedió a producción. Las capturas y documentos históricos se conservan como evidencia; no representan datos actuales disponibles para pruebas.
