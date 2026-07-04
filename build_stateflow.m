function build_stateflow(case_id, open_model)
if nargin < 1 || isempty(case_id); case_id = 'ONEE'; end
if nargin < 2; open_model = ~is_batch_runtime(); end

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

sys = ['sf_ufls_' lower(case_id)];
if bdIsLoaded(sys); close_system(sys, 0); end
new_system(sys);
if open_model
    open_system(sys);
end

set_param(sys, ...
    'SolverType', 'Fixed-step', ...
    'Solver',     'FixedStepDiscrete', ...
    'FixedStep',  num2str(p.dt), ...
    'StopTime',   num2str(p.t_end));

xo = 80; yo = 80; W = 170; H = 60; Dx = 260; Dy = 170;
pos = @(col, row) [xo + col * Dx, yo + row * Dy, xo + col * Dx + W, yo + row * Dy + H];

blk_fault = [sys '/Perte_Production'];
blk_grid  = [sys '/Dynamique_Reseau'];
blk_relay = 'Relais_UFLS';
blk_gain  = [sys '/Frac_vers_MW'];
blk_mux   = [sys '/Mux_Sorties'];
blk_scope = [sys '/Scope'];
blk_ws    = [sys '/Vers_Workspace'];

add_block('simulink/Sources/Step', blk_fault, 'Position', pos(0, 1));
set_param(blk_fault, 'Time', num2str(p.t_fault), 'Before', '0', 'After', num2str(p.P_loss));

add_block('simulink/Ports & Subsystems/Subsystem', blk_grid, 'Position', pos(1, 1));
build_subsystem_grid(blk_grid, p);

add_block('simulink/Math Operations/Gain', blk_gain, 'Position', pos(1, 0));
set_param(blk_gain, 'Gain', num2str(p.P_load0));

build_relay_chart(sys, blk_relay, p, pos(2, 0));

add_block('simulink/Signal Routing/Mux', blk_mux, 'Position', pos(3, 0));
set_param(blk_mux, 'Inputs', '5');
add_block('simulink/Sinks/Scope', blk_scope, 'Position', pos(4, 0));
set_param(blk_scope, 'NumInputPorts', '1');
add_block('simulink/Sinks/To Workspace', blk_ws, 'Position', pos(4, 1));
set_param(blk_ws, 'VariableName', 'sf_out', 'SaveFormat', 'Structure With Time');

add_line(sys, 'Perte_Production/1', 'Dynamique_Reseau/1');
add_line(sys, 'Frac_vers_MW/1',      'Dynamique_Reseau/2');
add_line(sys, 'Dynamique_Reseau/1', [blk_relay '/1']);
add_line(sys, [blk_relay '/2'],      'Frac_vers_MW/1');

add_line(sys, 'Dynamique_Reseau/1', 'Mux_Sorties/1');
add_line(sys, 'Dynamique_Reseau/2', 'Mux_Sorties/2');
add_line(sys, [blk_relay '/1'],      'Mux_Sorties/3');
add_line(sys, [blk_relay '/2'],      'Mux_Sorties/4');
add_line(sys, 'Perte_Production/1', 'Mux_Sorties/5');
add_line(sys, 'Mux_Sorties/1',       'Scope/1');
add_line(sys, 'Mux_Sorties/1',       'Vers_Workspace/1');

if open_model
    set_param(sys, 'ZoomFactor', 'FitSystem');
end
save_system(sys);
fprintf('Modele Simulink+Stateflow "%s.slx" cree.\n', sys);
end


function build_subsystem_grid(blk, p)
delete_block([blk '/In1']);
delete_block([blk '/Out1']);

add_block('simulink/User-Defined Functions/MATLAB Function', [blk '/GridStep'], ...
    'Position', [140 80 360 200]);
set_mlfcn([blk '/GridStep'], get_grid_script(p));

add_block('simulink/Discrete/Unit Delay', [blk '/UD_f'],      'Position', [420 90  480 110]);
add_block('simulink/Discrete/Unit Delay', [blk '/UD_Pm'],     'Position', [420 140 480 160]);
add_block('simulink/Discrete/Unit Delay', [blk '/UD_Pmagc'],  'Position', [420 190 480 210]);
set_param([blk '/UD_f'],     'InitialCondition', num2str(p.f_nom), 'SampleTime', num2str(p.dt));
set_param([blk '/UD_Pm'],    'InitialCondition', '0',              'SampleTime', num2str(p.dt));
set_param([blk '/UD_Pmagc'], 'InitialCondition', '0',              'SampleTime', num2str(p.dt));

