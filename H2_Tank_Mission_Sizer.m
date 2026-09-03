%% H2_Tank_Mission_Sizer.m
% Preliminary sizing tool for the AEE 468 hydrogen transport UAV.
%
% PURPOSE
% 1) Estimate propulsion H2 needed for:
%       - outbound mission
%       - return mission after payload delivery
%       - emergency/loiter reserve
%       - contingency reserve
% 2) Add the delivered H2 payload to obtain total H2 loaded at origin.
% 3) Size multiple 300-bar Type V tank banks using cylindrical tanks
%    with hemispherical end caps.
%
% IMPORTANT
% - This is a CONCEPTUAL sizing model, not a certified pressure-vessel
%   structural design.
% - H2 density at 300 bar depends on temperature and real-gas behavior.
%   Replace rhoH2 with the value your team adopts.
% - External tank diameter/length require a composite wall-thickness model.
%   Dimensions below are INTERNAL gas-volume dimensions.
% - The RFP does not define a specific emergency reserve, so reserve loiter
%   time and contingency fraction are user inputs.
%
% Tank arrangement recommendation:
%   Use even tank counts and place tanks in left/right and fore/aft matched
%   pairs about the aircraft CG. Payload and propulsion/reserve tanks are
%   sized as separate banks so delivery does not consume return-flight H2.

clear; clc;

%% USER INPUTS 

% Mission
payload_tonnes          = 15;       % delivered H2 payload [metric tonnes]
oneWayRange_nmi         = 3500;     % outbound and return distance [nmi]
cruiseSpeed_kts         = 250;      % RFP range: 200-300 kt TAS
loiterSpeed_kts         = 200;      % emergency loiter speed [kt]
LD_cruise               = 24;       % assumed cruise L/D
LD_loiter               = 20;       % assumed loiter L/D

% Aircraft mass
% Aircraft mass EXCLUDING all H2 and excluding H2 tanks.
% Replace this with your current structural/systems/propulsion estimate.
mAircraftDryNoTanks_kg  = 49000;    % [kg]

% Hydrogen properties
tankPressure_bar        = 300;      % nominal storage pressure
rhoH2                   = 20.5;     % assumed H2 density at ~300 bar [kg/m^3]
LHV_H2                  = 120e6;    % lower heating value [J/kg]

% Propulsion selection: "fuelcell" or "turbine"
propulsionType          = "fuelcell";

% Fuel-cell-electric efficiencies
eta_fuelCell            = 0.55;
eta_inverter            = 0.98;
eta_motor               = 0.96;
eta_propeller           = 0.85;

% Hydrogen-turbine/turboprop efficiencies
eta_turbineThermal      = 0.40;
eta_gearbox             = 0.98;
eta_propeller_turbine   = 0.85;

% Mission allowances / reserves
% This range-equivalent allowance approximates takeoff, climb, descent,
% maneuvering, and other non-cruise mission energy.
nonCruiseEnergyAllowance = 0.05;    % 5% additional equivalent mission range

% Emergency reserve. The RFP requires reserves but does not specify the
% exact reserve quantity, so define your team's requirement here.
reserveLoiter_min       = 60;       % emergency loiter reserve [min]
contingencyFraction     = 0.05;     % extra reserve as fraction of nominal burn

% Tank-system assumptions
% Gravimetric efficiency definition:
% etaTank = m_H2 / (m_H2 + m_tank)
% Replace with a defensible Type V value from your tank research.
etaTankGravimetric      = 0.10;

% Fraction of nominal stored H2 treated as usable.
% This can account for residual pressure / operational margin.
usableH2Fraction        = 0.95;

% Tank geometry
% Tank total-length / diameter ratio.
% AR = 1 gives a sphere. AR > 1 adds a cylindrical center section.
tankAspectRatio         = 4.0;

% PLACEHOLDER geometric limits. Replace with actual tank-bay constraints
% after the BWB / airframe layout is defined.
maxTankDiameter_m       = 3.5;
maxTankLength_m         = 12.0;

% Candidate tank counts. Even numbers preserve symmetric pairing.
payloadTankCandidates   = 8:2:50;
fuelTankCandidates      = 4:2:40;

% Numerical settings
nRangeSteps             = 3000;
fuelTolerance_kg        = 0.01;
maxIterations           = 200;

%% PROPULSION EFFICIENCY

switch lower(propulsionType)
    case "fuelcell"
        etaOverall = eta_fuelCell * eta_inverter * eta_motor * eta_propeller;
    case "turbine"
        etaOverall = eta_turbineThermal * eta_gearbox * eta_propeller_turbine;
    otherwise
        error('propulsionType must be "fuelcell" or "turbine".');
