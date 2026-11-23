const fs=require('node:fs'),path=require('node:path');
const render=require('../render-flujos.cjs');
const roles={A:['Atención al Cliente','#DBEAFE','#2563EB'],S:['Sistema automático','#EDE9FE','#7C3AED'],J:['Jefe de Sede','#FEF3C7','#B45309'],D:['Administración / Gerencia','#CCFBF1','#0F766E'],P:['Área de Pagos','#FFE4E6','#BE123C'],C:['Cliente','#F1F5F9','#475569'],F:['Facturación','#FFEDD5','#C2410C'],M:['Marketing','#FAE8FF','#A21CAF']};
const pages=[];
const p=(title,route,pdf,actors,nodes,edges,notes)=>pages.push({name:`${String(pages.length+1).padStart(2,'0')} · ${title}`,route,pdf,actors,nodes,edges,notes});
const root='/compensaciones/',bonus=root+'otros-bonos/';
const guard='Equipo explícitamente asignado y vigente en la fecha del hecho. Compartir sede no autoriza acceso a todos sus colaboradores.';
const independent='El jefe no decide expedientes propios, creados por él o donde sea beneficiario / responsable. Escalar a otro revisor autorizado; Administración no se autoaprueba.';
const financial='Registrar, aprobar un hecho, habilitar un bono, liquidar y pagar son etapas distintas. Los importes provienen de la configuración vigente.';

p('Centro de Trabajo',root+'resumen?vista=centro','PDF p. 3: acceso a las tareas de Jefatura; no genera un bono propio.',['J','S','D'],[
 ['a','J','Ingresar al Centro de Trabajo',0,0,'start'],['b','S','Consultar identidad, permisos y perfil de Jefatura',1,0],['c','S','¿Destino asignado y permitido?',1,1,'decision'],
 ['d','S','Ocultar / denegar destino sin acceso',0,2,'end'],['e','S','Mostrar accesos rápidos con nombres transversales',2,2],['f','J','Elegir tarea personal o de supervisión',2,3],
 ['g','S','Abrir página y verificar ámbito en servidor',2,4],['h','J','Trabajar en la opción autorizada',2,5,'end'],['i','D','Gestionar permisos, ficha y asignaciones del jefe',3,0],
 ],[['a','b'],['b','c'],['c','d','No'],['c','e','Sí'],['e','f'],['f','g'],['g','h'],['i','b','Accesos','dashed']],
 ['Cards y menú abren el mismo recurso. Centro de Trabajo no agrega privilegios bancarios ni acceso a Sueldos / Cierre.',guard]);

p('Dashboard',root+'resumen','PDF p. 3: resultados propios del jefe y consecuencias de su responsabilidad.',['J','S','D','A','F','P'],[
 ['a','J','Elegir período y vista de resultados propios',0,0,'start'],['b','S','Recuperar bonos, comisiones y descuentos del jefe',1,0],['c','S','¿Seguimiento o Liquidado?',2,0,'decision'],
 ['d','D','Calcular y revisar Sueldos; gestionar pago y cierre por separado',3,1],['e','A','Generar actividad del equipo: atención, registros y asistencia',0,2],
 ['f','F','Reportar error de supervisión detectado después del filtro del jefe',1,2],['g','P','Aportar operaciones finales y hechos operativos sustentados',2,2],
 ['h','D','Revisar hechos que afectan al jefe, sin conflicto de interés',3,3],['i','J','Consultar su caso y aportar descargo permitido',2,4],
 ['j','S','Evaluar condiciones propias: liderazgo, meta y demás conceptos',1,5],['k','S','Separar pendiente, provisional y liquidado; conservar origen',1,6],['l','J','Abrir detalle y entender el importe de cada concepto',0,6,'end'],
 ],[['a','b'],['b','c'],['c','k','Seguimiento','dashed'],['c','d','Liquidado','dashed'],['e','j','Fuente de equipo','dashed'],['f','h'],['g','h','Hechos','dashed'],['h','j'],['i','h','Descargo','dashed'],['j','k'],['d','k','Snapshot aprobado','dashed'],['k','l']],
 ['Las comisiones del asesor no se suman al jefe por supervisarlo. La vista de responsabilidades es distinta de los resultados económicos propios.',
  'Error de supervisión, queja tardía y error de cuadro requieren hechos y revisión administrativa; no aplicar descuentos a partir de un simple contador.',financial]);

