# C8 · Inventario de navegación y chrome

- `shared/compensaciones-navigation.ts` ordena menús autorizados por secciones y agrega accesos de Centro; Jefatura agrupa incidencias y cambia la etiqueta a «Incidencias del equipo» cuando existe ese permiso.
- `shared/compensacion-destinos.ts` genera destinos por intersección de permisos; Centro y Control de Pagos son vistas de Dashboard, no nuevas autorizaciones.
- Las políticas ATC/Jefatura están en archivos separados y C8 no debe editarlas; pruebas existentes: `compensaciones-navigation.test.ts`, `compensacion-destinos.test.ts`, `atc-route-policy.test.ts`, `jefatura-route-policy.test.ts`.
- `Breadcrumb` deriva etiquetas del menú y usa `compensacionesMenuLabel`; su mapa estático aún conserva «Auditoría Activa» y «Incidencias», revisar vigencia al homologar sin modificar permisos.
- `useAtkBrand()` monta/desmonta `atk-brand` en `<html>`; hoy solo lo invocan Registro Nuevo y Referidos. `atk-brand.css` define marino/dorado y overrides para claro/oscuro; contraste checkbox/radio queda pendiente conocido.
- No hay prueba específica de `Breadcrumb` ni del hook/paleta; las pruebas de Referidos comprueban activación y limpieza de la clase.
- No se encontraron tickets de backend para C8; posibles ajustes son exclusivamente navegación, etiquetas y activación de identidad aprobada D1.
