# Term Project: Grid-Connected Hybrid Microgrid

This is the group term project of ELM-4040. It models a small hybrid power
plant in Simulink with Specialized Power Systems: a 4.3 kW PV array, a 5 kW
wind turbine and a 10 kWh lithium-ion battery share a common 700 V DC bus,
and a 10 kVA three-phase inverter connects that bus to a 400 V, 50 Hz grid.
Every converter is switched (no average models), so the waveforms include
real PWM ripple and the simulation runs at a 2 µs fixed step.

The plant is asked to deliver a steady 5 kW to the grid. The sources run at
their maximum power points, the battery covers whatever is missing or stores
whatever is left over, and the inverter keeps the DC bus at 700 V. Over a 3 s
scenario in which irradiance drops and recovers while wind speed sweeps from
5 to 16 m/s, the grid power stays within a few percent of the set point.

![Top level of the combined model](images/model_top.png)

## Running the model

The models are saved in **R2025a** and need Simscape Electrical (Specialized
Power Systems). Opening `hybrid_system.slx` runs `system_params.m`
automatically, which in turn loads `params.m` and `inverter/inv_params.m`, so
no manual setup is needed. To reproduce the tables and figures on this page:

```matlab
run_system                 % combined model, about 7 minutes for 3 s of simulated time
inverter/run_inv_test      % standalone inverter test in both control modes
daily_soc/daily_soc        % 72 hour energy balance, runs in a second
```

`run_system.m` turns on signal logging from the script, so the saved model
stays as it is, and then calls `plot_system_results.m` to print the power
balance and THD tables and save the figures into `images/`.

## System overview

| Part | Rating | Converter | Control |
|------|--------|-----------|---------|
| PV array | 4.27 kW (7 × 2 SPR-305E modules) | Boost, 7 mH, 10 kHz | P&O MPPT acting directly on the duty cycle |
| Wind turbine | 5 kW electrical | PMSG, diode rectifier and boost, 5 mH, 10 kHz | Rotor speed PI tracking the optimum tip speed ratio, pitch above rated wind |
| Battery | 400 V, 25 Ah, 5 kW | Bidirectional half bridge, 3 mH, 10 kHz | Current PI with duty feedforward, BMS limits |
| Inverter | 10 kVA | Two-level IGBT bridge, 5 mH L filter, 5 kHz | DC bus voltage loop, dq current control, SRF PLL |

The PV and wind converters start at 0.05 s and the inverter at 0.02 s, once
its PLL has locked. Delaying the sources this way avoids a large inrush into
the bus capacitor at the start of the simulation and is closer to how a real
plant is brought online.

### PV

Fourteen SunPower SPR-305E modules are arranged as two strings of seven,
giving a maximum power point near 383 V and 11.2 A at 1000 W/m². A boost
converter lifts this to the 700 V bus with a duty cycle around 0.45. The MPPT
is a perturb and observe routine adapted from the course template: every
step it compares the change in power with the change in current and moves the
duty cycle by 0.001 in the direction that increases power, with the duty cycle
clamped between 0.4 and 0.6. Working on the duty cycle directly, without an
inner voltage loop, kept the controller simple and proved stable at both
irradiance levels in the scenario.

![PV subsystem](images/model_pv.png)

### Wind turbine

The turbine has a rotor radius of 2.115 m and drives a 10 pole pair permanent
magnet synchronous generator. A diode bridge rectifies the generator output
and a boost converter feeds the bus. Below rated wind the speed controller sets
the rotor speed reference from the optimum tip speed ratio, and a PI loop
adjusts the boost duty cycle so that the generator torque brings the rotor to
that speed. Above rated wind a pitch table limits the captured power to about
5.5 kW mechanical, sized for 5 kW electrical at an assumed overall efficiency
of 91 %, and at 15 m/s the turbine is braked to a stop.

![Wind turbine subsystem](images/model_wind.png)

### Battery and energy management

The battery is the Specialized Power Systems lithium-ion model, connected to
the bus through a bidirectional half bridge. Its current loop combines the
steady-state duty cycle `D_ff = 1 - V_bat/V_bus` with a PI correction, so the
controller only has to remove small errors instead of finding the operating
point from scratch.

The energy management rule is a single line. The battery power reference is

    P_bat* = P_grid_ref - (P_pv + P_wind)

where the source powers are low-pass filtered with a 20 ms time constant. A
positive reference discharges the battery and a negative one charges it. A
small BMS function then limits the request to ±5 kW and ±20 A and blocks
discharging below 20 % SOC or charging above 90 % SOC.

![Battery subsystem](images/model_battery.png)

### Inverter

The inverter holds the DC bus at 700 V. An outer loop works on the energy
stored in the bus capacitor, `W = C·Vdc²/2`, which makes the plant a pure
integrator and lets the gains be chosen directly for a 20 Hz bandwidth. Its
output is the active power reference, which becomes the d axis current
reference. The inner dq current loops run at a 500 Hz bandwidth with
`Kp = L·ωc` and `Ki = R·ωc`, so the PI zero cancels the filter pole. A
synchronous reference frame PLL supplies the grid angle, and the angle used for
the inverse transformation is advanced by 1.5 sample periods to make up for the
computation and PWM delay.

![dq current controller](images/model_controller.png)

The controller can also run in a second mode where it follows external P and
Q set points while something else holds the bus. Both modes are exercised in
the standalone test model `inverter/inv_test.slx`, which replaces the rest of
the plant with an ideal DC source.