end

%% MISSION H2 SOLUTION 

payload_kg = payload_tonnes * 1000;

% Effective range models non-cruise energy as an equivalent range increase.
R_eff_nmi = oneWayRange_nmi * (1 + nonCruiseEnergyAllowance);

% Initial guess for propulsion + reserve H2
fuelGuess_kg = max(5000, 0.40 * payload_kg);

for iter = 1:maxIterations

    % Total H2 stored at origin = deliverable payload + propulsion/reserve H2
    totalH2_kg = payload_kg + fuelGuess_kg;

    % Preliminary tank-system mass estimate
    mTankSystem_kg = totalH2_kg * (1/etaTankGravimetric - 1);

    % Takeoff mass includes aircraft, tanks, payload H2, propulsion H2, reserve H2
    mTakeoff_kg = mAircraftDryNoTanks_kg + mTankSystem_kg + totalH2_kg;

    % Outbound burn with payload still onboard
    [burnOutbound_kg, mAfterOutbound_kg] = simulateRangeBurn( ...
        mTakeoff_kg, R_eff_nmi, cruiseSpeed_kts, LD_cruise, ...
        etaOverall, LHV_H2, nRangeSteps);

    % Payload is delivered at destination.
    mAfterDelivery_kg = mAfterOutbound_kg - payload_kg;

    % Return burn with payload removed
    [burnReturn_kg, mAfterReturn_kg] = simulateRangeBurn( ...
        mAfterDelivery_kg, R_eff_nmi, cruiseSpeed_kts, LD_cruise, ...
        etaOverall, LHV_H2, nRangeSteps);

    nominalMissionBurn_kg = burnOutbound_kg + burnReturn_kg;

    % Contingency reserve
    contingencyReserve_kg = contingencyFraction * nominalMissionBurn_kg;

    % Emergency loiter reserve, calculated at end-of-return aircraft mass.
    reserveLoiter_kg = simulateTimeBurn( ...
        mAfterReturn_kg, reserveLoiter_min, loiterSpeed_kts, LD_loiter, ...
        etaOverall, LHV_H2);

    fuelRequired_kg = nominalMissionBurn_kg + ...
                      contingencyReserve_kg + reserveLoiter_kg;

    if abs(fuelRequired_kg - fuelGuess_kg) < fuelTolerance_kg
        fuelGuess_kg = fuelRequired_kg;
        break
    end

    % Relaxed fixed-point update for numerical stability
    fuelGuess_kg = 0.5*fuelGuess_kg + 0.5*fuelRequired_kg;
end

if iter == maxIterations
    warning('Fuel solution reached maximum iterations before tolerance.');
end

fuelTotal_kg = fuelGuess_kg;
totalH2_kg   = payload_kg + fuelTotal_kg;
mTankSystem_kg = totalH2_kg * (1/etaTankGravimetric - 1);
mTakeoff_kg  = mAircraftDryNoTanks_kg + mTankSystem_kg + totalH2_kg;

% Recalculate final mission split using converged solution
[burnOutbound_kg, mAfterOutbound_kg] = simulateRangeBurn( ...
    mTakeoff_kg, R_eff_nmi, cruiseSpeed_kts, LD_cruise, ...
    etaOverall, LHV_H2, nRangeSteps);

mAfterDelivery_kg = mAfterOutbound_kg - payload_kg;

[burnReturn_kg, mAfterReturn_kg] = simulateRangeBurn( ...
    mAfterDelivery_kg, R_eff_nmi, cruiseSpeed_kts, LD_cruise, ...
    etaOverall, LHV_H2, nRangeSteps);

nominalMissionBurn_kg = burnOutbound_kg + burnReturn_kg;
contingencyReserve_kg = contingencyFraction * nominalMissionBurn_kg;

reserveLoiter_kg = simulateTimeBurn( ...
    mAfterReturn_kg, reserveLoiter_min, loiterSpeed_kts, LD_loiter, ...
    etaOverall, LHV_H2);

%% MULTIPLE-TANK SIZING

% Payload bank stores only the H2 that must be delivered.
payloadTankSet = autoSizeTankSet( ...
    payload_kg, rhoH2, usableH2Fraction, tankAspectRatio, ...
    maxTankDiameter_m, maxTankLength_m, payloadTankCandidates);

