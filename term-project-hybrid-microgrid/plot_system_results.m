function plot_system_results(L, here, P_grid_ref, Vdc, f_g)
%PLOT_SYSTEM_RESULTS  Tables and figures from the logged signals of hybrid_system.slx.
% Signals are logged at different rates, so each one keeps its own time vector.

S = struct();
for n = {'P_pv_panel','P_wind_bus','P_pv_f','P_wind_f','bat','inv','Vabc','Iabc','w','v','Pm'}
    y = L.get(n{1}).Values; x = double(squeeze(y.Data));
    if size(x,1) ~= numel(y.Time), x = x.'; end
    S.(n{1}) = struct('t', y.Time, 'x', x);
end
avg = @(n, c, w) mean(S.(n).x(S.(n).t >= w(1) & S.(n).t < w(2), c));

%% Power balance in two steady windows
% Bus-side powers use the 20 ms filtered signals: sampling the raw V*i product at a rate
% locked to the PWM would pick the same point of the ripple every time and bias the mean.
W = [0.2 0.3; 2.5 2.7];
rows = {
  'Wind speed [m/s]',                 'v',          1, '%.1f';
  'PV panel power [W]',               'P_pv_panel', 1, '%.0f';
  'PV power to the bus [W]',          'P_pv_f',     1, '%.0f';
  'Turbine mechanical power [W]',     'Pm',         1, '%.0f';
  'Wind power to the bus [W]',        'P_wind_f',   1, '%.0f';
  'Battery power (+ discharge) [W]',  'bat',        1, '%.0f';
  'Grid active power [W]',            'inv',        1, '%.0f';
  'Grid reactive power [var]',        'inv',        2, '%.1f';
  'DC bus voltage [V]',               'inv',        3, '%.1f'};
fprintf('\n%-34s %14s %14s\n', '', sprintf('%.1f-%.1f s', W(1,:)), sprintf('%.1f-%.1f s', W(2,:)));
for r = 1:size(rows,1)
    fprintf('%-34s %14s %14s\n', rows{r,1}, sprintf(rows{r,4}, avg(rows{r,2}, rows{r,3}, W(1,:))), ...
        sprintf(rows{r,4}, avg(rows{r,2}, rows{r,3}, W(2,:))));
end
k = S.inv.t > 0.1;
fprintf('\nDC bus after 0.1 s: %.1f to %.1f V\n', min(S.inv.x(k,3)), max(S.inv.x(k,3)));
fprintf('SOC: %.3f to %.3f %%\n', min(S.bat.x(:,4)), max(S.bat.x(:,4)));

%% Grid current distortion (harmonic THD, 5 cycles, up to the 50th harmonic)
fprintf('\n%-12s %10s %10s\n', 'window', 'I1 [A pk]', 'THD [%]');
for t0 = [0.2 1.1 2.1 2.85]
    [I1, thd] = local_thd(S.Iabc.t, S.Iabc.x(:,1), t0, 5/f_g, f_g, 50);
    fprintf('%4.2f-%4.2f s %10.2f %10.2f\n', t0, t0 + 0.1, I1, thd);
end

%% Figures
img = fullfile(here, 'images'); if ~exist(img, 'dir'), mkdir(img); end

f = local_fig([100 50 1000 760]);
tl = tiledlayout(3,1,'TileSpacing','compact'); title(tl, 'Combined system: powers, DC bus voltage and SOC');
nexttile; plot(S.P_pv_f.t, S.P_pv_f.x/1e3, S.P_wind_f.t, S.P_wind_f.x/1e3, ...
    S.bat.t, S.bat.x(:,1)/1e3, S.inv.t, S.inv.x(:,1)/1e3, 'LineWidth', 1); grid on;
yline(P_grid_ref/1e3, 'k--'); ylabel('Power [kW]');
legend('PV', 'Wind', 'Battery (+ discharge)', 'Grid', 'Location', 'southwest');
nexttile; plot(S.inv.t, S.inv.x(:,3)); grid on; ylabel('V_{dc} [V]'); ylim([675 715]); yline(Vdc, 'k--');
nexttile; plot(S.bat.t, S.bat.x(:,4)); grid on; ylabel('SOC [%]'); xlabel('Time [s]');
exportgraphics(f, fullfile(img, 'system_results.png'), 'Resolution', 120); close(f);

