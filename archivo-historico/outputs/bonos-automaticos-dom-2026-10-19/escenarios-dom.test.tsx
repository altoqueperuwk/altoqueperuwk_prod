// Pruebas de componentes con datos sinteticos. No son datos del navegador real.
import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/react';
import { afterEach, expect, it, vi } from 'vitest';
import { writeFile } from 'node:fs/promises';
import type { ReactNode } from 'react';
import { BonoMesAdminPage } from '../../src/features/compensaciones/evidencias/bono-mes-admin-page';
import type { EvidenciaTipo } from '../../src/features/compensaciones/evidencias/evidencias.types';

const mocks=vi.hoisted(()=>({get:vi.fn(),validate:vi.fn()}));
vi.mock('../../src/features/compensaciones/evidencias/bono-automatico.service',()=>({getSeleccionBonoMes:mocks.get,validarSeleccionBonoMes:mocks.validate}));
vi.mock('../../src/components/application/app-layout',()=>({AppLayout:({children}:{children:ReactNode})=><main>{children}</main>}));
vi.mock('../../src/features/compensaciones/evidencias/tarjeta-tercero-form',()=>({fechaLima:()=> '2026-10-18'}));
afterEach(()=>{cleanup();vi.resetAllMocks();});
const type={id:1,codigo:'COLABORADOR_MES_ATENCIONES',nombre:'Colaborador del mes por atenciones'} as EvidenciaTipo;
const base={periodo:'2026-10-01',codigo:type.codigo,estado:'PRESELECCION_VALIDABLE',criterio_principal:'Más atenciones',desempate:'Otro indicador y menor tardanza',elegibilidad:'Puntualidad y disciplina',importe_referencia:100};
const candidate={id_colaborador:901,nombre:'ASESORA SINTÉTICA QA',documento:'00000000',sede:'Sede QA',atenciones:12,calificaciones_4_5:4,minutos_tarde:0,estado_puntualidad:'CONSERVA',importe_referencia:100,elegible:true,puesto:1,es_preseleccionado:true,requiere_desempate:false};
it('asistencia pendiente impide validar incluso si hay preseleccion',async()=>{
 mocks.get.mockResolvedValue({...base,estado:'ASISTENCIA_PENDIENTE',candidatos:[candidate]});
 render(<BonoMesAdminPage type={type}/>);
 await screen.findByText('Falta completar o validar asistencia');
 expect(screen.queryByRole('button',{name:'Validar preselección'})).toBeNull();
 expect(mocks.validate).not.toHaveBeenCalled();
});
it('disciplina perdida excluye al candidato y no ofrece validacion',async()=>{
 mocks.get.mockResolvedValue({...base,estado:'SIN_CANDIDATOS',candidatos:[{...candidate,elegible:false,estado_puntualidad:'PERDIDO',motivo_elegibilidad:'Incidencia de disciplina aprobada',es_preseleccionado:false,puesto:null}]});
 render(<BonoMesAdminPage type={type}/>);
 expect(await screen.findByText('No elegible: Incidencia de disciplina aprobada')).toBeVisible();
 expect(screen.queryByRole('button',{name:'Validar preselección'})).toBeNull();
});
it('empate exige motivo y envia una decision justificada con datos sinteticos',async()=>{
 mocks.get.mockResolvedValue({...base,estado:'DESEMPATE_ADMINISTRATIVO',candidatos:[{...candidate,es_preseleccionado:false,requiere_desempate:true}]});
 mocks.validate.mockResolvedValue({id_evento:901,estado:'APROBADO',importe:100,idempotente:false});
 render(<BonoMesAdminPage type={type}/>);
 fireEvent.click(await screen.findByRole('button',{name:'Resolver y validar'}));
 expect(await screen.findByRole('alert')).toHaveTextContent('al menos 10 caracteres');
 expect(mocks.validate).not.toHaveBeenCalled();
 fireEvent.change(screen.getByLabelText('Justificación para resolver el empate'),{target:{value:'Revisión sintética QA con evidencia equivalente'}});
 fireEvent.click(screen.getByRole('button',{name:'Resolver y validar'}));
 expect(await screen.findByRole('status')).toHaveTextContent('100.00');
 expect(mocks.validate).toHaveBeenCalledWith(type.codigo,'2026-10',901,'Revisión sintética QA con evidencia equivalente');
});
it('REPRODUCCION DE DEFECTO: el reintento con contrato SQL actual muestra NaN',async()=>{
 mocks.get.mockResolvedValue({...base,candidatos:[candidate]});
 mocks.validate.mockResolvedValueOnce({id_evento:901,estado:'APROBADO',importe:100,idempotente:false})
   .mockResolvedValueOnce({id_evento:901,estado:'APROBADO',idempotente:true});
 render(<BonoMesAdminPage type={type}/>);
 fireEvent.click(await screen.findByRole('button',{name:'Validar preselección'}));
 expect(await screen.findByRole('status')).toHaveTextContent('100.00');
 await waitFor(()=>expect(screen.getByRole('button',{name:'Validar preselección'})).not.toBeDisabled());
 fireEvent.click(screen.getByRole('button',{name:'Validar preselección'}));
 await waitFor(()=>expect(screen.getByRole('status')).toHaveTextContent('NaN'));
 await writeFile('outputs/bonos-automaticos-dom-2026-10-19/06-reintento-defecto-sintetico.dom.txt',document.querySelector('main')!.outerHTML);
});