% Propulsion bank stores outbound + return + emergency/contingency reserve.
fuelTankSet = autoSizeTankSet( ...
    fuelTotal_kg, rhoH2, usableH2Fraction, tankAspectRatio, ...
    maxTankDiameter_m, maxTankLength_m, fuelTankCandidates);

% Overall nominal internal volume required
payloadInternalVolume_m3 = payload_kg / (rhoH2 * usableH2Fraction);
fuelInternalVolume_m3    = fuelTotal_kg / (rhoH2 * usableH2Fraction);
totalInternalVolume_m3   = payloadInternalVolume_m3 + fuelInternalVolume_m3;

%% OUTPUT 

fprintf(' AEE 468 H2 UAV - PRELIMINARY MISSION / TANK SIZING\n');
fprintf('============================================================\n');

fprintf('\nMISSION / PROPULSION\n');
fprintf('Propulsion type:                  %s\n', propulsionType);
fprintf('Overall H2-to-thrust efficiency:  %.4f\n', etaOverall);
fprintf('One-way design range:             %.0f nmi\n', oneWayRange_nmi);
fprintf('Effective one-way range used:     %.0f nmi\n', R_eff_nmi);
fprintf('Cruise speed:                     %.0f kt TAS\n', cruiseSpeed_kts);

fprintf('\nHYDROGEN MASS BREAKDOWN\n');
fprintf('Delivered payload H2:             %10.1f kg  (%6.2f t)\n', payload_kg, payload_kg/1000);
fprintf('Outbound propulsion H2:           %10.1f kg  (%6.2f t)\n', burnOutbound_kg, burnOutbound_kg/1000);
fprintf('Return propulsion H2:             %10.1f kg  (%6.2f t)\n', burnReturn_kg, burnReturn_kg/1000);
fprintf('Contingency reserve H2:           %10.1f kg  (%6.2f t)\n', contingencyReserve_kg, contingencyReserve_kg/1000);
fprintf('Emergency loiter reserve H2:      %10.1f kg  (%6.2f t)\n', reserveLoiter_kg, reserveLoiter_kg/1000);
fprintf('Total propulsion + reserve H2:    %10.1f kg  (%6.2f t)\n', fuelTotal_kg, fuelTotal_kg/1000);
fprintf('TOTAL H2 AT ORIGIN:               %10.1f kg  (%6.2f t)\n', totalH2_kg, totalH2_kg/1000);

fprintf('\nPRELIMINARY MASS\n');
fprintf('Aircraft dry mass, no tanks/H2:   %10.1f kg\n', mAircraftDryNoTanks_kg);
fprintf('Estimated H2 tank-system mass:    %10.1f kg\n', mTankSystem_kg);
fprintf('Estimated takeoff mass:           %10.1f kg  (%6.2f t)\n', mTakeoff_kg, mTakeoff_kg/1000);

fprintf('\nH2 STORAGE VOLUME\n');
fprintf('Assumed H2 density:               %10.2f kg/m^3\n', rhoH2);
fprintf('Nominal tank pressure:            %10.0f bar\n', tankPressure_bar);
fprintf('Payload-bank internal volume:     %10.1f m^3\n', payloadInternalVolume_m3);
fprintf('Fuel/reserve-bank internal volume:%10.1f m^3\n', fuelInternalVolume_m3);
fprintf('TOTAL internal gas volume:        %10.1f m^3\n', totalInternalVolume_m3);

fprintf('\nPAYLOAD TANK BANK\n');
printTankSet(payloadTankSet);

fprintf('\nPROPULSION / RESERVE TANK BANK\n');
printTankSet(fuelTankSet);

fprintf('\nCG / LAYOUT NOTE\n');
fprintf(['Use even tank counts in left/right and fore/aft matched pairs.\n' ...
         'The tank sizing above does NOT yet place tanks or calculate CG travel.\n' ...
         'A later CG module should assign x/y/z tank locations and sequence\n' ...
         'fuel draw from matched pairs so longitudinal and lateral CG remain\n' ...
         'inside the allowable envelope during outbound burn, payload delivery,\n' ...
         'return burn, and reserve conditions.\n']);

fprintf('\nIMPORTANT: These are INTERNAL pressure-vessel dimensions.\n');
fprintf('Composite wall thickness, bosses, valves, mounts, clearance, and structure\n');
fprintf('must be added later to determine external tank dimensions and installed volume.\n');
fprintf('============================================================\n');

%% FUNCTIONS

function [burn_kg, mFinal_kg] = simulateRangeBurn( ...
    mInitial_kg, range_nmi, speed_kts, LD, etaOverall, LHV_H2, nSteps)
