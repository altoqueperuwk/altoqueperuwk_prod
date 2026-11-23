# Calificaciones: pruebas DOM en desarrollo

Se probó exclusivamente `http://localhost:5173`. No se interactuó con el legacy.

## Reintento después de corregir Secret Key — 09/10/2026

- Se repitieron las 36 pruebas unitarias UI/Edge/bandeja y 2 integraciones PostgreSQL con ROLLBACK: todas aprobadas.
- Se abrió el enlace público real en una pestaña nueva, sin solicitar inicio de sesión. Turnstile habilitó automáticamente el envío; no se automatizó ninguna interacción con el desafío.
- Envío real de 5 estrellas, DNI sintético `01234567` y comentario «QA DOM Turnstile 09-10-2026 caso 02 — prueba tras corregir Secret Key, no corresponde a atención real.».
- DOM confirma «¡Gracias por tu calificación!» y retira el formulario/botón de envío.
- Control PostgreSQL: exactamente 1 evento, id 265, asesor Nicolle Constancio Manco, Sede Sur, fuente CLIENTE, autor_externo=true, 5 estrellas, estado PENDIENTE, importe_aprobado NULL.
- El registro QA queda en desarrollo para revisión. No se aprobaron bonos, cambiaron tarifas ni modificaron secretos en este reintento.
- Se dejó abierta la confirmación exitosa. La recepción pública local queda comprobada; esto no prueba acceso desde celulares ni aprobación/rechazo DOM posterior.

## Prueba pública después de configurar Turnstile — 09/10/2026

- 36 pruebas unitarias de UI/Edge/bandeja aprobadas, 2 integraciones PostgreSQL con ROLLBACK aprobadas y TypeScript sin errores.
- Formulario real de Nicolle: asesor y Sede Sur cargan sin pantalla de acceso. Turnstile se resuelve automáticamente, habilita Enviar y la captura muestra «¡Operación exitosa!». No se hizo clic ni se automatizó la resolución del CAPTCHA.
- Enviar sin estrellas/DNI muestra validación. DNI de 3 dígitos también se rechaza antes del envío.
- Se intentó enviar 5 estrellas con DNI sintético `01234567` y comentario claramente identificado como QA DOM, en desarrollo. Se recargó y reintentó una sola vez con una nueva verificación automática.
- Ambos envíos muestran «Verificación temporalmente no disponible». En el handler actual ese mensaje corresponde a una respuesta HTTP no exitosa de Siteverify de Cloudflare, antes de llamar al RPC de registro. El detalle del proveedor no está registrado/expuesto por el handler; no se confirma como causa una clave incorrecta ni un fallo temporal.
- Se comprobó por CLI la existencia de `TURNSTILE_SECRET_KEY`, sin obtener ni mostrar su valor. Su existencia no confirma su validez ni correspondencia con la Site Key.
- Consulta de control después de los intentos: 0 eventos con el comentario QA. No se aprobaron bonos ni se alteraron tarifas, roles o secretos durante estas pruebas.
- Queda pendiente diagnosticar la respuesta de Siteverify y repetir el envío real exitoso. Las pruebas unitarias e integraciones transaccionales NO certifican una recepción pública integral exitosa.
- Se dejó abierta la pestaña del formulario con el error reproducido.

## Flujo personal actualizado — 09/10/2026

