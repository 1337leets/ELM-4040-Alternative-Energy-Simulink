%% daily_soc.m - 24 hour energy balance (no switching, 1 minute step)
% Purpose: show whether the battery returns to its initial SOC at the end of each day.
% The power values were measured on the switching models:
%   PV  : 4.22 kW to the bus at 1000 W/m2, 0.80 kW at 200 W/m2 (PV test model, 100 kohm snubber)
%   Wind: 5.17 kW to the bus at rated wind (11-15 m/s), 0.48 kW at 5 m/s (wind test model)
clear; close all;

%% System
E_bat  = 10e3;        % battery capacity [Wh]
P_bmax = 5e3;         % battery power limit [W]
SOC0   = 60;          % initial SOC [%]
SOCmin = 20; SOCmax = 90;
eta    = 0.95;        % efficiency in each direction (round trip ~90 %)
S_inv  = 10e3;        % inverter limit [VA]

dt   = 60;                        % [s]
days = 3;                         % three days, to check that later days repeat
t  = (0:dt:days*86400-dt)';       % [s]
th = mod(t/3600,24);              % hour of the day

%% Irradiance: sunrise 06:00, sunset 18:00, 1000 W/m2 at noon
G = 1000*max(0, sin(pi*(th-6)/12)).^1.2;
P_pv = interp1([0 200 1000], [0 800 4220], G);              % power delivered to the bus [W]

%% Wind speed: stronger at night, with small fluctuations
v = 7 + 2*cos(2*pi*(th-3)/24) + 0.8*sin(2*pi*th/1.7) + 0.5*sin(2*pi*th/0.45);
P_w = zeros(size(v));
k = v>=3 & v<11;   P_w(k) = 5170*((v(k).^3-27)/(11^3-27));  % cubic law
k = v>=11 & v<=15; P_w(k) = 5170;                           % limited by pitch control
P_src = P_pv + P_w;

%% EMS: day-ahead planning
% Grid power: P_ref = P_avg + dP + K_soc*(SOC - SOC0)
%   P_avg : average daily generation (from the weather forecast)
%   K_soc : pulls the battery back as SOC drifts away from its initial value
%   dP    : plan correction (losses plus the daily mean of the K_soc term). It is found with fzero
%           by repeating a one-day simulation until SOC = SOC0 at the end of the day.
P_avg = mean(P_src(first_day(t)));
K_soc = 200;                      % [W / %SOC]
par = struct('E',E_bat,'Pb',P_bmax,'S0',SOC0,'Smin',SOCmin,'Smax',SOCmax,'eta',eta,'S',S_inv,'dt',dt,'K',K_soc);
i1 = first_day(t);
dP = fzero(@(d) day_sim(P_src(i1), P_avg+d, par) - SOC0, 0);
fprintf('Planned grid power: average %.0f W, plan correction dP = %.0f W\n', P_avg, dP);
[~, SOC, P_bat, P_g] = day_sim(P_src, P_avg+dP, par);

%% Results
i24 = find(t >= 86400-dt, 1); i48 = find(t >= 2*86400-dt, 1); i72 = numel(t);
kWh = @(p,a,b) sum(p(a:b))*dt/3600/1000;
fprintf('Daily energy (day 1): PV %.1f kWh, wind %.1f kWh, grid %.1f kWh\n', ...
        kWh(P_pv,1,i24), kWh(P_w,1,i24), kWh(P_g,1,i24));
fprintf('Battery: discharged %.1f kWh, charged %.1f kWh\n', kWh(max(P_bat,0),1,i24), -kWh(min(P_bat,0),1,i24));
fprintf('SOC: start %.1f %%, after 24 h %.1f %%, 48 h %.1f %%, 72 h %.1f %%, min %.1f %%, max %.1f %%\n', ...
        SOC0, SOC(i24), SOC(i48), SOC(i72), min(SOC), max(SOC));
fprintf('Grid power: %.2f to %.2f kW (inverter limit %.0f kW)\n', min(P_g)/1e3, max(P_g)/1e3, S_inv/1e3);

%% Plot
f = figure('Position',[100 100 900 650],'Color','w');
try theme(f,'light'); catch, end
x = t/3600;
subplot(3,1,1); plot(x,P_pv/1e3,x,P_w/1e3,'LineWidth',1.2); grid on;
ylabel('kW'); legend('PV','Wind','Location','best'); title('Sources (power delivered to the bus)');
subplot(3,1,2); plot(x,P_bat/1e3,x,P_g/1e3,'LineWidth',1.2); grid on; yline(0,'k:');
ylabel('kW'); legend('Battery (+ discharge, - charge)','Grid','Location','best'); title('Battery and grid');
subplot(3,1,3); plot(x,SOC,'LineWidth',1.5); grid on; hold on;
yline(SOC0,'k--','Initial'); yline([SOCmin SOCmax],'r:'); xline([24 48],'k:');
ylabel('SOC (%)'); xlabel('Time (h)'); title('Battery state of charge'); xlim([0 days*24]); xticks(0:6:days*24);
here = fileparts(mfilename('fullpath'));
exportgraphics(f, fullfile(here,'..','images','daily_soc.png'), 'Resolution', 130);
k15 = unique([1:15:numel(t), i24, i48, i72]);   % 15 minute samples plus the end of each day
writetable(table(round(t(k15)/3600,2),round(P_pv(k15)),round(P_w(k15)),round(P_bat(k15)),round(P_g(k15)),round(SOC(k15),2), ...
    'VariableNames',{'hour','P_pv_W','P_wind_W','P_bat_W','P_grid_W','SOC_percent'}), fullfile(here,'daily_soc.csv'));

%% Local functions
function k = first_day(t), k = t < 86400; end

function [s_end, SOC, P_bat, P_g] = day_sim(P_src, P_plan, p)
s = p.S0; N = numel(P_src); SOC = zeros(N,1); P_bat = SOC; P_g = SOC;
for n = 1:N
    pb = P_plan + p.K*(s - p.S0) - P_src(n);     % > 0 discharge, < 0 charge
    pb = min(max(pb,-p.Pb),p.Pb);
    if s <= p.Smin && pb > 0, pb = 0; end
    if s >= p.Smax && pb < 0, pb = 0; end
    if pb > 0, dE = -pb/p.eta; else, dE = -pb*p.eta; end
    s = s + 100*dE*p.dt/3600/p.E;
    SOC(n) = s; P_bat(n) = pb; P_g(n) = min(P_src(n)+pb, p.S);
end
s_end = s;
end