p('Colaboradores',root+'colaboradores','PDF p. 3: equipo para supervisión, asistencia y Bono Liderazgo.',['J','S','D','A'],[
 ['a','D','Registrar fichas y asignar cargo, equipo y vigencias reales',3,0,'start'],['b','J','Abrir Colaboradores y elegir fecha de referencia',0,1],['c','S','Cruzar asignación explícita, cargo y vigencia laboral',1,1],
 ['d','S','¿Es miembro autorizado del equipo?',1,2,'decision'],['e','S','No exponer ficha ajena ni permitir edición administrativa',0,3,'end'],
 ['f','J','Consultar persona, documento y asignación vigente',2,3],['g','J','¿Falta alguien o hay relación incorrecta?',2,4,'decision'],
 ['h','D','Corregir la asignación y preservar su historial',3,5],['i','S','Actualizar alcance de consultas, revisiones y liderazgo',1,6],['j','A','Quedar asociado al jefe solo durante la relación válida',0,6],['k','J','Continuar la consulta con asignación vigente',2,7,'end'],
 ],[['a','c','Asignaciones','dashed'],['b','c'],['c','d'],['d','e','No'],['d','f','Sí'],['f','g'],['g','h','Sí'],['g','k','No'],['h','i'],['i','j','Vigencia','dashed'],['i','k']],
 [guard,'Jefatura consulta su ficha y equipo; no recibe creación / edición global de personal ni configura su propio equipo para aumentar un bono.',
  'Un cambio de jefe no debe revelar casos de fechas fuera de la relación. Las asignaciones se corrigen en Administración, sin inferir personas por sede.']);

p('Asistencia',root+'asistencia','PDF p. 3: Puntualidad y Disciplina / Tardanza; supervisión de asistencia ATC.',['J','A','S','D'],[
 ['a','J','Seleccionar su jornada o una del equipo autorizado',0,0,'start'],['b','S','Restringir filas, indicadores y solicitudes por vigencia',1,0],['c','J','¿Se trata de su propia asistencia?',1,1,'decision'],
 ['d','J','Solicitar corrección propia con motivo',0,2],['e','A','Solicitar corrección de su marcación',2,2],['f','S','Guardar solicitud pendiente; todavía no modificar la jornada',1,3],
 ['g','S','¿Jefe implicado o autor de la solicitud?',1,4,'decision'],['h','D','Resolver la solicitud del jefe / caso con conflicto',3,5],
 ['i','J','Revisar solicitud del colaborador cuando esté autorizado',0,5],['j','S','Aplicar solo corrección aprobada y conservar historial',1,6],['k','J','Consultar resultado y efecto económico, sin pagar',0,7,'end'],
 ],[['a','b'],['b','c'],['c','d','Sí'],['c','e','Equipo'],['d','f'],['e','f'],['f','g'],['g','h','Sí'],['g','i','No'],['h','j'],['i','j'],['j','k']],
 ['Importar o gestionar marcaciones exige la capacidad correspondiente y alcance del equipo. Consultar no modifica asistencia.',guard,independent]);

p('Puntualidad y Disciplina',bonus+'bono_puntualidad','PDF p. 3: Bono Puntualidad y Disciplina / Tardanza.',['J','A','S','D'],[
 ['a','J','Consultar el mes y sus condiciones de puntualidad',0,0,'start'],['b','A','Registrar asistencia del equipo mediante su flujo habitual',0,1],
 ['c','D','Gestionar hechos propios del jefe: asistencia, uniforme y disciplina',3,1],['d','S','Evaluar marcaciones consolidadas y hechos confirmados',1,2],
 ['e','J','Consultar incidencias del equipo sin registrar un bono manual',2,2],['f','S','¿Existe incumplimiento válido del mes?',1,3,'decision'],
 ['g','S','Mantener el bono provisional sujeto al cierre del mes',0,4],['h','S','Registrar pérdida del bono; evaluar descuentos según cronología',2,4],
 ['i','S','Distinguir tardanza, pérdida del bono y penalidades posteriores',1,5],['j','J','Consultar detalle propio y resultado en Dashboard',0,6,'end'],
 ],[['a','d'],['b','d','Marcaciones','dashed'],['c','d','Hechos confirmados','dashed'],['e','d','Consulta','dashed'],['d','f'],['f','g','No'],['f','h','Sí'],['g','i'],['h','i'],['i','j']],
 ['Referencia PDF Jefatura: bono S/ 70 y tardanza S/ 0.70/minuto. No reutilizar tarifas ATC; horario, tolerancia y reglas proceden de configuración.',
  'Uniforme / disciplina: evaluar pérdida previa del bono y orden real de los hechos; un pendiente no confirma descuento. No duplicar uniforme de la misma persona / día.',guard]);

