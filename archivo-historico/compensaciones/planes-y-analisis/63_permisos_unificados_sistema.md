# Permisos unificados de Compensaciones

El acceso se administra en Sistema → Permisos de usuarios (`tb_permiso_usuario` y `tb_permiso_menu`, ambos activos). No se requiere habilitar adicionalmente `tb_compensacion_acceso`; sus filas históricas se conservan, pero no autorizan los contratos migrados.

Todas las categorías de evidencias (calificaciones, llamadas, tarjetas, referidos y otros bonos) corresponden al permiso de Sistema `/compensaciones/evidencias`, igual que la expansión actual del menú. Los demás recursos corresponden a su ruta `/compensaciones/<recurso>`.

## Reglas de negocio

- Administrador/superadministrador: alcance global y capacidades administrativas existentes.
- Jefatura: alcance de su sede; registra y edita asistencia/evidencias/incidencias y fichas laborales. Revisa/aprueba evidencias e incidencias, pero no aprueba asistencia ni ejecuta pagos, cierres o configuración financiera.
- Otros perfiles con ruta habilitada: alcance propio, consulta y registro/edición de asistencia/evidencias/incidencias. Se conservan las comprobaciones particulares de cada flujo (p. ej. llamadas admite los perfiles ya establecidos).
- La sesión y la vinculación `auth_user_id` siguen siendo obligatorias. No se habilita acceso anónimo, acceso cruzado de sedes, autoaprobación ni modificaciones en períodos cerrados.
- Configuración reemplaza el editor duplicado de permisos por una indicación y enlace a Sistema.
- Tener acceso a una ruta no equivale a poder ejecutar todas sus acciones. Por ejemplo, el usuario administrador de desarrollo sigue necesitando una ficha laboral para recibir bonos propios.

## Verificación

Prueba PostgreSQL transaccional con administrador, jefe_lince, Ivonne y Nicolle: consulta de los nueve recursos sin filas de acceso adicionales; carga de tarjetas/calificaciones/fichas; tarjeta de Ivonne pendiente, aprobación por jefatura, rechazo de autoaprobación/acciones financieras no autorizadas. Revocar en Sistema impide el acceso incluso si existe una fila antigua de Compensaciones. Todo el escenario se revierte al terminar.

Se desplegaron únicamente las cinco funciones afectadas en desarrollo, sin modificar tablas ni asignaciones de permisos.
