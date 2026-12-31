%% inv_params.m - three-phase grid-tied inverter with dq current control (SPS)
% Runs when inv_test.slx opens. In the combined model, system_params.m runs this
% file and then replaces the grid, DC bus and rating values with the shared ones.
%
% The controller gains are computed from the circuit values below, so changing
% a circuit value retunes the loops automatically.

%% Operating mode
% 1: the inverter holds the DC bus voltage. Whatever power the sources put on the bus
%    goes to the grid, and if the bus draws power it comes from the grid (bidirectional).
% 2: the inverter follows the P*, Q* set points (someone else must hold the DC bus).
inv_mode = 1;

%% Grid
Vg_LL  = 400;                       % [V rms, line to line]
f_g    = 50;                        % [Hz]
Vg_pk  = Vg_LL*sqrt(2/3);           % phase peak voltage [V]
R_g    = 0.01;                      % grid resistance [ohm]
L_g    = 0.1e-3;                    % grid inductance [H]

%% Inverter
P_nom  = 10e3;                      % rated power [W]
Vdc_nom = 750;                      % nominal DC bus voltage [V] (700 V in the combined model)
f_sw   = 5e3;                       % switching frequency [Hz]
L_f    = 5e-3;                      % filter inductance per phase [H]
R_f    = 0.05;                      % filter resistance [ohm]
C_dc   = 2e-3;                      % DC bus capacitor [F]
I_max  = 1.2*P_nom/(1.5*Vg_pk);     % current limit, peak [A] (120 % of rated current)

%% Sampling
Ts = 1e-6;                          % power circuit (powergui Discrete) [s]
Tc = 1/f_sw;                        % controller sample time = one carrier period [s]

%% Controller gains (computed from the values above)
% Current loop: plant 1/(L s + R). The PI zero cancels the plant pole (Ki/Kp = R/L)
% and sets the closed-loop bandwidth to fc_i. With one sample of delay, fc_i <= f_sw/10.
fc_i = f_sw/10;  wc_i = 2*pi*fc_i;
Kp_i = L_f*wc_i;                    % [V/A]
Ki_i = R_f*wc_i;                    % [V/(A s)]

% SRF PLL: drives vq to zero. Bandwidth ~20 Hz, damping 0.707 (normalised to vq/Vg_pk)
fc_pll = 20;  wn = 2*pi*fc_pll;
Kp_pll = 2*0.707*wn;                % [rad/s]
Ki_pll = wn^2;                      % [rad/s^2]

% Vdc loop (mode 1): stored energy W = C/2*Vdc^2, plant 1/s, P* = PI(W* - W).
% At least ten times slower than the current loop.
fc_v = 20;  wc_v = 2*pi*fc_v;       % [Hz]
Kp_v = wc_v;                        % [W/J]
Ki_v = wc_v^2/4;                    % PI zero at wc_v/4

%% References and test profile
% Mode 2: P*, Q* time profile [W], [var]
t_PQ = [0   0.10  0.20  0.30  0.40];
P_PQ = [0   P_nom P_nom -P_nom/2 -P_nom/2];   % negative = from the grid to the DC side
Q_PQ = [0   0     P_nom/2  P_nom/2  0];
% Mode 1: Vdc reference and the power entering the DC side (test source in place of the real bus)
Vdc_ref = Vdc_nom;
t_Pdc = [0   0.10  0.20  0.30  0.40];
P_dc  = [0   P_nom P_nom -P_nom/2 -P_nom/2];  % power into the DC bus [W] (negative = the DC side draws power)
Q_ref = 0;                                    % reactive power in mode 1 [var]
R_bus = 0.1;                                  % mode 2 test bus: Vdc_nom behind R_bus [ohm]
t_en  = 0.02;                                 % control start time, after the PLL has locked [s]
Tstop = 0.5;