p('Registro de Clientes',root+'atenciones','PDF p. 3: Registro Nuevo y Efectivización.',['J','A','S','P','D'],[
 ['a','J','Registrar cliente propio o consultar captaciones del equipo',0,0,'start'],['b','A','Registrar al cliente que él captó',3,0],
 ['c','S','Validar documento / cliente nuevo y conservar registrador real',1,1],['d','J','Completar datos y Guardar solo el alta propia apta',0,2],
 ['e','S','Iniciar plazo de 168 horas y mostrar Registrado por',1,3],['f','P','Completar operación final pagada del cliente',3,3],
 ['g','S','¿Primera operación válida pagada dentro del plazo?',1,4,'decision'],['h','S','Habilitar comisión del registrador, según su cargo',0,5],
 ['i','S','Esperar mientras haya plazo; bloquear si vence sin pago válido',2,5],['j','J','Consultar estado y autor; no apropiarse del ingreso del ATC',1,6,'end'],
 ['k','D','Atender incidencias de fuente / períodos consolidados',3,5],
 ],[['a','c'],['b','e','Alta ATC guardada','dashed'],['c','d','Alta propia apta'],['d','e'],['e','g'],['f','g','Pago final'],['g','h','Sí'],['g','i','No'],['h','j'],['i','j'],['k','g','Fuente revisada','dashed']],
 ['Jefatura solo edita sus captaciones si siguen dentro del plazo, sin operación enlazada ni bono habilitado. No cambia datos del compañero por supervisarlo.',
  'Pago Deuda exige finalización y cobro de comisión; una solicitud o paso intermedio no basta. Una reversa obliga a reevaluar.',
  'Referencia PDF: S/ 0.30 para Jefatura, S/ 0.70 ATC. La pantalla usa la regla real del registrador, no el rol de quien consulta.']);

p('TikTok Live',bonus+'tiktok_live','PDF p. 3: TikTok Live; registro / operación dentro de siete días.',['J','A','S','P','D'],[
 ['a','J','Registrar captación LIVE propia con documento y datos del cliente',0,0,'start'],['b','A','Registrar su captación LIVE con su evidencia',3,0],
 ['c','S','Validar cliente nuevo y exigir captura del LIVE',1,1],['d','S','Guardar registrador / canal, evidencia y plazo de 168 horas',1,2],
 ['e','P','Completar operación final pagada del mismo cliente',3,2],['f','S','¿Hay conversión pagada válida dentro del plazo?',1,3,'decision'],
 ['g','S','Reconocer la comisión del registrador elegible',0,4],['h','S','Mantener seguimiento o bloquear por vencimiento',2,4],['i','J','Consultar lo propio y el equipo autorizado; ver estado / evidencia',1,5,'end'],
 ['j','D','Resolver incidencias y efectos de fuentes revertidas',3,5],
 ],[['a','c'],['b','c','Registro ATC','dashed'],['c','d'],['d','f'],['e','f','Fuente final'],['f','g','Sí'],['f','h','No'],['g','i'],['h','i'],['j','f','Corrección de fuente','dashed']],
 ['La captura pertenece a su registrador; consultar equipo no transfiere comisiones ni permite cambiar la evidencia del compañero.',
  'No reintroducir cuota manual o integración Pancake inexistente. Referencia PDF Jefatura: S/ 0.30; configuración y fuente válida determinan el reconocimiento.',guard]);

p('Calificaciones',root+'calificaciones','PDF p. 3: Atención / Registro Presencial y Atención Presencial Calificada.',['J','A','C','S','P','D'],[
 ['a','J','Compartir su QR / enlace o supervisar respuestas del equipo',0,0,'start'],['b','C','Enviar estrellas y comentario al asesor correspondiente',1,0],
 ['c','S','Atribuir respuesta y mostrar solo el alcance autorizado',2,1],['v','J','Vincular operaciones de su propia atención; no cambiar las del compañero',0,1],['d','A','Vincular sus propias operaciones elegibles',0,2],['e','P','Completar pago elegible del cliente',3,2],
 ['f','S','Contrastar DNI, vínculo, estrellas y condiciones de operación',2,3],['g','S','¿Caso propio / creado por el jefe o con conflicto?',2,4,'decision'],
 ['h','J','Revisar caso del equipo sin cambiar los vínculos del asesor',0,5],['i','D','Revisar atención propia del jefe o caso escalado',3,5],
 ['j','S','Guardar resultado y evaluar cada concepto según su regla',2,6],['k','J','Consultar sus ingresos y la revisión del equipo por separado',1,7,'end'],
 ],[['a','b','Atención propia'],['b','c'],['c','v','Respuesta propia'],['v','f'],['d','f','Vínculos del asesor','dashed'],['e','f','Fuente pagada','dashed'],['f','g'],['g','h','No'],['g','i','Sí'],['h','j'],['i','j'],['j','k']],
 ['El jefe puede vincular las operaciones de su atención propia, pero no sustituir la selección del compañero. Su propia respuesta siempre requiere otro revisor.',
  'Atención calificada exige 4/5 estrellas y Efectivización general elegible o Pago Deuda final. No preferenciales / comunidades.',
  'PDF distingue S/ 0.30 de atención / registro presencial y S/ 2 de atención calificada. No sumarlos automáticamente: evaluar cada condición y configuración vigente.']);

