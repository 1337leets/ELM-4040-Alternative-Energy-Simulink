%% params.m - shared parameters of the hybrid microgrid project
% Every model takes its values from this file instead of hard-coding numbers.
% system_params.m runs this file first and then adds the inverter values.

%% ===== Common =====
f_grid   = 50;          % grid frequency [Hz]
V_LL     = 400;         % grid line-to-line voltage (rms) [V]
Vdc      = 700;         % DC bus voltage [V]
S_inv    = 10e3;        % inverter rating [VA]

% Power sharing: PV ~4.3 kW + wind 5 kW = ~9.3 kW, below the 10 kVA inverter rating
P_wind_nom = 5e3;       % rated electrical power of the wind turbine [W]
P_bat_nom  = 5e3;       % maximum battery charge/discharge power [W]
E_bat_nom  = 10e3;      % battery capacity [Wh]
Ts_power = 2e-6;        % powergui (Discrete) sample time [s]
Ts_ctrl  = 100e-6;      % controller sample time [s]
t_en_src = 0.05;        % start time of the PV and wind boost converters [s] (inverter starts at 0.02 s, battery at 0.05 s)

%% ===== PV =====
% Module: SunPower SPR-305E-WHT-D (from the PV Array block library)
%   Voc = 64.2 V, Isc = 5.96 A, Vmp = 54.7 V, Imp = 5.58 A (1000 W/m2, 25 C)
Nser_pv  = 7;           % modules in series per string
Npar_pv  = 2;           % parallel strings
% Array (1000 W/m2, 25 C): Vmpp = 7*54.7 = 382.9 V, Impp = 2*5.58 = 11.2 A
%                          Pmpp ~ 4.27 kW (14 modules), Voc = 449.4 V
Vmpp_pv  = Nser_pv*54.7;
Voc_pv   = Nser_pv*64.2;

fsw_pv   = 10e3;        % boost switching frequency [Hz]
L_pv     = 7e-3;        % boost inductor [H] (current ripple ~2.5 A, ~22 %)
C_pv     = 33e-6;       % capacitor at the panel terminals [F] (voltage ripple < 1 %)
Rs_pv    = 1e5;         % diode snubber resistance [ohm] (purely resistive, same as in the wind model)
Cs_pv    = inf;         % diode snubber capacitance [F] (inf = no capacitor; 10 nF wasted ~50 W at 200 W/m2)
D_mpp    = 1 - Vmpp_pv/Vdc;   % duty cycle at the MPP (~0.45)

% Voltage-reference P&O with a PI loop (kept for reference, not used in the final model)
Ts_mppt  = 5e-3;        % MPPT sample time [s]
Vstep_pv = 2;           % P&O step [V]
Vmin_pv  = 300;         % lower limit of Vref [V]
Vmax_pv  = 440;         % upper limit of Vref [V]
Kp_pv    = 0.0005;      % voltage PI proportional gain (tuned on an earlier 51 kW array, not retested at 4.3 kW)
Ki_pv    = 0.5;         % voltage PI integral gain
D_min_pv = 0.05;        % lower limit of the PI output (D)
D_max_pv = 0.9;         % upper limit of the PI output (D)

% --- MPPT used in the model: hill climbing directly on D (course W8 template, no PI) ---
% Test (Npar = 2, L = 7 mH, C = 33 uF, 100 kohm snubber):
%   panel 4.23 kW -> bus 4.22 kW at 1000 W/m2, panel 0.81 kW -> bus 0.80 kW at 200 W/m2
Dstep_pv = 0.001;       % change of D at each step
D_lo_pv  = 0.4;         % lower saturation limit (below D = 0.36, Vpv would exceed Voc and no current flows)
D_hi_pv  = 0.6;         % upper saturation limit (Vpv ~280 V)

% Irradiance profile [time (s), irradiance (W/m2)] for the From Workspace block
Ir_profile = [0 1000; 0.4 1000; 0.9 200; 1.3 200; 1.8 1000; 3 1000];   % 3 s scenario

%% ===== Wind =====
% The turbine, PMSG and boost values are set inside the "Wind turbine" subsystem
% (R = 2.115 m, 10 pole pairs, flux 0.58 Wb, J = 1 kg m2, L_boost = 5 mH, speed PI Kp = 0.02, Ki = 0.3).

%% ===== Battery =====
% SPS Battery block (Li-Ion) + bidirectional DC-DC converter (half bridge, buck/boost) + current control.
% The battery reaches the 700 V bus through the DC-DC converter. The inverter holds the bus voltage
% (inv_mode = 1), so the battery only delivers or absorbs the power it is asked for (P*).
V_bat_nom  = 400;                 % nominal battery voltage [V] (~108 Li-Ion cells in series)
Q_bat      = E_bat_nom/V_bat_nom; % capacity [Ah] (10 kWh / 400 V = 25 Ah)
SOC0_bat   = 60;                  % initial state of charge [%]
SOC_min_bat = 20;                 % no discharge below this [%]
SOC_max_bat = 90;                 % no charge above this [%]
P_bat_max  = P_bat_nom;           % maximum charge/discharge power [W]
I_bat_max  = 20;                  % current limit [A] (5 kW at an empty 300 V battery is ~17 A)

fsw_bat    = 10e3;                % DC-DC switching frequency [Hz]
L_bat      = 3e-3;                % DC-DC inductor [H] (ripple ~5.7 A peak to peak)
R_Lbat     = 0.02;                % inductor resistance [ohm]
% Current PI: plant i/D = Vdc/(L s), crossover fc_bat, PI zero at fc_bat/5
fc_bat     = 500;                 % [Hz]
Kp_bat     = 2*pi*fc_bat*L_bat/Vdc;
Ki_bat     = Kp_bat*2*pi*fc_bat/5;
t_en_bat   = 0.05;                % DC-DC start time [s] (after the inverter PLL has locked)

% Energy management (EMS): planned grid power P_grid_ref.
% The battery covers the difference: P_bat* = P_grid_ref - (P_pv + P_wind).
% With surplus generation the battery charges, with a shortfall it discharges (within the BMS limits).
t_grid_ref = [0    3];            % [s]
P_grid_ref = [5e3  5e3];          % [W]
tau_ems    = 20e-3;               % low-pass filter on the measured source powers [s]
