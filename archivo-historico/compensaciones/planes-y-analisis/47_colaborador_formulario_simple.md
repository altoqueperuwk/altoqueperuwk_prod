# Colaborador: formulario simple

7 de octubre de 2026. Ajuste solicitado durante pruebas del usuario, limitado a Compensaciones.

## Cambios

- Un campo **Nombre completo**, sin separar nombres/apellidos ni intentar inferirlos automáticamente.
- Se retiran del formulario código de huellero, correo y celular. No se eliminan columnas ni datos históricos.
- DNI de ocho dígitos validado antes del envío. El documento se envía también como identificador interno de asistencia, sin pedir otro código.
- Usuario del sistema, nombre, documento, ingreso, cargo, sede, horario y modalidad. Se mantienen CE/pasaporte como opciones existentes. Alta con estado Activo automático; Estado permanece en edición.
- Modal con ancho máximo de 672 px, sección laboral diferenciada, textos cortos y campos en columnas en escritorio. En móvil se apilan con scroll interno y botones accesibles.

## Compatibilidad backend

Sin cambios SQL ni nuevas RPC. `f_post_tb_compensacion_colaborador` ya admite nombre completo y parámetros opcionales de contacto/apellidos; la API exige `p_nombres`, por lo que el alta envía el nombre completo también allí. La edición actualiza `p_nombre_completo`, conservando los segmentos históricos mediante NULL, igual que correo/celular. No se modifican credenciales de `tb_usuario` ni Supabase Auth.

`p_codigo_huellero` se deriva del documento tanto en alta como al guardar edición: no es un dato solicitado al usuario. La importación actual identifica por código/documento; `Person ID` del Excel se interpreta como código, por lo que corresponde al DNI en fichas guardadas con este flujo. No se cambió masivamente el código de fichas antiguas ni se certificó la importación completa del Excel mostrado: esta entrega verifica el formulario y su contrato de guardado.

Para producción basta desplegar el frontend con las RPC existentes de personal. No ejecutar ALTER/DROP ni borrar contactos anteriores. Se conservan permisos y validaciones del servidor.

## Verificación

21 pruebas dirigidas aprobadas: popup, servicio y pantalla de colaboradores. Cubren campos ausentes, nombre de edición sin duplicar apellidos, alta sin contacto, DNI inválido, nombre vacío, error de servidor, parámetros RPC y capacidades existentes. No se ejecutó build ni suite completa.

DOM autenticado en desarrollo: se abrió el modal real sin guardar registros. Escritorio completo visible a 1280 × 720. Marco móvil de 390 × 844: página de 390 px sin desborde horizontal; modal de 366 px, scroll interno comprobado hasta 106 px y botones dentro del viewport (772–808 px). No es prueba en teléfono físico.

- [Escritorio](../archivo-historico/refactorizacion_compensaciones/capturas/colaborador-simple-2026-10-07/escritorio.jpg).
- [Móvil con scroll al final](../archivo-historico/refactorizacion_compensaciones/capturas/colaborador-simple-2026-10-07/movil.jpg).
- [Marco móvil de la ruta real](../archivo-historico/refactorizacion_compensaciones/preview/colaborador-modal-movil.html).

Se cerraron las pestañas de prueba; no se crearon datos ficticios nuevos ni se tocó producción.