p('SafetyPay',bonus+'meta_sede_safetypay','PDF p. 3: Bono por Meta de Sede (SafetyPay).',['J','A','S','P','D'],[
 ['a','J','Consultar meta de sede y registrar código propio si tiene permiso',0,0,'start'],['b','A','Registrar códigos propios de su atención',3,0],
 ['c','S','Guardar en Interbank → SafetyPay; mantener autor y estado',1,1],['d','P','Procesar y pagar operaciones válidas de la sede',3,2],
 ['e','S','Calcular avance con pagos; considerar reglas de jefatura',1,3],['f','S','¿Meta mensual al 100% y sin descuido confirmado?',1,4,'decision'],
 ['g','S','Mostrar elegibilidad provisional del bono del jefe',0,5],['h','J','Solicitar Revisión con motivo de por qué no aplica',2,5],
 ['i','D','Revisar meta y hechos de chat; decidir con evidencia e independencia',3,6],['j','S','Conservar solicitud, decisión y fundamento',2,7],
 ['k','J','Consultar bono y, si existe solicitud, Resultado de Revisión',1,8,'end'],
 ],[['a','c'],['b','c','Códigos ATC','dashed'],['c','e'],['d','e','Operaciones pagadas'],['e','f'],['f','g','Sí'],['f','h','No / requiere aclarar'],['h','i'],['i','j'],['j','k'],['g','k','Consultar','dashed']],
 ['Política vigente de Jefatura: 100% de meta + ausencia de descuido de chats confirmado. Un reporte pendiente debe revisarse; no anula por sí solo.',
  'No aplicar cuotas de mensajes, respuestas, margen ni filtrado. S/ 200 de referencia para el jefe no es el fondo compartido ATC de S/ 300.',
  'Editar / eliminar únicamente pendientes propios autorizados. La meta es de sede; la consulta detallada respeta equipo y vigencia. No convertir elegibilidad en pago.']);

p('Referidos',root+'referidos','PDF p. 3: Referido; revisión inicial del ATC y captación propia.',['J','A','S','P','D'],[
 ['a','J','Declarar referido propio o abrir referido del equipo',0,0,'start'],['b','A','Registrar su referido y conservar atribución propia',3,0],['c','S','Verificar cliente, propietario y evidencia / operación elegible',1,1],
 ['d','P','Completar efectivización elegible del cliente',3,2],['e','S','¿Primera validación de ATC asignado, sin conflicto?',1,3,'decision'],
 ['f','J','Confirmar operación y enlace de conversación; revisar inicialmente',0,4],['g','D','Resolver casos propios del jefe, adicionales, reversas o escalados',3,4],
 ['h','S','Guardar evidencia y decisión de forma atómica; evitar doble comisión',1,5],['i','J','Ver resultado propio / equipo sin mezclar ingresos',0,6,'end'],
 ],[['a','c'],['b','c','Registro del asesor','dashed'],['c','e'],['d','e','Pago elegible','dashed'],['e','f','Sí'],['e','g','No'],['f','h'],['g','h'],['h','i']],
 ['Referencia PDF: 0.40% y efectivización del referido con comisión del 1%; el monto declarado no basta. La regla vigente determina base e importe.',
  'El jefe no aprueba su referido ni uno registrado por él. Los vínculos de conversación son evidencia manual, no API Pancake integrada.',guard]);