add_block('simulink/Ports & Subsystems/In1',  [blk '/P_loss_in'], 'Position', [20  90  50 110], 'Port', '1');
add_block('simulink/Ports & Subsystems/In1',  [blk '/P_shed_in'], 'Position', [20 150  50 170], 'Port', '2');
add_block('simulink/Ports & Subsystems/Out1', [blk '/f_out'],     'Position', [560  90 590 110], 'Port', '1');
add_block('simulink/Ports & Subsystems/Out1', [blk '/Pm_out'],    'Position', [560 140 590 160], 'Port', '2');

add_line(blk, 'UD_f/1',      'GridStep/1');
add_line(blk, 'UD_Pm/1',     'GridStep/2');
add_line(blk, 'UD_Pmagc/1',  'GridStep/3');
add_line(blk, 'P_loss_in/1', 'GridStep/4');
add_line(blk, 'P_shed_in/1', 'GridStep/5');

add_line(blk, 'GridStep/1', 'UD_f/1');
add_line(blk, 'GridStep/2', 'UD_Pm/1');
add_line(blk, 'GridStep/3', 'UD_Pmagc/1');

add_line(blk, 'UD_f/1',  'f_out/1');
add_line(blk, 'UD_Pm/1', 'Pm_out/1');
end


function build_relay_chart(sys, name, p, position)
add_block('sflib/Chart', [sys '/' name], 'Position', position);
rt    = sfroot();
chart = rt.find('-isa', 'Stateflow.Chart', 'Path', [sys '/' name]);
chart.ActionLanguage = 'MATLAB';

d_f = Stateflow.Data(chart);
d_f.Name = 'f'; d_f.Scope = 'Input'; d_f.Port = 1; d_f.DataType = 'double';

d_state = Stateflow.Data(chart);
d_state.Name = 'state_id'; d_state.Scope = 'Output'; d_state.Port = 1; d_state.DataType = 'double';
d_state.Props.InitialValue = '0';

d_shed = Stateflow.Data(chart);
d_shed.Name = 'shed_frac'; d_shed.Scope = 'Output'; d_shed.Port = 2; d_shed.DataType = 'double';
d_shed.Props.InitialValue = '0';

add_local(chart, 'confirm_t');
add_local(chart, 'restore_t');

n = @(v) sprintf('%.10g', v);

s_normal  = add_state(chart, 'NORMAL',  [40  60 200 90],  'entry: state_id = 0; shed_frac = 0;');
s_alert   = add_state(chart, 'ALERT',   [320 60 200 90],  sprintf(['entry: state_id = 1; confirm_t = 0;\n' ...
    'during: if f < %s; confirm_t = confirm_t + %s; else; confirm_t = 0; end;'], n(p.f_stage1), n(p.dt)));
s_shed1   = add_state(chart, 'SHED1',   [600 60 220 110], sprintf(['entry: state_id = 2; shed_frac = %s; confirm_t = 0; restore_t = 0;\n' ...
    'during: if f < %s; confirm_t = confirm_t + %s; else; confirm_t = 0; end;\n' ...
    'if f >= %s; restore_t = restore_t + %s; else; restore_t = 0; end;'], ...
    n(p.shed_stage1), n(p.f_stage2), n(p.dt), n(p.f_restore), n(p.dt)));
s_shed2   = add_state(chart, 'SHED2',   [900 60 220 110], sprintf(['entry: state_id = 3; shed_frac = %s; confirm_t = 0;\n' ...
    'during: if f < %s; confirm_t = confirm_t + %s; else; confirm_t = 0; end;\n' ...
    'if f >= %s; restore_t = restore_t + %s; else; restore_t = 0; end;'], ...
    n(p.shed_stage2), n(p.f_stage3), n(p.dt), n(p.f_restore), n(p.dt)));
s_shed3   = add_state(chart, 'SHED3',   [1200 60 200 90], sprintf(['entry: state_id = 4; shed_frac = %s; restore_t = 0;\n' ...
    'during: if f >= %s; restore_t = restore_t + %s; else; restore_t = 0; end;'], ...
    n(p.shed_stage3), n(p.f_restore), n(p.dt)));
