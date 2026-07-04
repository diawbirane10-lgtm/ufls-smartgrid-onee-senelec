function [f_next, Pm_next, Pm_agc_next] = grid_dynamics(f, Pm, Pm_agc, P_loss_active, P_shed, p, dt)
df_pu = (f - p.f_nom) / p.f_nom;

dP_L_pu = (P_loss_active - P_shed) / p.S_base;

u       = -df_pu / p.R + Pm_agc;
dPm     = (-Pm + u) / p.Tg;
Pm_next = max(0, min(p.P_gov_max, Pm + dPm * dt));

dPm_agc     = -p.Ki_agc * df_pu;
Pm_agc_next = max(0, min(p.P_gov_max, Pm_agc + dPm_agc * dt));

ddf_pu     = (Pm - dP_L_pu - p.D * df_pu) / (2 * p.H);
df_pu_next = df_pu + ddf_pu * dt;

f_next = p.f_nom * (1 + df_pu_next);
end