p('Llamadas',root+'llamadas','PDF p. 3: Llamada / Contacto.',['J','A','C','S','D'],[
 ['a','C','Realizar llamada entrante',0,0,'start'],['b','J','Atender y registrar su contacto con evidencia HTTPS',1,1],['c','A','Atender y registrar su propia llamada',3,1],
 ['d','S','Guardar caso pendiente con autor, beneficiario y sustento',1,2],['e','S','¿El jefe puede revisar sin conflicto y dentro de su equipo?',1,3,'decision'],
 ['f','J','Revisar llamada del asesor con fuentes válidas',0,4],['g','D','Revisar llamada propia / creada por el jefe o caso escalado',3,4],
 ['h','S','Aprobar o rechazar; conservar motivo y aplicar tarifa si procede',1,5],['i','J','Consultar comisión propia y resultado del equipo',0,6,'end'],
 ],[['a','b','Atiende jefe'],['a','c','Atiende asesor','dashed'],['b','d'],['c','d'],['d','e'],['e','f','Sí'],['e','g','No'],['f','h'],['g','h'],['h','i']],
 ['PDF: S/ 0.20 por llamada entrante contestada. Registrar no equivale a cobrar; no exigir una operación bancaria ficticia para demostrar la llamada.',
  'No hay fuente real de Pancake integrada. Se conserva captura / enlace revisable y control de duplicados.',independent]);

p('Tarjetas Erróneas',root+'tarjetas-erroneas','PDF: Seguridad Tarjeta del ATC; Jefatura supervisa la detección del equipo.',['J','A','S','P','D'],[
 ['a','A','Reportar detección de tarjeta de terceros con sustento',0,0,'start'],['b','S','Guardar caso propio pendiente y verificar trazabilidad',1,1],['c','P','Aportar operación / estado si existe',3,1],
 ['d','J','Abrir detección del ATC asignado y revisar la evidencia',1,2],['e','S','¿Es revisor independiente y está dentro del equipo?',1,3,'decision'],
 ['f','J','Resolver el caso del equipo que está autorizado a revisar',0,4],['g','D','Revisar caso escalado o con conflicto',3,4],['h','S','Conservar decisión, fundamento y efecto económico del beneficiario',1,5],
 ['i','J','Consultar resultado sin asumir el bono del detector',0,6,'end'],
 ],[['a','b'],['b','d'],['c','b','Fuente','dashed'],['d','e'],['e','f','Sí'],['e','g','No'],['f','h'],['g','h'],['h','i']],
 ['La configuración revisada no contiene tarifa propia de Jefatura para capturar Seguridad Tarjeta. La ruta permite supervisión; no inventar un bono propio ni prometer captura habilitada.',
  'Intento bloqueado con evidencia puede revisarse sin operación pagada. Notas no sustituyen evidencia; usar solo últimos cuatro dígitos, nunca CVV.',guard]);

p('Bono Liderazgo',bonus+'liderazgo_subordinado','PDF p. 3: Bono Liderazgo por cada subordinado que gana puntualidad y disciplina.',['J','A','S','D'],[
 ['a','D','Configurar equipo explícito, cargo y vigencias mensuales',3,0,'start'],['b','J','Elegir mes y vista: Seguimiento / Confirmado',0,1],['c','S','Recuperar equipo ATC válido y mes fuente de evaluación',1,1],
 ['d','A','Marcar asistencia y cumplir puntualidad / disciplina',0,2],['e','D','Confirmar incidencias que requieren revisión independiente',3,2],
 ['f','S','¿Existen equipo y fuentes válidos?',1,3,'decision'],['g','S','Mostrar pendiente y motivo; no asumir equipo por sede',0,4,'end'],
 ['h','S','Evaluar aporte de cada miembro: elegible / no elegible / pendiente',2,4],['i','S','Identificar persona, causa y fecha que afectan su aporte',2,5],
 ['j','S','Calcular provisional o confirmado según el mes fuente y tarifa vigente',1,6],['k','J','Consultar desglose; no registrar un premio manual ni aprobarlo',0,7,'end'],
 ],[['a','c','Equipo','dashed'],['b','c'],['c','f'],['d','h','Asistencia','dashed'],['e','h','Hechos confirmados','dashed'],['f','g','No'],['f','h','Sí'],['h','i'],['i','j'],['j','k']],
 ['Referencia PDF: S/ 30 por subordinado elegible. Explicar cada aporte; no inventar una regla global de todos-o-nada ni atribuir pérdida a un simple reporte pendiente.',
  'Seguimiento diario es provisional. La vista confirmada conserva el mes fuente informado por el motor (actualmente mes anterior); no confundirlo con el mes de pago.',
  'Si falta equipo, Administración corrige asignaciones reales. Actualizar no crea relaciones, aprueba ni paga.']);

