function results = main_simulation(case_id, verbose)
if nargin < 1 || isempty(case_id); case_id = 'ONEE'; end
if nargin < 2 || isempty(verbose); verbose = true; end

addpath('params', 'modules');

case_id = upper(char(string(case_id)));
switch case_id
    case 'ONEE'
        p = params_ONEE();
    case 'SENELEC'
        p = params_SENELEC();
    otherwise
        error('Cas inconnu "%s". Utiliser ONEE ou SENELEC.', case_id);
end

dt = p.dt;
N  = round(p.t_end / dt) + 1;
t_vec = (0:N-1) * dt;

f         = p.f_nom;
Pm        = 0;
Pm_agc    = 0;
state     = 0;
shed_frac = 0;
confirm_t = 0;
restore_t = 0;

log_f      = zeros(1, N);
log_Pm     = zeros(1, N);
log_Pm_agc = zeros(1, N);
log_state  = zeros(1, N);
log_shed   = zeros(1, N);
log_Ploss  = zeros(1, N);

for k = 1:N
    t = t_vec(k);
    P_loss_active = 0;
    if t >= p.t_fault
        P_loss_active = p.P_loss;
    end

    [state, shed_frac, confirm_t, restore_t] = ...
        ufls_automaton(f, state, shed_frac, confirm_t, restore_t, p, dt);

    P_shed = shed_frac * p.P_load0;
    [f_next, Pm_next, Pm_agc_next] = grid_dynamics(f, Pm, Pm_agc, P_loss_active, P_shed, p, dt);

    log_f(k)      = f;
    log_Pm(k)     = Pm;
    log_Pm_agc(k) = Pm_agc;
    log_state(k)  = state;
    log_shed(k)   = shed_frac;
    log_Ploss(k)  = P_loss_active;

    f      = f_next;
    Pm     = Pm_next;
    Pm_agc = Pm_agc_next;
end

[f_min, k_min] = min(log_f);

results.t         = t_vec;
results.f         = log_f;
results.Pm_pu     = log_Pm;
results.Pm_MW     = log_Pm * p.S_base / 1e6;
results.Pm_agc_pu = log_Pm_agc;
results.Pm_agc_MW = log_Pm_agc * p.S_base / 1e6;
results.state     = log_state;
results.shed_frac = log_shed;
results.P_shed_MW = log_shed * p.P_load0 / 1e6;
results.P_loss_MW = log_Ploss / 1e6;
results.p         = p;

results.summary = struct( ...
    'case_id', case_id, ...
    'name', p.name, ...
    'f_nadir_Hz', f_min, ...
    't_nadir_s', t_vec(k_min), ...
    'max_shed_percent', max(log_shed) * 100, ...
    'final_shed_percent', log_shed(end) * 100, ...
    'collapse', any(log_f < p.f_collapse), ...
    'restored_by_end', log_shed(end) == 0 && log_state(end) == 0);

if verbose
    fprintf('\n=== %s ===\n', p.name);
    fprintf('Frequence nadir   : %.3f Hz a t = %.2f s\n', results.summary.f_nadir_Hz, results.summary.t_nadir_s);
    fprintf('Delestage max     : %.1f %%\n', results.summary.max_shed_percent);
    fprintf('Delestage final   : %.1f %%\n', results.summary.final_shed_percent);
    fprintf('Effondrement      : %s\n', bool_str(results.summary.collapse));
    fprintf('Reseau restaure   : %s\n', bool_str(results.summary.restored_by_end));
end
end

function s = bool_str(b)
if b
    s = 'OUI';
else
    s = 'NON';
end
end
