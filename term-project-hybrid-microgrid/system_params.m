%% system_params.m - all values of the combined model (hybrid_system.slx)
% 1) params.m              : shared values, PV and battery
% 2) inverter/inv_params.m : inverter and controller
% 3) The inverter values below are then aligned with the shared values,
%    and the quantities that depend on them are recomputed.

here = fileparts(mfilename('fullpath'));
run(fullfile(here, 'params.m'));
run(fullfile(here, 'inverter', 'inv_params.m'));

%% Inverter: shared values
inv_mode = 1;                  % the inverter holds the DC bus, the sources and the battery feed it
Vg_LL    = V_LL;               % 400 V
f_g      = f_grid;             % 50 Hz
P_nom    = S_inv;              % 10 kW
Vdc_nom  = Vdc;                % 700 V (the PV and wind boost converters are designed for 700 V)
Vdc_ref  = Vdc;
Vg_pk    = Vg_LL*sqrt(2/3);
I_max    = 1.2*P_nom/(1.5*Vg_pk);
Q_ref    = 0;
t_en     = 0.02;               % inverter control start time, after the PLL has locked [s]

%% Simulation
Ts    = Ts_power;              % single powergui: 2 us (same as the wind and PV models)
Tstop = 3;                     % wind scenario 0-3 s (brake at 15 m/s, 2.75 s)