p('Propuesta de Innovación',bonus+'propuesta_innovacion','PDF p. 3: aporte / innovación operativa, adicional a Meta SafetyPay.',['J','S','D'],[
 ['a','J','Preparar propuesta propia: título, descripción y fecha',0,0,'start'],['b','J','¿Borrador o Guardar para revisión?',1,0,'decision'],
 ['c','S','Conservar borrador sin derecho económico',0,2],['d','S','Enviar caso pendiente con identidad y clave de reintento',2,2],
 ['e','D','Evaluar idea y validar mejora operativa / económica',2,3],['f','D','¿Propuesta aprobada?',2,4,'decision'],
 ['g','S','Conservar rechazo y fundamento',3,5,'end'],['h','D','Comprobar implementación y sustentar ganancias / ahorro',1,5],
 ['i','S','¿Implementación y regla vigentes comprobadas?',1,6,'decision'],['j','S','Mantener pendiente, sin acreditar premio',0,7,'end'],['k','S','Habilitar bono de innovación con su regla propia',2,7],['l','J','Consultar decisión e implementación',2,8,'end'],
 ],[['a','b'],['b','c','Borrador'],['c','b','Enviar después','dashed'],['b','d','Guardar'],['d','e'],['e','f'],['f','g','No'],['f','h','Sí'],['h','i'],['i','j','No'],['i','k','Sí'],['k','l']],
 ['La propuesta pertenece al jefe autenticado; él no puede aprobar su premio. Aprobación de la idea y comprobación de implementación son pasos separados.',
  'No aplicar automáticamente un tope combinado con Meta SafetyPay: las precisiones pendientes y configuración deben respetarse, sin transformar texto PDF en importe garantizado.',financial]);

p('Reportes de Penalidad',root+'incidencias','PDF p. 3: supervisión; PDF ATC p. 2: incidencias del equipo con consecuencias posibles.',['J','A','S','F','P','D'],[
 ['a','J','Detectar un hecho del equipo y seleccionar concepto / responsable',0,0,'start'],['b','F','Reportar un error que pasó el filtro de supervisión',2,0],['c','P','Reportar error de proceso, código o registro antes de transferir',3,1],
 ['d','S','Verificar equipo, fecha, concepto y evidencia; mantener un solo expediente',1,2],['e','A','Consultar su caso y aportar descargo permitido',0,3],
 ['f','S','¿Jefe es autor, beneficiario o responsable?',1,4,'decision'],['g','D','Revisar con independencia; el autor no resuelve su reporte',3,5],['h','J','Revisar caso ajeno del equipo solo si tiene capacidad y no hay conflicto',0,5],
 ['i','S','Guardar decisión motivada y consecuencias válidas por cada rol',1,6],['j','J','Consultar recibidos / enviados y efecto propio por separado',0,7,'end'],
 ],[['a','d'],['b','d','Detección','dashed'],['c','d','Detección','dashed'],['d','e','Descargo','dashed'],['e','f'],['d','f'],['f','g','Sí'],['f','h','No'],['g','i'],['h','i'],['i','j']],
 ['Registrar no equivale a aprobar ni descontar. Un hecho puede afectar asesor, jefe y detector sin generar tres expedientes duplicados.',guard,independent]);

const personal=(discipline)=>{
 p(discipline?'Indisciplina Recurrente Activa':'Falta de Uniforme Completo',root+'incidencias?concepto='+(discipline?'indisciplina':'uniforme'),discipline?'PDF p. 3: Indisciplina del jefe; PDF p. 2: disciplina del ATC.':'PDF p. 3: Uniforme del jefe; PDF p. 2: uniforme del ATC.',['J','A','S','D'],[
 ['a','J',discipline?'Detectar conducta del equipo y reunir sustento verificable':'Detectar incumplimiento de uniforme del equipo',0,0,'start'],['b','S','Fijar concepto y validar responsable / fecha del hecho',1,0],
 ['c','S','¿El responsable es el propio jefe?',1,1,'decision'],['d','D','Gestionar el hecho propio del jefe; otro administrador revisa si lo registró él',3,2],
 ['e','J','Registrar hecho del ATC con motivo y evidencia; enviar o dejar borrador',0,2],['f','S','Guardar pendiente sin aplicar automáticamente descuento',1,3],
 ['g','A','Aportar su descargo autorizado',0,4],['g2','J','Si es responsable: aportar su propio descargo, sin decidir el caso',2,4],['h','D','Revisar sin ser registrador ni beneficiario del caso',3,4],
 ['i','S','¿Hecho confirmado y bono ya perdido según la cronología?',1,5,'decision'],['j','S','Distinguir pérdida del bono / rechazo / pendiente; no sumar multa sin condición',0,6],
 ['k','S','Aplicar la consecuencia posterior elegible según cargo y tarifa vigente',2,6],['l','J','Consultar resultado propio y de supervisión en su ámbito',1,7,'end'],
 ],[['a','b'],['b','c'],['c','d','Sí'],['c','e','No'],['e','f'],['d','f'],['f','g','ATC afectado','dashed'],['f','g2','Jefe afectado','dashed'],['f','h'],['g','h','Sustento','dashed'],['g2','h','Descargo propio','dashed'],['h','i'],['i','j','No'],['i','k','Sí'],['j','l'],['k','l']],
 [discipline?'La conducta debe acreditarse; no usar un reporte pendiente como prueba de reincidencia. La tarifa no se fija en el frontend.':'Una sola ocurrencia de uniforme por persona y día; no duplicar el mismo hecho. Las tarifas del jefe y del ATC son diferentes.',
  'La cronología distingue pérdida del bono y descuento por hechos posteriores. Los hechos propios del jefe corresponden a Administración; no se autoaprueba.',guard]);
};personal(false);personal(true);