% Energy-based cruise H2 burn integration.
% Assumes steady level flight: L = W and T = D.

    g = 9.80665;
    V = speed_kts * 0.514444;       % [m/s]
    R = range_nmi * 1852;           % [m]
    dx = R / nSteps;

    m = mInitial_kg;
    burn_kg = 0;

    for k = 1:nSteps
        W = m * g;                  % [N]
        D = W / LD;                 % [N]
        P_thrust = D * V;           % useful propulsive power [W]
        P_H2 = P_thrust / etaOverall;
        mdotH2 = P_H2 / LHV_H2;     % [kg/s]

        dt = dx / V;
        dm = mdotH2 * dt;

        m = m - dm;
        burn_kg = burn_kg + dm;

        if m <= 0
            error('Aircraft mass became nonphysical during mission integration.');
        end
    end

    mFinal_kg = m;
end

function burn_kg = simulateTimeBurn( ...
    mInitial_kg, time_min, speed_kts, LD, etaOverall, LHV_H2)
% Emergency loiter reserve calculation using time integration.

    g = 9.80665;
    V = speed_kts * 0.514444;       % [m/s]
    totalTime = time_min * 60;      % [s]
    dt = 1;                         % [s]

    m = mInitial_kg;
    burn_kg = 0;
    elapsed = 0;

    while elapsed < totalTime
        thisDt = min(dt, totalTime - elapsed);

        W = m * g;
        D = W / LD;
        P_thrust = D * V;
        P_H2 = P_thrust / etaOverall;
        mdotH2 = P_H2 / LHV_H2;

        dm = mdotH2 * thisDt;
        m = m - dm;
        burn_kg = burn_kg + dm;
        elapsed = elapsed + thisDt;
    end
end

function tankSet = autoSizeTankSet( ...
    requiredH2_kg, rhoH2, usableFraction, aspectRatio, ...
    maxDiameter_m, maxLength_m, candidateCounts)
% Selects the smallest even tank count that meets the user-specified
% diameter and total-length limits.
%
% Tank shape:
%   cylindrical center section + two hemispherical end caps
%
% V = pi*r^2*L_cyl + (4/3)*pi*r^3
%
% With aspectRatio = L_total / D:
%   L_total = 2*r*aspectRatio
%   L_cyl   = 2*r*(aspectRatio - 1)
%
% Therefore:
%   V = pi*r^3*(2*aspectRatio - 2/3)

    if aspectRatio < 1
        error('tankAspectRatio must be >= 1. A value of 1 is spherical.');
    end

    requiredVolumeTotal_m3 = requiredH2_kg / (rhoH2 * usableFraction);

    found = false;

    for N = candidateCounts
        Vtank_m3 = requiredVolumeTotal_m3 / N;

        r = (Vtank_m3 / (pi*(2*aspectRatio - 2/3)))^(1/3);
        D = 2*r;
        Ltotal = 2*r*aspectRatio;
        Lcyl = max(0, Ltotal - D);

        if D <= maxDiameter_m && Ltotal <= maxLength_m
            found = true;
            break
        end
    end

    if ~found
        error(['No tank count in the candidate range satisfies the current ' ...
               'diameter/length limits. Increase candidate count or relax ' ...
               'the geometric limits.']);
    end

    tankSet.N = N;
    tankSet.internalVolumeEach_m3 = Vtank_m3;
    tankSet.internalDiameter_m = D;
    tankSet.internalRadius_m = r;
    tankSet.cylindricalLength_m = Lcyl;
    tankSet.totalInternalLength_m = Ltotal;
    tankSet.nominalH2Each_kg = rhoH2 * Vtank_m3;
    tankSet.usableH2Each_kg = usableFraction * tankSet.nominalH2Each_kg;
    tankSet.requiredH2_kg = requiredH2_kg;
    tankSet.requiredVolumeTotal_m3 = requiredVolumeTotal_m3;
end

function printTankSet(tankSet)

    fprintf('Number of tanks:                  %10d\n', tankSet.N);
    fprintf('Usable H2 per tank:               %10.1f kg\n', tankSet.usableH2Each_kg);
    fprintf('Internal gas volume per tank:     %10.2f m^3\n', tankSet.internalVolumeEach_m3);
    fprintf('Internal diameter per tank:       %10.2f m\n', tankSet.internalDiameter_m);
    fprintf('Cylindrical section length:       %10.2f m\n', tankSet.cylindricalLength_m);
    fprintf('Total internal tank length:       %10.2f m\n', tankSet.totalInternalLength_m);
end