s_restore = add_state(chart, 'RESTORE', [600 320 320 220], sprintf(['entry: state_id = 5; restore_t = 0;\n' ...
    'during: if f < %s; restore_t = 0;\n' ...
    'else; restore_t = restore_t + %s;\n' ...
    '  if restore_t >= %s;\n' ...
    '    if shed_frac >= %s - 1e-9; shed_frac = %s;\n' ...
    '    elseif shed_frac >= %s - 1e-9; shed_frac = %s;\n' ...
    '    else; shed_frac = 0;\n' ...
    '    end;\n' ...
    '    restore_t = 0;\n' ...
    '  end;\n' ...
    'end;'], n(p.f_restore), n(p.dt), n(p.t_restore_hold), ...
    n(p.shed_stage3), n(p.shed_stage2), n(p.shed_stage2), n(p.shed_stage1)));

add_default_transition(chart, s_normal);
add_transition(chart, s_normal, s_alert,   sprintf('[f < %s]', n(p.f_alert)),        3, 9);
add_transition(chart, s_alert,  s_normal,  sprintf('[f >= %s]', n(p.f_alert)),       0, 0);
add_transition(chart, s_alert,  s_shed1,   sprintf('[confirm_t >= %s]', n(p.t_confirm)), 3, 9);
add_transition(chart, s_shed1,  s_shed2,   sprintf('[confirm_t >= %s]', n(p.t_confirm)), 3, 9);
add_transition(chart, s_shed1,  s_restore, sprintf('[restore_t >= %s]', n(p.t_restore_hold)), 6, 0);
add_transition(chart, s_shed2,  s_shed3,   sprintf('[confirm_t >= %s]', n(p.t_confirm)), 3, 9);
add_transition(chart, s_shed2,  s_restore, sprintf('[restore_t >= %s]', n(p.t_restore_hold)), 6, 0);
add_transition(chart, s_shed3,  s_restore, sprintf('[restore_t >= %s]', n(p.t_restore_hold)), 6, 3);
add_transition(chart, s_restore,s_normal,  '[shed_frac <= 0]', 9, 6);
end


function d = add_local(chart, name)
d = Stateflow.Data(chart);
d.Name = name;
d.Scope = 'Local';
d.DataType = 'double';
d.Props.InitialValue = '0';
end


function s = add_state(chart, name, position, actions)
s = Stateflow.State(chart);
s.Name = name;
s.Position = position;
s.LabelString = sprintf('%s\n%s', name, actions);
end


function add_default_transition(chart, dest)
t = Stateflow.Transition(chart);
t.Destination = dest;
t.DestinationOClock = 9;
end


function add_transition(chart, src, dest, cond, src_oclock, dest_oclock)
t = Stateflow.Transition(chart);
t.Source      = src;
t.Destination = dest;
t.LabelString = cond;
if nargin > 4 && ~(src_oclock == 0 && dest_oclock == 0)
    t.SourceOClock      = src_oclock;
    t.DestinationOClock = dest_oclock;
end
end


function s = get_grid_script(p)
s = sprintf([...
'function [f_next, Pm_next, Pm_agc_next] = fcn(f, Pm, Pm_agc, P_loss_active, P_shed)\n' ...
'f_nom = %g; S_base = %g; H = %g; D = %g; R = %g; Tg = %g; Ki_agc = %g; P_gov_max = %g; dt = %g;\n' ...
'df_pu = (f - f_nom) / f_nom;\n' ...
'dP_L_pu = (P_loss_active - P_shed) / S_base;\n' ...
'u = -df_pu / R + Pm_agc;\n' ...
'dPm = (-Pm + u) / Tg;\n' ...
'Pm_next = max(0, min(P_gov_max, Pm + dPm * dt));\n' ...
'dPm_agc = -Ki_agc * df_pu;\n' ...
'Pm_agc_next = max(0, min(P_gov_max, Pm_agc + dPm_agc * dt));\n' ...
'ddf_pu = (Pm - dP_L_pu - D * df_pu) / (2 * H);\n' ...
'df_pu_next = df_pu + ddf_pu * dt;\n' ...
'f_next = f_nom * (1 + df_pu_next);\n' ...
'end'], p.f_nom, p.S_base, p.H, p.D, p.R, p.Tg, p.Ki_agc, p.P_gov_max, p.dt);
end


function set_mlfcn(blk, script)
rt = sfroot();
ch = rt.find('-isa', 'Stateflow.EMChart', 'Path', blk);
if isempty(ch)
    error('MATLAB Function introuvable: %s', blk);
end
ch(1).Script = script;
end


function tf = is_batch_runtime()
tf = ~usejava('desktop');
try
    tf = tf || ~feature('ShowFigureWindows');
catch
end
end