p('Auditoría de Pagos · Equipo',root+'auditoria-activa','PDF p. 3: Comisión de Auditoría Activa (Caza-Errores).',['J','A','S','F','P','D'],[
 ['a','J','Detectar datos / flujo / proceso incompleto de su equipo',0,0,'start'],['b','S','¿Detección y orden de corrección previas al escalamiento externo?',1,0,'decision'],
 ['c','F','Acreditar si Facturación fue quien detectó el error después',2,1],['d','P','Aportar trazabilidad operativa y momento del hallazgo',3,1],
 ['e','J','Reportar el hecho, evidencia y orden de corrección',0,2],['f','A','Corregir la información del proceso y aportar sustento / descargo',0,3],
 ['g','S','Conservar un caso: detector, responsable, tiempos y fuente',1,4],['h','D','Revisar cronología y conflicto: el jefe no aprueba su comisión',3,4],
 ['i','S','¿Cumple el concepto Caza-Errores?',1,5,'decision'],['j','S','Reconocer importe según regla, sin duplicar concepto',0,6],['k','S','No reconocer premio; revisar otras consecuencias solo con hecho válido',2,6],['l','J','Consultar decisión y su comisión propia',1,7,'end'],
 ],[['a','b'],['b','e','Sí / sustentar'],['b','c','No / contrastar','dashed'],['c','g','Doble filtro','dashed'],['d','g','Fuente','dashed'],['e','f'],['f','g'],['g','h'],['h','i'],['i','j','Sí'],['i','k','No'],['j','l'],['k','l']],
 ['El menú transversal dice Auditoría de Pagos; para Jefatura abre la auditoría del equipo, no la bandeja administrativa global de Facturación.',
  'PDF: S/ 1 por error que el jefe detecta, reporta y ordena corregir antes de escalar. Un error detectado después por Facturación no prueba ese premio.',
  'Una posible penalidad de supervisión y una recompensa del detector requieren revisión separada dentro del mismo hecho, sin cobrar automáticamente por reportar.']);

p('Evidencias',root+'evidencias','PDF p. 3: respaldo de bonos, comisiones y revisión de fuentes; no es un concepto económico extra.',['J','A','S','D'],[
 ['a','J','Abrir Evidencias y filtrar tipo, estado, persona y período',0,0,'start'],['b','S','Cruzar permisos del módulo, autor y equipo vigente',1,0],['c','A','Registrar su evidencia desde la opción específica de origen',3,1],
 ['d','S','Mostrar expedientes propios / autorizados sin crear otro hecho',1,2],['e','J','Consultar fuente, documentos y resultado; capturar solo tipos permitidos',0,3],
 ['f','S','¿El jefe puede decidir este expediente sin conflicto?',1,4,'decision'],['g','J','Revisar caso del equipo y exigir sus condiciones reales',0,5],['h','D','Resolver caso propio del jefe, escalado o consolidado',3,5],
 ['i','S','Conservar una decisión trazable en el caso original',1,6],['j','J','Volver a la opción de origen o consultar resultado',0,7,'end'],
 ],[['a','b'],['b','d'],['c','d','Mismo caso','dashed'],['d','e'],['e','f'],['f','g','Sí'],['f','h','No'],['g','i'],['h','i'],['i','j']],
 ['La bandeja general no crea un nuevo tipo de bono ni amplía el permiso de una opción específica. No volver a capturar una evidencia ya registrada en su módulo.',
  'Un enlace o adjunto no equivale a aprobación ni a integración con Pancake. Las evidencias ajenas y casos fuera de vigencia permanecen restringidos.',independent]);

