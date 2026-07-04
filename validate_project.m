function report = validate_project(varargin)
ip = inputParser;
ip.addParameter('OutputDir', fullfile('results', 'validation'), @(x) ischar(x) || isstring(x));
ip.parse(varargin{:});

out_dir = char(ip.Results.OutputDir);
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

[results, summary] = run_all('ALL', ...
    'OutputDir', out_dir, ...
    'MakePlots', false, ...
    'SaveFigures', false);

case_fields = fieldnames(results);
rows = {};

for i = 1:numel(case_fields)
    r = results.(case_fields{i});
    case_id = r.p.case;

    signal_pack = [r.t, r.f, r.Pm_pu, r.shed_frac, r.P_loss_MW];
    rows = add_check(rows, case_id, 'finite_signals', all(isfinite(signal_pack)), ...
        'All logged numeric signals must be finite.');

    rows = add_check(rows, case_id, 'no_collapse', ~r.summary.collapse, ...
        sprintf('Frequency nadir %.3f Hz (collapse threshold %.1f Hz).', ...
        r.summary.f_nadir_Hz, r.p.f_collapse));

    rows = add_check(rows, case_id, 'ufls_triggered', r.summary.max_shed_percent > 0, ...
        sprintf('Max shed %.1f %%.', r.summary.max_shed_percent));

    rows = add_check(rows, case_id, 'grid_restored', r.summary.restored_by_end, ...
        sprintf('Final shed %.1f %%, final state %d.', r.summary.final_shed_percent, r.state(end)));

    rows = add_check(rows, case_id, 'state_bounds', all(r.state >= 0 & r.state <= 5), ...
        sprintf('State range [%d, %d].', min(r.state), max(r.state)));

    rows = add_check(rows, case_id, 'governor_bounds', ...
        all(r.Pm_pu >= -1e-9 & r.Pm_pu <= r.p.P_gov_max + 1e-9), ...
        sprintf('Pm_pu range [%.3f, %.3f].', min(r.Pm_pu), max(r.Pm_pu)));
end

report = cell2table(rows, 'VariableNames', {'Case', 'Check', 'Pass', 'Detail'});
writetable(report, fullfile(out_dir, 'validation_report.csv'));
writetable(summary, fullfile(out_dir, 'summary.csv'));

if any(~report.Pass)
    disp(report(~report.Pass, :));
    error('Validation projet echouee.');
end

fprintf('\nValidation projet OK (%d controles).\n', height(report));
disp(summary);
end

function rows = add_check(rows, case_id, check_name, pass, detail)
rows(end + 1, :) = {case_id, check_name, logical(pass), detail};
end
