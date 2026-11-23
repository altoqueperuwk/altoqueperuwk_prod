module.exports=async(c,{liquidation})=>{
 const checks=[];const check=(name,ok)=>{if(!ok)throw Error('Caso fallido: '+name);checks.push(name);};
 const open=(await c.query('SELECT f_get_tb_compensacion_reporte_financiero(-204009) AS v')).rows[0].v;
 check('reporte_abierto_contiene_bono',Number(open.resumen.total_bonos)>=200);
 check('reporte_abierto_concilia_pago',Number(open.items.find(x=>String(x.id_colaborador)==='-204005').total_pagado)===Number(liquidation.total_pagar));
 await c.query("UPDATE tb_compensacion_periodo SET estado_periodo='EN_REVISION' WHERE id=-204009");
 const validation=(await c.query('SELECT f_get_tb_compensacion_cierre_prevalidar(-204009,true) AS v')).rows[0].v;
 if(!validation.puede_cerrar)throw Error('Fixture de cierre bloqueado: '+JSON.stringify(validation.bloqueos));
  const close=(await c.query('SELECT f_post_tb_compensacion_cierre(-204009,true) AS v')).rows[0].v;
  check('cierre_crea_snapshot',close.creado===true);
  check('periodo_queda_cerrado',(await c.query('SELECT estado_periodo FROM tb_compensacion_periodo WHERE id=-204009')).rows[0].estado_periodo==='CERRADO');
 const integrity=(await c.query('SELECT f_get_tb_compensacion_cierre_validar_integridad($1) AS v',[close.id_cierre])).rows[0].v;
 check('cierre_snapshot_integro',integrity.integro===true);
 const frozen=(await c.query('SELECT f_get_tb_compensacion_reporte_financiero(-204009) AS v')).rows[0].v;
 check('reporte_cerrado_usa_cierre',String(frozen.id_cierre)===String(close.id_cierre));
 check('reporte_cerrado_concilia_total',Number(frozen.resumen.total_pagar)===Number(open.resumen.total_pagar));
 await c.query('UPDATE tb_compensacion_meta_sede SET valor_meta=999999 WHERE id=-204004');
 const unchanged=(await c.query('SELECT f_get_tb_compensacion_reporte_financiero(-204009) AS v')).rows[0].v;
 check('reporte_cerrado_no_cambia_con_meta',JSON.stringify(unchanged.resumen)===JSON.stringify(frozen.resumen));
 await c.query('SAVEPOINT closed09');let rejected=false;
 try{await c.query("SELECT f_post_tb_compensacion_liquidacion_calcular(-204009,-204005,'No debe recalcular')");}catch(e){rejected=e.code==='P0001'&&/no admite calculos/i.test(e.message);}
 await c.query('ROLLBACK TO SAVEPOINT closed09');check('cierre_impide_recalcular',rejected);
 return checks;
};
