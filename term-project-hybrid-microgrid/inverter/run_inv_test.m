%% run_inv_test.m - runs the inverter test in both modes and prints a table and a plot
%   Mode 1: the inverter holds Vdc while the DC test source injects or draws P_dc(t)
%   Mode 2: the inverter follows P*(t), Q*(t) from a stiff DC bus

here = fileparts(mfilename('fullpath'));
cd(here);
m = 'inv_test';
load_system(m);
inv_params;

modes = {'Mode 1: Vdc control', 'Mode 2: P*, Q* tracking'};
for k = 1:2
    Simulink.sdi.clear;
    out = sim(Simulink.SimulationInput(m).setVariable('inv_mode', k));
    y = out.logsout.get('meas').Values;
    d = double(squeeze(y.Data)); if size(d, 1) == 8, d = d.'; end
    R(k).t = y.Time; R(k).d = d; %#ok<SAGROW>
end
Simulink.sdi.clear;

%% Table: averages at the end of each reference plateau
w = [0.15 0.20; 0.25 0.30; 0.45 0.50];
fprintf('\n%-24s %-12s %8s %8s %8s %8s %8s %8s\n', '', 'window', 'P', 'Q', 'Vdc', 'id', 'iq', 'f');
for k = 1:2
    for j = 1:size(w, 1)
        i = R(k).t >= w(j, 1) & R(k).t < w(j, 2);
        a = mean(R(k).d(i, :));
        fprintf('%-24s %4.2f-%4.2f s %6.2f kW %5.2f kvar %6.1f V %6.1f A %6.1f A %6.2f Hz\n', modes{k}, w(j, :), ...
            a(1)/1e3, a(2)/1e3, a(3), a(4), a(5), a(8));
    end
end

%% Plot
fig = figure('Name', 'Inverter test', 'Position', [100 50 1100 800]);
try theme(fig, 'light'); catch, end
tl = tiledlayout(3, 2, 'TileSpacing', 'compact');
title(tl, 'Grid-tied inverter with dq current control');
for k = 1:2
    t = R(k).t; d = R(k).d;
    nexttile(k); plot(t, d(:, 1)/1e3, t, d(:, 2)/1e3); grid on; ylabel('[kW], [kvar]');
    legend('P', 'Q', 'Location', 'best'); title(modes{k});
    nexttile(k + 2); plot(t, d(:, 3)); grid on; ylabel('V_{dc} [V]'); yline(Vdc_ref, 'k--');
    nexttile(k + 4); plot(t, d(:, 4), t, d(:, 6), '--', t, d(:, 5), t, d(:, 7), '--'); grid on;
    ylabel('[A]'); xlabel('Time [s]'); legend('i_d', 'i_d^*', 'i_q', 'i_q^*', 'Location', 'best');
end
if ~exist(fullfile(here, '..', 'images'), 'dir'), mkdir(fullfile(here, '..', 'images')); end
exportgraphics(fig, fullfile(here, '..', 'images', 'inverter_test_results.png'), 'Resolution', 110);
