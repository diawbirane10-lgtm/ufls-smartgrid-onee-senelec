function p = params_SENELEC()
p.name = 'Reseau interconnecte SENELEC - Senegal';
p.case = 'SENELEC';

p.f_nom     = 50;
p.S_base    = 1400e6;
p.P_load0   = 700e6;

p.H  = 3.0;
p.D  = 1.0;
p.R  = 0.05;
p.Tg = 4.0;
p.P_gov_max = 0.12;
p.Ki_agc    = 0.08;

p.t_fault = 10;
p.P_loss  = 168e6;

p.f_alert   = 49.5;
p.f_stage1  = 49.0; p.shed_stage1 = 0.12;
p.f_stage2  = 48.6; p.shed_stage2 = 0.18;
p.f_stage3  = 48.2; p.shed_stage3 = 0.25;
p.t_confirm = 0.25;

p.f_restore      = 49.90;
p.t_restore_hold = 6.0;
p.f_collapse     = 47.0;

p.dt    = 0.02;
p.t_end = 200;
end
