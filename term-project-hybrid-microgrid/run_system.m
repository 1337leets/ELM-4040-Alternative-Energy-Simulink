%% run_system.m - runs the combined model, prints the result tables and saves the figures
% The 3 s scenario takes a few minutes (2 us fixed step, 1.5 million steps).

here = fileparts(mfilename('fullpath'));
cd(here);
m = 'hybrid_system';
load_system(m);
system_params;

%% Signals to log (set here so the saved model stays untouched)
sig = {
  'PV',                         1, 'P_pv_panel';
  'Wind turbine',               1, 'P_wind_bus';
  'filter P_pv',                1, 'P_pv_f';
  'filter P_wind',              1, 'P_wind_f';
  'Battery',                    1, 'bat';        % [P_bat V_bat i_bat SOC V_bus i_ref D]
  'Inverter',                   1, 'inv';        % [P Q Vdc id iq id* iq* f]
  'Inverter/V-I meas',          1, 'Vabc';
  'Inverter/V-I meas',          2, 'Iabc';
  'Wind turbine/Mux w',         1, 'w';          % [w_ref w_rotor]
  'Wind turbine/wind_profile',  1, 'v';
  'Wind turbine/Gain',          1, 'Pm'};
for k = 1:size(sig,1)
    ph = get_param([m '/' sig{k,1}], 'PortHandles');
    set_param(ph.Outport(sig{k,2}), 'DataLogging','on', 'DataLoggingNameMode','Custom', ...
        'DataLoggingName', sig{k,3}, 'DataLoggingDecimateData','on', 'DataLoggingDecimation','5');
end

tic; out = sim(m); fprintf('Simulated %.1f s in %.0f s\n', Tstop, toc);
plot_system_results(out.logsout, here, P_grid_ref(1), Vdc, f_g);