p('Mis Bonos y Descuentos',root+'mis-bonos-descuentos','PDF p. 3: resumen personal por concepto del jefe.',['J','S','D','F','P'],[
 ['a','J','Seleccionar período y consultar resultados propios',0,0,'start'],['b','S','Resolver identidad del beneficiario y vista de consulta',1,0],['c','F','Aportar hechos de supervisión sustentados para revisión',3,1],['d','P','Aportar operaciones / incidencias con trazabilidad',3,2],
 ['e','D','Confirmar hechos independientes y gestionar la liquidación oficial',2,3],['f','S','Separar ingresos, descuentos, pendientes y liquidado',1,4],['g','J','Abrir detalle del concepto y entender su fuente / decisión',0,5],['h','S','¿Hay información faltante o decisiones pendientes?',1,6,'decision'],
 ['i','J','Consultar el caso o aportar descargo; no autodescontarse ni aprobar',0,7,'end'],['j','J','Reconocer el resultado informado sin asumir desembolso',2,7,'end'],
 ],[['a','b'],['b','f'],['c','e','Reporte','dashed'],['d','e','Fuente','dashed'],['e','f','Resultado autorizado','dashed'],['f','g'],['g','h'],['h','i','Sí'],['h','j','No']],
 ['Esta opción personal no da acceso a Sueldos / Cierre ni a salarios ajenos. No sumar los ingresos del equipo al jefe.',
  'Conservar error, datos incompletos y pendiente como estados distintos de S/ 0.00. Una liquidación puede tener saldo todavía no pagado.',financial]);

const assigned=JSON.parse(fs.readFileSync(path.join(__dirname,'permisos-desarrollo.json'),'utf8'));
const canonical=[...new Set(pages.map(p=>p.route.split('?')[0]))].sort();
const routes=assigned.routes.map(r=>r.ruta).sort();
if(JSON.stringify(canonical)!==JSON.stringify(routes))throw Error('Las páginas no cubren exactamente los destinos asignados consultados');
const filename='Flujos_Jefe_de_Sede_Compensaciones_v2.drawio';
const result=render({dir:__dirname,pages,roles,filename});
fs.writeFileSync(path.join(__dirname,'mapa-y-fuentes.json'),JSON.stringify({date:'2026-11-04',scope:'17 rutas asignadas a cuentas de Jefatura en desarrollo + 3 vistas derivadas (Centro, Uniforme, Indisciplina). Permisos individuales y vigencia siguen siendo obligatorios.',pages:pages.map(p=>({page:p.name,route:p.route,pdf:p.pdf,roles:p.actors.map(r=>roles[r][0]),nodes:p.nodes.length,edges:p.edges.length})),sources:['src/features/compensaciones/shared/jefatura-route-policy.ts','src/features/compensaciones/shared/compensaciones-navigation.ts','src/features/compensaciones/shared/compensacion-destinos.ts','refactorizacion_compensaciones/plan-implementacion-20261031/roles/02-jefe-de-tienda.md','refactorizacion_compensaciones/avances/jefatura-orquestacion-1-20261102.md','refactorizacion_compensaciones/avances/jefatura-orquestacion-2-20261102.md','refactorizacion_compensaciones/avances/jefatura-orquestacion-3-20261102.md','backend/backend_implementacion/65.compensaciones_jefatura_descuentos.sql','backend/backend_implementacion/70.compensaciones_meta_sede_chats.sql','backend/backend_implementacion/71.compensaciones_meta_sede_revision.sql','backend/backend_implementacion/82.compensaciones_jefatura_equipo.sql','backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql','backend/backend_implementacion/85.compensaciones_jefatura_bonos_propios.sql','backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql','backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql'],limits:['Lectura de código, documentación y permisos de desarrollo; no nueva inspección DOM de sesión Jefatura.','Alerta Temprana figura como ruta permitida por perfil, pero no está asignada en las cuentas consultadas: no se presenta como opción disponible en este archivo.','Referencias PDF no sustituyen configuración ni cierran precisiones económicas pendientes.','Fuentes Pancake aún no integradas.','No se cambiaron permisos, equipos, datos ni funciones de la aplicación.']},null,2));
console.log(JSON.stringify({...result,file:path.join(__dirname,filename)}));
