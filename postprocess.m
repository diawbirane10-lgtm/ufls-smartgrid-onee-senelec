function figs = postprocess(r, varargin)
ip = inputParser;
ip.addParameter('OutputDir', '', @(x) ischar(x) || isstring(x));
ip.addParameter('Visible', 'on', @(x) ischar(x) || isstring(x));
ip.addParameter('SaveFigures', false, @(x) islogical(x) && isscalar(x));
ip.addParameter('CloseFigures', false, @(x) islogical(x) && isscalar(x));
ip.parse(varargin{:});

out_dir      = char(ip.Results.OutputDir);
visible      = char(ip.Results.Visible);
save_figures = ip.Results.SaveFigures;
close_figs   = ip.Results.CloseFigures;

if save_figures && isempty(out_dir)
    out_dir = 'results';
end
if ~isempty(out_dir) && ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

p      = r.p;
t      = r.t(:);
col    = [1.0 0.50 0.05];
prefix = lower(regexprep(p.case, '[^A-Za-z0-9]+', '_'));

state_names = {'NORMAL', 'ALERT', 'SHED1', 'SHED2', 'SHED3', 'RESTORE'};

figs = gobjects(1, 1);

figs(1) = figure('Name', [p.name ' - Delestage frequencemetrique'], ...
    'NumberTitle', 'off', 'Visible', visible, 'Position', [80 80 1300 800]);

subplot(2, 2, 1);
plot(t, r.f(:), 'Color', col, 'LineWidth', 1.5); hold on;
yline(p.f_alert,   'k:',  'Alert');
yline(p.f_stage1,  'r--', 'Stage 1');
yline(p.f_stage2,  'r--', 'Stage 2');
yline(p.f_stage3,  'r--', 'Stage 3');
yline(p.f_restore, 'g--', 'Restauration');
yline(p.f_collapse, 'k-', 'Effondrement', 'LineWidth', 1.2);
xlabel('Temps [s]'); ylabel('f [Hz]');
title('Frequence reseau');
grid on; box on;

subplot(2, 2, 2);
plot(t, r.Pm_MW(:), 'Color', col, 'LineWidth', 1.5); hold on;
plot(t, r.P_loss_MW(:), 'k--', 'LineWidth', 1.0);
xlabel('Temps [s]'); ylabel('P [MW]');
legend({'Reponse gouverneur', 'Perte de production'}, 'Location', 'best');
title('Reserve primaire vs perturbation');
grid on; box on;

subplot(2, 2, 3);
stairs(t, r.P_shed_MW(:), 'Color', col, 'LineWidth', 1.5);
xlabel('Temps [s]'); ylabel('P delestee [MW]');
title('Puissance delestee par le relais UFLS');
grid on; box on;

subplot(2, 2, 4);
stairs(t, r.state(:), 'Color', col, 'LineWidth', 1.5);
yticks(0:5); yticklabels(state_names); ylim([-0.5 5.5]);
xlabel('Temps [s]'); ylabel('Etat automate');
title('Etat du relais UFLS (Stateflow)');
grid on; box on;

sgtitle(sprintf('%s | f_{nadir} = %.3f Hz | delestage max %.1f %%', ...
    p.name, r.summary.f_nadir_Hz, r.summary.max_shed_percent), ...
    'FontSize', 12, 'FontWeight', 'bold');

if save_figures
    exportgraphics(figs(1), fullfile(out_dir, [prefix '_ufls.png']), 'Resolution', 160);
end

if close_figs
    close(figs);
end
end
