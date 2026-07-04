function p = params_ONEE()
p.name = 'Reseau interconnecte ONEE - Maroc';
p.case = 'ONEE';

p.f_nom     = 50;
p.S_base    = 11000e6;
p.P_load0   = 6500e6;

p.H  = 5.0;
p.D  = 1.5;
p.R  = 0.05;
p.Tg = 6.0;
p.P_gov_max = 0.15;
p.Ki_agc    = 0.08;

p.t_fault = 10;
p.P_loss  = 1540e6;

p.f_alert   = 49.5;
p.f_stage1  = 49.0; p.shed_stage1 = 0.10;
p.f_stage2  = 48.7; p.shed_stage2 = 0.15;
p.f_stage3  = 48.4; p.shed_stage3 = 0.20;
p.t_confirm = 0.30;

p.f_restore      = 49.90;
p.t_restore_hold = 5.0;
p.f_collapse     = 47.5;

p.dt    = 0.02;
p.t_end = 200;
end
