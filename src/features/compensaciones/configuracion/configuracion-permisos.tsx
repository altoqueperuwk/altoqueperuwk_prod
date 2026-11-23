import { Link } from "react-router";

export const ConfiguracionPermisos = () => (
    <section className="space-y-2 rounded-xl border border-secondary bg-primary p-4">
        <h2 className="text-sm font-semibold text-primary">Permisos de usuarios</h2>
        <p className="text-sm text-tertiary">
            El acceso a todas las opciones de Compensaciones se administra desde Sistema. No es necesario asignar un segundo permiso aquí.
        </p>
        <p className="text-xs text-tertiary">
            Las acciones y el alcance de datos dependen del perfil: propio, sede o administrador. Se mantienen las validaciones de aprobación y los períodos
            cerrados.
        </p>
        <Link to="/sistema/permiso-usuario" className="text-sm font-semibold text-brand-secondary">
            Ir a permisos de usuarios
        </Link>
    </section>
);