![Standalone inverter test](images/inverter_test_results.png)

## Results

The scenario lasts 3 s. Irradiance is 1000 W/m² at first, falls to 200 W/m²
between 0.4 and 0.9 s, stays there until 1.3 s and returns to 1000 W/m² by
1.8 s. Wind speed starts at 5 m/s, rises through rated speed (11 m/s) at about
1.65 s and passes 15 m/s at 2.75 s, where the brake stops the turbine.

![Powers, DC bus voltage and SOC](images/system_results.png)

The table below averages two steady windows, one with strong sun and weak wind
and one with both sources near their ratings.

| Quantity | 0.2 to 0.3 s | 2.5 to 2.7 s |
|----------|-------------:|-------------:|
| Wind speed [m/s] | 5.0 | 14.4 |
| PV panel power [W] | 4126 | 4232 |
| Turbine mechanical power [W] | 516 | 5504 |
| Wind power delivered to the bus [W] | 480 | 5176 |
| Battery power, positive when discharging [W] | 394 | -4409 |
| Grid active power [W] | 4906 | 4895 |
| Grid reactive power [var] | 12.7 | 4.2 |
| DC bus voltage [V] | 699.9 | 699.9 |

In the first window the sources together supply about 4.6 kW, so the battery
discharges a little to make up the difference. In the second window they
supply over 9.4 kW, and the battery absorbs 4.4 kW while the grid still
receives about 4.9 kW. The small gap to the 5 kW reference is the converter
and filter loss, since the EMS works with the source powers measured on the
bus side and the inverter loss is not fed back. After the start-up transient
the DC bus stays between 685 and 705 V. The largest dip comes at 2.75 s, when
the turbine brakes and its 5 kW disappears from the bus within a few tens of
milliseconds, and the battery takes over its share.

![Wind turbine signals](images/wind_results.png)

The rotor follows its speed reference closely below rated wind. Above rated
wind the reference saturates at 42 rad/s and the pitch table holds the
mechanical power at about 5.5 kW until the brake is applied.

![Inverter dq quantities](images/inverter_dq.png)
![Battery signals](images/battery_results.png)

### Grid current quality

The harmonic distortion of the phase A grid current, computed over five
fundamental cycles up to the 50th harmonic, stays well below the usual 5 %
limit.

| Window | Fundamental [A peak] | THD [%] |
|--------|---------------------:|--------:|
| 0.20 to 0.30 s | 10.08 | 1.40 |
| 1.10 to 1.20 s | 10.51 | 1.19 |
| 2.10 to 2.20 s | 10.11 | 1.53 |
| 2.85 to 2.95 s | 10.12 | 1.50 |

In an earlier version the THD was 13.6 %. The PWM carrier had a 90° phase
offset relative to the controller sampling instants, so the current was sampled
in the middle of its ripple instead of at the carrier peak. The sampled current
then carried a ripple component that aliased to 100 Hz and was fed back into
the current loop. Setting the carrier phase to 0° synchronises sampling with
the carrier peaks, where the ripple crosses its average value, and removed the
problem.

![Grid voltages and currents](images/grid_voltage_current.png)

## 24 hour state of charge

A switched simulation of a whole day would take far too long, so
`daily_soc/daily_soc.m` runs a simple energy balance with a one minute step,
using the source powers measured on the switched models (4.22 kW PV at
1000 W/m², 0.80 kW at 200 W/m², 5.17 kW wind at rated speed). The sun rises at
06:00 and sets at 18:00, and the wind is stronger at night.

Instead of a fixed 5 kW, the grid set point here is planned a day ahead. It
equals the forecast average generation plus a correction term that pulls the
battery back towards its initial SOC, and the plan offset is found with
`fzero` so that the battery ends each day exactly where it started. With
95 % efficiency in each direction this offset is -684 W. Over three days the
SOC moves between 52.7 % and 74.5 % and returns to 60.0 % at the end of every
day, which shows that the battery size and the EMS can sustain the plant
indefinitely under this weather pattern.

![Daily SOC](images/daily_soc.png)

## Assumptions and limitations

The grid is modelled as a stiff three-phase source behind a small RL
impedance, and no local loads are connected at the point of common coupling.
Irradiance and wind speed follow prescribed profiles that are compressed into
3 s, which is much faster than real weather but useful for testing the
controllers. Cell temperature is fixed at 25 °C, and the battery model does
not include thermal effects or ageing. The 3 s run covers only a tiny change
in SOC (about 0.01 %), which is why the daily behaviour is checked separately
with the average model.

## Files

| File | Description |
|------|-------------|
| `hybrid_system.slx` | Combined model with PV, wind, battery, inverter and grid |
| `system_params.m` | Loads every parameter of the combined model, runs automatically when it opens |
| `params.m` | Shared values, PV and battery parameters |
| `run_system.m`, `plot_system_results.m` | Simulate the combined model and produce the tables and figures |
| `inverter/inv_test.slx`, `inv_params.m`, `run_inv_test.m` | Standalone inverter test in both control modes |
| `daily_soc/daily_soc.m`, `daily_soc.csv` | 72 hour energy balance and its results at 15 minute resolution |

The PV and wind subsystems were first developed as separate test models in
R2025b. They are not included here because the same subsystems are part of
`hybrid_system.slx`, which opens in R2025a.

## Team

Aysel Zeynep Kavaklı, Cevdet Umut Kılıç, Muhammed Said Çelik and
Samet Erhan Sarı. The inverter and its control were my part of the project.