f = local_fig([100 50 1000 760]);
tl = tiledlayout(3,1,'TileSpacing','compact'); title(tl, 'Wind turbine');
nexttile; plot(S.v.t, S.v.x); grid on; ylabel('v [m/s]'); yline([11 15], 'k:');
nexttile; plot(S.w.t, S.w.x(:,1), '--', S.w.t, S.w.x(:,2)); grid on; ylabel('\omega [rad/s]');
legend('\omega^*', '\omega_{rotor}', 'Location', 'northwest');
nexttile; plot(S.Pm.t, S.Pm.x/1e3, S.P_wind_f.t, S.P_wind_f.x/1e3); grid on; ylabel('[kW]'); xlabel('Time [s]');
legend('Mechanical power', 'Power to the bus', 'Location', 'northwest');
exportgraphics(f, fullfile(img, 'wind_results.png'), 'Resolution', 120); close(f);

f = local_fig([100 50 1000 760]);
x = S.inv.x; t = S.inv.t;
tl = tiledlayout(4,1,'TileSpacing','compact'); title(tl, 'Inverter dq quantities');
nexttile; plot(t, x(:,4), t, x(:,6), '--'); grid on; ylabel('[A]'); legend('i_d', 'i_d^*', 'Location', 'southwest');
nexttile; plot(t, x(:,5), t, x(:,7), '--'); grid on; ylabel('[A]'); legend('i_q', 'i_q^*', 'Location', 'southwest');
nexttile; plot(t, x(:,1)/1e3, t, x(:,2)/1e3); grid on; ylabel('[kW], [kvar]'); legend('P', 'Q', 'Location', 'southwest');
nexttile; plot(t, x(:,8)); grid on; ylabel('PLL f [Hz]'); xlabel('Time [s]');
exportgraphics(f, fullfile(img, 'inverter_dq.png'), 'Resolution', 120); close(f);

f = local_fig([100 50 1000 560]);
k = S.Vabc.t >= 2.96; tm = (S.Vabc.t(k) - 2.96)*1e3;
tl = tiledlayout(2,1,'TileSpacing','compact'); title(tl, 'Grid phase voltages and currents, 2.96-3.00 s');
nexttile; plot(tm, S.Vabc.x(k,:)); grid on; ylabel('V [V]');
nexttile; plot(tm, S.Iabc.x(k,:)); grid on; ylabel('I [A]'); xlabel('Time [ms]');
exportgraphics(f, fullfile(img, 'grid_voltage_current.png'), 'Resolution', 120); close(f);

f = local_fig([100 50 1000 700]);
x = S.bat.x; t = S.bat.t;
tl = tiledlayout(3,1,'TileSpacing','compact'); title(tl, 'Battery');
nexttile; plot(t, x(:,1)/1e3); grid on; ylabel('P_{bat} [kW]');
nexttile; plot(t, x(:,3), t, x(:,6), '--'); grid on; ylabel('[A]'); legend('i_{bat}', 'i_{ref}', 'Location', 'southwest');
nexttile; plot(t, x(:,4)); grid on; ylabel('SOC [%]'); xlabel('Time [s]');
exportgraphics(f, fullfile(img, 'battery_results.png'), 'Resolution', 120); close(f);
end

function [I1, thd] = local_thd(t, x, t0, T, f0, nh)
k = t >= t0 & t < t0 + T; xs = x(k); N = numel(xs);
X = abs(fft(xs - mean(xs)))/N*2; df = 1/T;
h = round((1:nh)*f0/df) + 1;
I1 = X(h(1)); thd = 100*sqrt(sum(X(h(2:end)).^2))/I1;
end

function f = local_fig(pos)
f = figure('Position', pos, 'Color', 'w', 'Visible', 'off');
try theme(f, 'light'); catch, end
end
