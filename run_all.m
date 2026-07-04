function [results, summary] = run_all(case_ids, varargin)
if nargin < 1 || isempty(case_ids)
    case_ids = {'ONEE', 'SENELEC'};
end

default_visible = 'on';
default_close   = false;
if is_batch_runtime()
    default_visible = 'off';
    default_close   = true;
end

ip = inputParser;
ip.addParameter('OutputDir', 'results', @(x) ischar(x) || isstring(x));
ip.addParameter('MakePlots', true, @(x) islogical(x) && isscalar(x));
ip.addParameter('SaveFigures', true, @(x) islogical(x) && isscalar(x));
ip.addParameter('Visible', default_visible, @(x) ischar(x) || isstring(x));
ip.addParameter('CloseFigures', default_close, @(x) islogical(x) && isscalar(x));
ip.parse(varargin{:});

out_dir = char(ip.Results.OutputDir);
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

addpath('params', 'modules');
cases = normalize_cases(case_ids);

fprintf('Simulation reseau - relais de delestage UFLS\n');
fprintf('Dossier resultats : %s\n', out_dir);

results   = struct();
summaries = repmat(empty_summary(), numel(cases), 1);

for i = 1:numel(cases)
    case_id = cases{i};
    fprintf('\n--- Cas %s ---\n', case_id);

    r = main_simulation(case_id, true);
    field_name = matlab.lang.makeValidName(case_id);
    results.(field_name) = r;
    summaries(i) = r.summary;

    save(fullfile(out_dir, [lower(case_id) '_results.mat']), 'r');

    if ip.Results.MakePlots
        postprocess(r, ...
            'OutputDir', out_dir, ...
            'Visible', ip.Results.Visible, ...
            'SaveFigures', ip.Results.SaveFigures, ...
            'CloseFigures', ip.Results.CloseFigures);
    end
end

summary = struct2table(summaries);
writetable(summary, fullfile(out_dir, 'summary.csv'));
save(fullfile(out_dir, 'all_results.mat'), 'results', 'summary');

fprintf('\nResume des simulations\n');
disp(summary);
end

function cases = normalize_cases(case_ids)
case_list = cellstr(string(case_ids));
if numel(case_list) == 1 && strcmpi(case_list{1}, 'ALL')
    cases = {'ONEE', 'SENELEC'};
    return;
end

cases = cell(size(case_list));
for i = 1:numel(case_list)
    case_id = upper(strtrim(case_list{i}));
    switch case_id
        case {'ONEE', 'SENELEC'}
            cases{i} = case_id;
        otherwise
            error('Cas inconnu "%s". Utiliser ONEE, SENELEC ou ALL.', case_list{i});
    end
end
end

function s = empty_summary()
s = struct( ...
    'case_id', '', ...
    'name', '', ...
    'f_nadir_Hz', NaN, ...
    't_nadir_s', NaN, ...
    'max_shed_percent', NaN, ...
    'final_shed_percent', NaN, ...
    'collapse', false, ...
    'restored_by_end', false);
end

function tf = is_batch_runtime()
tf = ~usejava('desktop');
try
    tf = tf || ~feature('ShowFigureWindows');
catch
end
end