- Se aplicó SQL 35 en desarrollo. No se ampliaron permisos de jefatura ni Evidencias.
- Con confirmación expresa del usuario se vinculó `atc_nicolle@atk.com` con su cuenta Auth existente por correo exacto. No se modificaron contraseña, rol ni permisos. Ivonne sigue sin ficha laboral y sin vínculo Auth; no se crearon datos para ella.
- Inicio de sesión real como Nicolle: el menú Atención al Cliente muestra **Mi enlace y QR**. Al abrirlo obtiene automáticamente su enlace con nombre y Sede Sur, sin seleccionar asesor ni pedir intervención de jefatura.
- La recarga conserva exactamente el enlace. El QR está renderizado como SVG. Cancelar regeneración conserva la URL. Confirmar regeneración cambia la URL y muestra aviso de revocación; la invalidez del anterior se verifica también en PostgreSQL.
- Copiar enlace muestra confirmación. Copiar QR muestra **QR copiado** y se revisó visualmente la tarjeta compacta. No se certificó el contenido del portapapeles del sistema operativo.
- Descargar QR no produjo un evento verificable en el navegador integrado (espera de 5 segundos). La llamada está cubierta por prueba unitaria, pero el archivo real descargado queda sin certificar.
- El administrador ya no ve el panel de generación para terceros en Calificaciones. Su bandeja continúa cargando sin errores.
- Se dejó la pestaña local en **Mi enlace y QR**, con sesión de Nicolle, para revisar la nueva opción. Se creó un enlace y se regeneró una vez en desarrollo; no se registraron respuestas ni bonos.
- Siguen pendientes el despliegue de Edge Function, CAPTCHA y dominio público. No se atribuye a estas pruebas una recepción pública integral exitosa.

Verificación actual: 36 pruebas dirigidas de UI/Edge/bandeja y 2 pruebas PostgreSQL con rollback, más TypeScript sin errores. La integración de acceso propio prueba la autorización sin EVIDENCIAS, reutilización, rotación, privacidad de tokens y denegación de anon/otros cargos. Su fixture de identidad es transaccional y se revierte.

## Recorrido anterior — sustituido por el flujo personal

Las siguientes observaciones documentan la versión anterior con generación administrativa; no representan el menú actual ni un requisito de habilitar Evidencias a jefatura.

## Administrador

- Sesión identificada en menú como `Administrador / administrador`.
- Calificaciones carga sin errores, con 0 respuestas visibles.
- El panel de enlaces carga 8 asesores activos con sede; se seleccionó Danna de Sede Lince.
- Se confirmó la generación: el servidor devolvió un enlace real y apareció un QR SVG y la advertencia de URL local. Este enlace queda creado en desarrollo; no se insertaron calificaciones.
- Copiar muestra “Enlace copiado”, pero el contenido leído por la API de portapapeles del navegador no coincidió; no se certifica el portapapeles real.
- Se pulsó Descargar QR, pero la herramienta no recibió evento de descarga verificable y agotó el tiempo. No se certifica el archivo descargado.

## Cliente sin sesión

- Se cerró sesión y se navegó al enlace real generado.
- La ruta `/calificar/:token` abrió “Califica tu atención” sin redirigir al login.
- La consulta de contexto terminó mostrando `Failed to fetch`.
- No aparecieron los datos del asesor ni los campos de respuesta; no se pudo probar CAPTCHA, envío ni aprobación posterior en DOM. Sigue pendiente desplegar/configurar el servicio público; las credenciales internas no resuelven ese bloqueo.

## Jefatura

- Inicio de sesión real con `jefe_lince` exitoso; Home muestra “Bienvenido, jefe_lince”.
- Al abrir Calificaciones se muestra `No tiene acceso al recurso de compensaciones: EVIDENCIAS`.
- No hay panel de generación ni acciones de aprobación visibles. No se atribuye esa ausencia a una validación del rol aprobador: falta acceso a todo el recurso y no hay filas para probar.
- No se ampliaron permisos. Para probar el flujo de jefatura se necesita autorizar EVIDENCIAS, capacidades/alcance a definir explícitamente, sin aprobación si ese es el flujo acordado.

## Estado al finalizar

Se cerró sesión de jefatura y se ingresó nuevamente con `administrador`; Home confirmó “Bienvenido, administrador”. Se dejó abierta Calificaciones con el panel de enlaces desplegado. No se cambiaron tarifas ni políticas, no se aprobaron bonos y no se crearon respuestas ficticias.

Estas son pruebas DOM reales, distintas de las pruebas unitarias y PostgreSQL con rollback documentadas en 55. No equivalen a una prueba integral exitosa de recepción pública.
