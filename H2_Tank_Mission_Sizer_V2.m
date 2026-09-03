%% H2_Tank_Mission_Sizer_V2.m
% AEE 468 - Long-Range Hydrogen Transport UAV
%
% VERSION 2 PURPOSE
% This version removes hard airframe/tank-bay dimensional constraints.
% It works in the following direction:
%
%   Mission -> required propulsion H2 -> total stored H2
%           -> required gas volume -> candidate tank geometries
%           -> approximate tank-bay envelope dimensions
%
% It also:
%   1) Keeps deliverable payload H2 separate from mission/reserve H2.
%   2) Forces tank counts to multiples of 4 by default so tanks can be
%      arranged in left/right and fore/aft symmetric groups for CG control.
%   3) Sweeps tank count and tank aspect ratio instead of assuming one tank.
%   4) Searches simple rectangular packing layouts for every tank concept.
%   5) Produces ranked candidate tables for payload and propulsion banks.
%   6) Runs dry-aircraft-mass and payload sensitivity studies because the
%      airframe mass is not known yet.
%
% IMPORTANT:
% - This is a conceptual aircraft/tank sizing tool.
% - It does NOT structurally design a certified 300-bar Type V pressure
%   vessel. Tank wall thickness, bosses, valves, mounts, impact protection,
%   fire protection, and detailed composite sizing must be added later.
% - Tank dimensions reported here are INTERNAL gas-volume dimensions.
% - H2 density at 300 bar depends on temperature and real-gas behavior.
%   Replace rhoH2 with the value adopted by your team.
% - Tank-system gravimetric efficiency is an assumption and should be
%   replaced with a defensible Type V tank value.
%
% Tank geometry:
%   cylinder + two hemispherical end caps
%
%   V = pi*r^2*L_cyl + (4/3)*pi*r^3
%
%   tankAspectRatio = L_total / D
%
% No hard maximum tank diameter or length is imposed in this version.

clear; clc; close all;

%% ========================================================================
%                           USER INPUTS
% ========================================================================

%% --- Design mission ---
payload_tonnes              = 20;       % delivered H2 payload [metric t]
oneWayRange_nmi             = 3500;     % one-way mission distance [nmi]
cruiseSpeed_kts             = 250;      % RFP range: 200-300 kt TAS
loiterSpeed_kts             = 200;      % emergency loiter speed [kt]
LD_cruise                   = 24;       % assumed cruise L/D
LD_loiter                   = 20;       % assumed loiter L/D

% Current estimate of aircraft dry mass EXCLUDING:
%   - all stored H2
%   - all H2 pressure vessels
%
% Because this is not known yet, the sensitivity study below varies it.
mAircraftDryNoTanks_kg      = 50000;    % baseline [kg]

%% --- Hydrogen properties ---
tankPressure_bar            = 300;      % nominal storage pressure [bar]
rhoH2                       = 20.5;     % assumed density at ~300 bar [kg/m^3]
LHV_H2                      = 120e6;    % H2 lower heating value [J/kg]

% Fraction of nominal tank H2 treated as usable.
% The remaining fraction represents residual pressure / operating margin.
usableH2Fraction            = 0.95;

%% --- Type V tank-system mass assumption ---
% Definition:
%
% etaTank = m_H2 / (m_H2 + m_tank_system)
%
% Example: etaTank = 0.10 means H2 is 10% of the combined
% H2 + tank-system mass.
%
% Replace this value with a research-supported Type V assumption.
etaTankGravimetric          = 0.10;

%% --- Propulsion selection for detailed tank sizing ---
% Options: "fuelcell" or "turbine"
designPropulsionType        = "fuelcell";

% Fuel-cell-electric chain
eta_fuelCell                = 0.55;
eta_inverter                = 0.98;
eta_motor                   = 0.96;
eta_propeller               = 0.85;

% Hydrogen turbine / turboprop chain
eta_turbineThermal          = 0.40;
eta_gearbox                 = 0.98;
eta_propeller_turbine       = 0.85;

%% --- Mission allowances / reserve ---
% Represents takeoff, climb, descent, maneuvering, etc. as an equivalent
% increase in the outbound and return cruise range.
nonCruiseEnergyAllowance    = 0.05;     % 5%

% The RFP requires reserve H2 but does not define the exact reserve.
reserveLoiter_min           = 60;       % emergency loiter [min]
contingencyFraction         = 0.05;     % fraction of nominal mission burn

%% --- Tank geometry sweep ---
% Multiples of 4 make symmetric left/right + fore/aft grouping easier.
tankCountCandidates         = 4:4:80;

% L_total / diameter.
% AR = 1 is spherical.
tankAspectRatioCandidates   = 1.5:0.25:6.0;

% Approximate installed clearance between neighboring tanks.
% This is used only to estimate a tank-bay envelope.
tankClearance_m             = 0.25;

% Maximum number of vertically stacked tank layers considered during the
% packing search. This is NOT a hard airframe height constraint.
maxVerticalLayers           = 3;

% Maximum number of tanks across the width that the packing search tests.
% This limits computation only; it is not an airframe width constraint.
maxAcrossSearch             = 16;

% Number of top candidate concepts displayed/exported.
numberOfTopCandidates       = 20;

%% --- Candidate-ranking weights ---
% These do NOT determine feasibility. They only rank concepts after the
% full sweep. Change them to reflect your design priorities.
%
% Lower is better for all metrics below.
weightBayVolume             = 0.40;
weightSurfaceArea           = 0.20;
weightTankCount             = 0.20;
weightMaxDimension          = 0.20;

%% --- Sensitivity studies ---
runDryMassSensitivity       = true;
dryMassSweep_kg             = (50000:10000:110000).';

runPayloadSensitivity       = true;
payloadSweep_tonnes         = [10 15 20 25].';

runPropulsionComparison     = true;

%% ========================================================================
%                        PROPULSION EFFICIENCY
% ========================================================================

etaOverall = getOverallEfficiency( ...
    designPropulsionType, ...
    eta_fuelCell, eta_inverter, eta_motor, eta_propeller, ...
    eta_turbineThermal, eta_gearbox, eta_propeller_turbine);

%% ========================================================================
%                     BASELINE MISSION H2 SOLUTION
% ========================================================================

payload_kg = payload_tonnes * 1000;

mission = solveMissionH2( ...
    payload_kg, ...
    mAircraftDryNoTanks_kg, ...
    etaTankGravimetric, ...
    oneWayRange_nmi, ...
    cruiseSpeed_kts, ...
    LD_cruise, ...
    loiterSpeed_kts, ...
    LD_loiter, ...
    reserveLoiter_min, ...
    contingencyFraction, ...
    nonCruiseEnergyAllowance, ...
    etaOverall, ...
    LHV_H2);

%% ========================================================================
%                       REQUIRED STORAGE VOLUME
% ========================================================================

% Payload H2 is protected for delivery.
payloadBankH2_kg = payload_kg;

% Mission bank contains all H2 allocated to:
%   outbound propulsion + return propulsion + reserve.
missionBankH2_kg = mission.totalPropulsionReserveH2_kg;

payloadBankInternalVolume_m3 = ...
    payloadBankH2_kg / (rhoH2 * usableH2Fraction);

missionBankInternalVolume_m3 = ...
    missionBankH2_kg / (rhoH2 * usableH2Fraction);

totalInternalGasVolume_m3 = ...
    payloadBankInternalVolume_m3 + missionBankInternalVolume_m3;

%% ========================================================================
%                   GENERATE TANK-CONCEPT SWEEPS
% ========================================================================

payloadCandidates = generateTankCandidates( ...
    payloadBankH2_kg, ...
    rhoH2, ...
    usableH2Fraction, ...
    tankCountCandidates, ...
    tankAspectRatioCandidates, ...
    tankClearance_m, ...
    maxVerticalLayers, ...
    maxAcrossSearch);

missionCandidates = generateTankCandidates( ...
    missionBankH2_kg, ...
    rhoH2, ...
    usableH2Fraction, ...
    tankCountCandidates, ...
    tankAspectRatioCandidates, ...
    tankClearance_m, ...
    maxVerticalLayers, ...
    maxAcrossSearch);

% Rank candidate concepts using transparent adjustable weights.
payloadCandidates = rankTankCandidates( ...
    payloadCandidates, ...
    weightBayVolume, ...
    weightSurfaceArea, ...
    weightTankCount, ...
    weightMaxDimension);

missionCandidates = rankTankCandidates( ...
    missionCandidates, ...
    weightBayVolume, ...
    weightSurfaceArea, ...
    weightTankCount, ...
    weightMaxDimension);

topPayloadCandidates = payloadCandidates( ...
    1:min(numberOfTopCandidates,height(payloadCandidates)), :);

topMissionCandidates = missionCandidates( ...
    1:min(numberOfTopCandidates,height(missionCandidates)), :);

%% ========================================================================
%                         SENSITIVITY STUDIES
% ========================================================================

if runDryMassSensitivity
    n = numel(dryMassSweep_kg);

    DryMassSensitivity = table( ...
        zeros(n,1), zeros(n,1), zeros(n,1), zeros(n,1), ...
        zeros(n,1), zeros(n,1), ...
        'VariableNames', { ...
        'DryAircraftMass_kg', ...
        'PropulsionReserveH2_kg', ...
        'TotalOriginH2_kg', ...
        'TotalInternalGasVolume_m3', ...
        'EstimatedTankSystemMass_kg', ...
        'EstimatedTakeoffMass_kg'});

    for i = 1:n
        tempMission = solveMissionH2( ...
            payload_kg, ...
            dryMassSweep_kg(i), ...
            etaTankGravimetric, ...
            oneWayRange_nmi, ...
            cruiseSpeed_kts, ...
            LD_cruise, ...
            loiterSpeed_kts, ...
            LD_loiter, ...
            reserveLoiter_min, ...
            contingencyFraction, ...
            nonCruiseEnergyAllowance, ...
            etaOverall, ...
            LHV_H2);

        tempVolume = tempMission.totalOriginH2_kg / ...
            (rhoH2 * usableH2Fraction);

        DryMassSensitivity.DryAircraftMass_kg(i) = dryMassSweep_kg(i);
        DryMassSensitivity.PropulsionReserveH2_kg(i) = ...
            tempMission.totalPropulsionReserveH2_kg;
        DryMassSensitivity.TotalOriginH2_kg(i) = ...
            tempMission.totalOriginH2_kg;
        DryMassSensitivity.TotalInternalGasVolume_m3(i) = tempVolume;
        DryMassSensitivity.EstimatedTankSystemMass_kg(i) = ...
            tempMission.tankSystemMass_kg;
        DryMassSensitivity.EstimatedTakeoffMass_kg(i) = ...
            tempMission.takeoffMass_kg;
    end
else
    DryMassSensitivity = table;
end

if runPayloadSensitivity
    n = numel(payloadSweep_tonnes);

    PayloadSensitivity = table( ...
        zeros(n,1), zeros(n,1), zeros(n,1), zeros(n,1), ...
        zeros(n,1), zeros(n,1), ...
        'VariableNames', { ...
        'DeliveredPayload_tonnes', ...
        'PropulsionReserveH2_kg', ...
        'TotalOriginH2_kg', ...
        'TotalInternalGasVolume_m3', ...
        'EstimatedTankSystemMass_kg', ...
        'EstimatedTakeoffMass_kg'});

    for i = 1:n
        tempPayload_kg = payloadSweep_tonnes(i) * 1000;

        tempMission = solveMissionH2( ...
            tempPayload_kg, ...
            mAircraftDryNoTanks_kg, ...
            etaTankGravimetric, ...
            oneWayRange_nmi, ...
            cruiseSpeed_kts, ...
            LD_cruise, ...
            loiterSpeed_kts, ...
            LD_loiter, ...
            reserveLoiter_min, ...
            contingencyFraction, ...
            nonCruiseEnergyAllowance, ...
            etaOverall, ...
            LHV_H2);

        tempVolume = tempMission.totalOriginH2_kg / ...
            (rhoH2 * usableH2Fraction);

        PayloadSensitivity.DeliveredPayload_tonnes(i) = ...
            payloadSweep_tonnes(i);
        PayloadSensitivity.PropulsionReserveH2_kg(i) = ...
            tempMission.totalPropulsionReserveH2_kg;
        PayloadSensitivity.TotalOriginH2_kg(i) = ...
            tempMission.totalOriginH2_kg;
        PayloadSensitivity.TotalInternalGasVolume_m3(i) = tempVolume;
        PayloadSensitivity.EstimatedTankSystemMass_kg(i) = ...
            tempMission.tankSystemMass_kg;
        PayloadSensitivity.EstimatedTakeoffMass_kg(i) = ...
            tempMission.takeoffMass_kg;
    end
else
    PayloadSensitivity = table;
end

if runPropulsionComparison
    propulsionNames = ["fuelcell"; "turbine"];
    n = numel(propulsionNames);

    PropulsionComparison = table( ...
        propulsionNames, zeros(n,1), zeros(n,1), zeros(n,1), ...
        zeros(n,1), zeros(n,1), zeros(n,1), ...
        'VariableNames', { ...
        'PropulsionType', ...
        'OverallEfficiency', ...
        'OutboundH2_kg', ...
        'ReturnH2_kg', ...
        'ReserveH2_kg', ...
        'TotalOriginH2_kg', ...
        'TotalInternalGasVolume_m3'});

    for i = 1:n
        thisEta = getOverallEfficiency( ...
            propulsionNames(i), ...
            eta_fuelCell, eta_inverter, eta_motor, eta_propeller, ...
            eta_turbineThermal, eta_gearbox, eta_propeller_turbine);

        tempMission = solveMissionH2( ...
            payload_kg, ...
            mAircraftDryNoTanks_kg, ...
            etaTankGravimetric, ...
            oneWayRange_nmi, ...
            cruiseSpeed_kts, ...
            LD_cruise, ...
            loiterSpeed_kts, ...
            LD_loiter, ...
            reserveLoiter_min, ...
            contingencyFraction, ...
            nonCruiseEnergyAllowance, ...
            thisEta, ...
            LHV_H2);

        PropulsionComparison.OverallEfficiency(i) = thisEta;
        PropulsionComparison.OutboundH2_kg(i) = tempMission.outboundH2_kg;
        PropulsionComparison.ReturnH2_kg(i) = tempMission.returnH2_kg;
        PropulsionComparison.ReserveH2_kg(i) = ...
            tempMission.contingencyH2_kg + tempMission.loiterReserveH2_kg;
        PropulsionComparison.TotalOriginH2_kg(i) = ...
            tempMission.totalOriginH2_kg;
        PropulsionComparison.TotalInternalGasVolume_m3(i) = ...
            tempMission.totalOriginH2_kg / ...
            (rhoH2 * usableH2Fraction);
    end
else
    PropulsionComparison = table;
end

%% ========================================================================
%                              OUTPUT
% ========================================================================

fprintf('\n===============================================================\n');
fprintf(' AEE 468 H2 UAV - MISSION -> TANK -> AIRFRAME REQUIREMENT (V2)\n');
fprintf('===============================================================\n');

fprintf('\nBASELINE DESIGN ASSUMPTIONS\n');
fprintf('Delivered H2 payload:                 %9.2f t\n', payload_tonnes);
fprintf('One-way range:                        %9.0f nmi\n', oneWayRange_nmi);
fprintf('Cruise speed:                         %9.0f kt TAS\n', cruiseSpeed_kts);
fprintf('Cruise L/D:                           %9.2f\n', LD_cruise);
fprintf('Dry aircraft mass, no tanks/H2:       %9.2f t\n', ...
    mAircraftDryNoTanks_kg/1000);
fprintf('Design propulsion type:               %9s\n', char(designPropulsionType));
fprintf('Overall H2-to-thrust efficiency:      %9.4f\n', etaOverall);
fprintf('Tank pressure:                        %9.0f bar\n', tankPressure_bar);
fprintf('Assumed H2 density:                   %9.2f kg/m^3\n', rhoH2);
fprintf('Usable stored-H2 fraction:            %9.3f\n', usableH2Fraction);
fprintf('Tank gravimetric efficiency:          %9.3f\n', etaTankGravimetric);

fprintf('\nMISSION H2 MASS BREAKDOWN\n');
fprintf('Outbound propulsion H2:               %9.2f t\n', mission.outboundH2_kg/1000);
fprintf('Return propulsion H2:                 %9.2f t\n', mission.returnH2_kg/1000);
fprintf('Contingency reserve H2:               %9.2f t\n', mission.contingencyH2_kg/1000);
fprintf('Emergency loiter reserve H2:          %9.2f t\n', mission.loiterReserveH2_kg/1000);
fprintf('Total propulsion + reserve H2:        %9.2f t\n', ...
    mission.totalPropulsionReserveH2_kg/1000);
fprintf('Delivered payload H2:                 %9.2f t\n', payload_kg/1000);
fprintf('TOTAL H2 LOADED AT ORIGIN:            %9.2f t\n', ...
    mission.totalOriginH2_kg/1000);

fprintf('\nPRELIMINARY MASS BREAKDOWN\n');
fprintf('Estimated H2 tank-system mass:        %9.2f t\n', ...
    mission.tankSystemMass_kg/1000);
fprintf('Estimated takeoff mass:               %9.2f t\n', ...
    mission.takeoffMass_kg/1000);
fprintf('Mass after outbound flight:           %9.2f t\n', ...
    mission.massAfterOutbound_kg/1000);
fprintf('Mass after payload delivery:          %9.2f t\n', ...
    mission.massAfterPayloadDelivery_kg/1000);
fprintf('Mass after nominal return:            %9.2f t\n', ...
    mission.massAfterReturn_kg/1000);

fprintf('\nREQUIRED INTERNAL STORAGE VOLUME\n');
fprintf('Payload-bank gas volume:              %9.1f m^3\n', ...
    payloadBankInternalVolume_m3);
fprintf('Mission/reserve-bank gas volume:      %9.1f m^3\n', ...
    missionBankInternalVolume_m3);
fprintf('TOTAL REQUIRED INTERNAL GAS VOLUME:   %9.1f m^3\n', ...
    totalInternalGasVolume_m3);

fprintf('\nTOP PAYLOAD-BANK TANK CONCEPTS\n');
disp(topPayloadCandidates);

fprintf('\nTOP PROPULSION/RESERVE-BANK TANK CONCEPTS\n');
disp(topMissionCandidates);

fprintf('\nINTERPRETING THE PACKING COLUMNS\n');
fprintf(['NAcross, NLayers, and NLong are one simple orthogonal packing layout.\n' ...
         'BayLength_m, BayWidth_m, and BayHeight_m are approximate minimum\n' ...
         'tank-bank envelope dimensions using the specified clearance.\n' ...
         'They are NOT final aircraft dimensions. They tell you what kind of\n' ...
         'centerbody volume a future BWB/tube-wing configuration must provide.\n']);

%% ========================================================================
%                         SAVE TABLES TO CSV
% ========================================================================

writetable(payloadCandidates, ...
    'Payload_Tank_Candidates_All.csv');

writetable(missionCandidates, ...
    'Mission_Reserve_Tank_Candidates_All.csv');

writetable(topPayloadCandidates, ...
    'Payload_Tank_Candidates_Top.csv');

writetable(topMissionCandidates, ...
    'Mission_Reserve_Tank_Candidates_Top.csv');

if runDryMassSensitivity
    writetable(DryMassSensitivity, ...
        'Dry_Mass_Sensitivity.csv');
end

if runPayloadSensitivity
    writetable(PayloadSensitivity, ...
        'Payload_Sensitivity.csv');
end

if runPropulsionComparison
    writetable(PropulsionComparison, ...
        'Propulsion_Comparison.csv');
end

fprintf('\nCSV files written to the current MATLAB working folder.\n');

%% ========================================================================
%                                PLOTS
% ========================================================================

% Payload-bank geometry trade
figure;
scatter(payloadCandidates.InternalDiameter_m, ...
        payloadCandidates.TotalInternalLength_m, ...
        30, payloadCandidates.NTanks, 'filled');
grid on;
xlabel('Internal Tank Diameter (m)');
ylabel('Total Internal Tank Length (m)');
title('Payload Tank Geometry Trade');
cb = colorbar;
cb.Label.String = 'Number of Tanks';

% Mission/reserve-bank geometry trade
figure;
scatter(missionCandidates.InternalDiameter_m, ...
        missionCandidates.TotalInternalLength_m, ...
        30, missionCandidates.NTanks, 'filled');
grid on;
xlabel('Internal Tank Diameter (m)');
ylabel('Total Internal Tank Length (m)');
title('Propulsion / Reserve Tank Geometry Trade');
cb = colorbar;
cb.Label.String = 'Number of Tanks';

if runDryMassSensitivity
    figure;
    plot(DryMassSensitivity.DryAircraftMass_kg/1000, ...
         DryMassSensitivity.TotalOriginH2_kg/1000, '-o', ...
         'LineWidth', 1.2);
    grid on;
    xlabel('Dry Aircraft Mass, Excluding Tanks and H_2 (t)');
    ylabel('Total H_2 Loaded at Origin (t)');
    title('H_2 Requirement vs. Dry Aircraft Mass');
end

if runPayloadSensitivity
    figure;
    plot(PayloadSensitivity.DeliveredPayload_tonnes, ...
         PayloadSensitivity.TotalInternalGasVolume_m3, '-o', ...
         'LineWidth', 1.2);
    grid on;
    xlabel('Delivered H_2 Payload (t)');
    ylabel('Required Internal H_2 Gas Volume (m^3)');
    title('Storage Volume vs. Delivered Payload');
end

fprintf('\n===============================================================\n');
fprintf('NEXT DESIGN STEP:\n');
fprintf(['Choose several attractive tank concepts from the candidate tables,\n' ...
         'then build airframe geometries around their bay Length/Width/Height.\n' ...
         'After an airframe estimate exists, update dry mass and iterate.\n']);
fprintf('===============================================================\n');

%% ========================================================================
%                         LOCAL FUNCTIONS
% ========================================================================

function etaOverall = getOverallEfficiency( ...
    propulsionType, ...
    etaFuelCell, etaInverter, etaMotor, etaPropeller, ...
    etaTurbineThermal, etaGearbox, etaPropellerTurbine)

    switch lower(string(propulsionType))
        case "fuelcell"
            etaOverall = ...
                etaFuelCell * etaInverter * etaMotor * etaPropeller;

        case "turbine"
            etaOverall = ...
                etaTurbineThermal * etaGearbox * etaPropellerTurbine;

        otherwise
            error('Propulsion type must be "fuelcell" or "turbine".');
    end
end


function mission = solveMissionH2( ...
    payload_kg, ...
    dryAircraftNoTanks_kg, ...
    etaTank, ...
    oneWayRange_nmi, ...
    cruiseSpeed_kts, ...
    LDcruise, ...
    loiterSpeed_kts, ...
    LDloiter, ...
    reserveLoiter_min, ...
    contingencyFraction, ...
    nonCruiseAllowance, ...
    etaOverall, ...
    LHV)

% Solve for mission/reserve H2 using fzero.
%
% Fuel loaded changes takeoff mass.
% Takeoff mass changes H2 burn.
% H2 quantity also changes tank-system mass.
%
% Therefore the fuel mass is found self-consistently.

    if etaTank <= 0 || etaTank >= 1
        error('etaTank must be between 0 and 1.');
    end

    R_effective_nmi = oneWayRange_nmi * (1 + nonCruiseAllowance);

    residual = @(fuelLoaded_kg) missionFuelResidual( ...
        fuelLoaded_kg, payload_kg, dryAircraftNoTanks_kg, ...
        etaTank, R_effective_nmi, cruiseSpeed_kts, LDcruise, ...
        loiterSpeed_kts, LDloiter, reserveLoiter_min, ...
        contingencyFraction, etaOverall, LHV);

    lower = 0;
    upper = max(5000, payload_kg);

    fLower = residual(lower);
    fUpper = residual(upper);

    % Expand upper bound until the root is bracketed.
    nExpand = 0;
    while sign(fLower) == sign(fUpper) && nExpand < 40
        upper = upper * 1.75 + 1000;
        fUpper = residual(upper);
        nExpand = nExpand + 1;
    end

    if sign(fLower) == sign(fUpper)
        error(['Could not bracket a self-consistent mission H2 solution. ' ...
               'The current efficiency, L/D, range, dry mass, and/or tank ' ...
               'mass assumptions may make the mission infeasible.']);
    end

    fuelLoaded_kg = fzero(residual, [lower upper]);

    details = evaluateMissionForFuelLoad( ...
        fuelLoaded_kg, payload_kg, dryAircraftNoTanks_kg, ...
        etaTank, R_effective_nmi, cruiseSpeed_kts, LDcruise, ...
        loiterSpeed_kts, LDloiter, reserveLoiter_min, ...
        contingencyFraction, etaOverall, LHV);

    mission = details;
    mission.totalPropulsionReserveH2_kg = fuelLoaded_kg;
    mission.totalOriginH2_kg = payload_kg + fuelLoaded_kg;
end


function F = missionFuelResidual( ...
    fuelLoaded_kg, payload_kg, dryAircraftNoTanks_kg, ...
    etaTank, R_effective_nmi, cruiseSpeed_kts, LDcruise, ...
    loiterSpeed_kts, LDloiter, reserveLoiter_min, ...
    contingencyFraction, etaOverall, LHV)

    details = evaluateMissionForFuelLoad( ...
        fuelLoaded_kg, payload_kg, dryAircraftNoTanks_kg, ...
        etaTank, R_effective_nmi, cruiseSpeed_kts, LDcruise, ...
        loiterSpeed_kts, LDloiter, reserveLoiter_min, ...
        contingencyFraction, etaOverall, LHV);

    requiredFuel_kg = ...
        details.outboundH2_kg + ...
        details.returnH2_kg + ...
        details.contingencyH2_kg + ...
        details.loiterReserveH2_kg;

    F = fuelLoaded_kg - requiredFuel_kg;
end


function details = evaluateMissionForFuelLoad( ...
    fuelLoaded_kg, payload_kg, dryAircraftNoTanks_kg, ...
    etaTank, R_effective_nmi, cruiseSpeed_kts, LDcruise, ...
    loiterSpeed_kts, LDloiter, reserveLoiter_min, ...
    contingencyFraction, etaOverall, LHV)

    totalOriginH2_kg = payload_kg + fuelLoaded_kg;

    tankSystemMass_kg = ...
        totalOriginH2_kg * (1/etaTank - 1);

    takeoffMass_kg = ...
        dryAircraftNoTanks_kg + tankSystemMass_kg + totalOriginH2_kg;

    % Outbound mission - payload still onboard.
    [outboundH2_kg, massAfterOutbound_kg] = ...
        cruiseRangeBurn( ...
        takeoffMass_kg, R_effective_nmi, LDcruise, etaOverall, LHV);

    if massAfterOutbound_kg <= payload_kg
        error('Outbound mission leaves insufficient aircraft mass for payload delivery.');
    end

    % Deliver payload at destination.
    massAfterPayloadDelivery_kg = massAfterOutbound_kg - payload_kg;

    % Return mission - payload is no longer onboard.
    [returnH2_kg, massAfterReturn_kg] = ...
        cruiseRangeBurn( ...
        massAfterPayloadDelivery_kg, ...
        R_effective_nmi, LDcruise, etaOverall, LHV);

    nominalMissionBurn_kg = outboundH2_kg + returnH2_kg;

    contingencyH2_kg = ...
        contingencyFraction * nominalMissionBurn_kg;

    % Emergency loiter is calculated after the nominal return mission,
    % producing a conservative end-of-mission reserve estimate.
    loiterReserveH2_kg = ...
        loiterTimeBurn( ...
        massAfterReturn_kg, ...
        reserveLoiter_min, ...
        loiterSpeed_kts, ...
        LDloiter, ...
        etaOverall, ...
        LHV);

    details.outboundH2_kg = outboundH2_kg;
    details.returnH2_kg = returnH2_kg;
    details.contingencyH2_kg = contingencyH2_kg;
    details.loiterReserveH2_kg = loiterReserveH2_kg;
    details.tankSystemMass_kg = tankSystemMass_kg;
    details.takeoffMass_kg = takeoffMass_kg;
    details.massAfterOutbound_kg = massAfterOutbound_kg;
    details.massAfterPayloadDelivery_kg = massAfterPayloadDelivery_kg;
    details.massAfterReturn_kg = massAfterReturn_kg;
end


function [burn_kg, finalMass_kg] = cruiseRangeBurn( ...
    initialMass_kg, range_nmi, LD, etaOverall, LHV)

% Exact solution for the simplified steady-level-flight energy model:
%
%   D = W/(L/D)
%   H2 energy required = D*dx / etaOverall
%
% which gives:
%
%   dm/dx = -m*g / ((L/D)*etaOverall*LHV)
%
% and therefore an exponential mass decay with distance.

    g = 9.80665;
    R_m = range_nmi * 1852;

    exponent = ...
        -g * R_m / (LD * etaOverall * LHV);

    finalMass_kg = initialMass_kg * exp(exponent);
    burn_kg = initialMass_kg - finalMass_kg;
end


function burn_kg = loiterTimeBurn( ...
    initialMass_kg, time_min, speed_kts, LD, etaOverall, LHV)

% Simplified steady-level loiter:
%
%   P_thrust = D*V
%   dm/dt = -P_thrust/(etaOverall*LHV)
%
% The resulting mass decay is exponential with time.

    g = 9.80665;
    V_mps = speed_kts * 0.514444;
    t_s = time_min * 60;

    exponent = ...
        -g * V_mps * t_s / (LD * etaOverall * LHV);

    finalMass_kg = initialMass_kg * exp(exponent);
    burn_kg = initialMass_kg - finalMass_kg;
end


function candidates = generateTankCandidates( ...
    requiredUsableH2_kg, ...
    rhoH2, ...
    usableFraction, ...
    tankCounts, ...
    aspectRatios, ...
    clearance_m, ...
    maxLayers, ...
    maxAcrossSearch)

% Generate all candidate equal-sized-tank concepts for one tank bank.
%
% The required internal volume is:
%
%   V_required = m_H2 / (rho_H2 * usableFraction)
%
% For each tank count N and aspect ratio AR:
%
%   V_each = V_required / N
%
% Tank geometry:
%   Total length / diameter = AR
%
% For cylinder + two hemispherical ends:
%
%   L_cyl = 2*r*(AR - 1)
%
%   V = pi*r^2*L_cyl + 4/3*pi*r^3
%
% which reduces to:
%
%   V = pi*r^3*(2*AR - 2/3)

    requiredInternalVolume_m3 = ...
        requiredUsableH2_kg / (rhoH2 * usableFraction);

    nRows = numel(tankCounts) * numel(aspectRatios);

    NTanks                 = zeros(nRows,1);
    AspectRatio            = zeros(nRows,1);
    UsableH2Each_kg        = zeros(nRows,1);
    InternalVolumeEach_m3  = zeros(nRows,1);
    InternalDiameter_m     = zeros(nRows,1);
    CylindricalLength_m    = zeros(nRows,1);
    TotalInternalLength_m  = zeros(nRows,1);
    TotalTankSurfaceArea_m2= zeros(nRows,1);

    NAcross                = zeros(nRows,1);
    NLayers                = zeros(nRows,1);
    NLong                  = zeros(nRows,1);
    UnusedSlots            = zeros(nRows,1);
    BayLength_m            = zeros(nRows,1);
    BayWidth_m             = zeros(nRows,1);
    BayHeight_m            = zeros(nRows,1);
    BayEnvelopeVolume_m3   = zeros(nRows,1);
    GasToBayVolumeFraction = zeros(nRows,1);
    MaxBayDimension_m      = zeros(nRows,1);

    row = 0;

    for N = tankCounts
        for AR = aspectRatios

            row = row + 1;

            V_each = requiredInternalVolume_m3 / N;

            r = (V_each / (pi*(2*AR - 2/3)))^(1/3);

            D = 2*r;
            L_total = 2*r*AR;
            L_cyl = max(0, L_total - D);

            % Internal shell surface area:
            % cylindrical side + two hemispheres (= sphere).
            areaEach = 2*pi*r*L_cyl + 4*pi*r^2;
            areaTotal = N * areaEach;

            usableEach_kg = requiredUsableH2_kg / N;

            pack = findBestOrthogonalPack( ...
                N, D, L_total, clearance_m, ...
                maxLayers, maxAcrossSearch);

            NTanks(row) = N;
            AspectRatio(row) = AR;
            UsableH2Each_kg(row) = usableEach_kg;
            InternalVolumeEach_m3(row) = V_each;
            InternalDiameter_m(row) = D;
            CylindricalLength_m(row) = L_cyl;
            TotalInternalLength_m(row) = L_total;
            TotalTankSurfaceArea_m2(row) = areaTotal;

            NAcross(row) = pack.nAcross;
            NLayers(row) = pack.nLayers;
            NLong(row) = pack.nLong;
            UnusedSlots(row) = pack.unusedSlots;
            BayLength_m(row) = pack.length_m;
            BayWidth_m(row) = pack.width_m;
            BayHeight_m(row) = pack.height_m;
            BayEnvelopeVolume_m3(row) = pack.volume_m3;
            GasToBayVolumeFraction(row) = ...
                requiredInternalVolume_m3 / pack.volume_m3;
            MaxBayDimension_m(row) = ...
                max([pack.length_m pack.width_m pack.height_m]);
        end
    end

    candidates = table( ...
        NTanks, ...
        AspectRatio, ...
        UsableH2Each_kg, ...
        InternalVolumeEach_m3, ...
        InternalDiameter_m, ...
        CylindricalLength_m, ...
        TotalInternalLength_m, ...
        TotalTankSurfaceArea_m2, ...
        NAcross, ...
        NLayers, ...
        NLong, ...
        UnusedSlots, ...
        BayLength_m, ...
        BayWidth_m, ...
        BayHeight_m, ...
        BayEnvelopeVolume_m3, ...
        GasToBayVolumeFraction, ...
        MaxBayDimension_m);
end


function pack = findBestOrthogonalPack( ...
    N, diameter_m, tankLength_m, clearance_m, ...
    maxLayers, maxAcrossSearch)

% Search simple tank-bay layouts.
%
% All tank axes are assumed parallel to the bay length.
%
% nAcross  = tanks across the bay width
% nLayers  = vertical layers
% nLong    = longitudinal tank positions
%
% No aircraft dimensions are imposed.
% The search chooses the arrangement with the smallest rectangular
% bay-envelope volume. If two concepts have nearly equal volume, the
% lower-height concept is preferred.

    bestObjective = inf;

    maxAcross = min(N, maxAcrossSearch);

    % Even nAcross values encourage left/right symmetry.
    acrossCandidates = 2:2:maxAcross;

    % If N is very small, ensure at least one candidate.
    if isempty(acrossCandidates)
        acrossCandidates = 1;
    end

    for nAcross = acrossCandidates
        for nLayers = 1:maxLayers

            capacityPerLongStation = nAcross * nLayers;
            nLong = ceil(N / capacityPerLongStation);

            totalSlots = nAcross * nLayers * nLong;
            unusedSlots = totalSlots - N;

            bayWidth = ...
                nAcross*diameter_m + ...
                max(0,nAcross-1)*clearance_m;

            bayHeight = ...
                nLayers*diameter_m + ...
                max(0,nLayers-1)*clearance_m;

            bayLength = ...
                nLong*tankLength_m + ...
                max(0,nLong-1)*clearance_m;

            bayVolume = bayWidth * bayHeight * bayLength;

            % Primarily minimize volume; use a very small height penalty
            % only as a tie-breaker.
            objective = bayVolume * (1 + 0.002*bayHeight);

            if objective < bestObjective
                bestObjective = objective;

                pack.nAcross = nAcross;
                pack.nLayers = nLayers;
                pack.nLong = nLong;
                pack.unusedSlots = unusedSlots;
                pack.width_m = bayWidth;
                pack.height_m = bayHeight;
                pack.length_m = bayLength;
                pack.volume_m3 = bayVolume;
            end
        end
    end
end


function ranked = rankTankCandidates( ...
    candidates, ...
    wBayVolume, ...
    wSurfaceArea, ...
    wCount, ...
    wMaxDimension)

% Ranking is a design-screening tool only.
%
% Metrics:
%   - bay envelope volume
%   - total internal tank surface area
%   - number of tanks
%   - largest bay dimension
%
% Every metric is normalized between 0 and 1 before weighting.

    volumeNorm = normalizeMetric(candidates.BayEnvelopeVolume_m3);
    areaNorm   = normalizeMetric(candidates.TotalTankSurfaceArea_m2);
    countNorm  = normalizeMetric(candidates.NTanks);
    maxDimNorm = normalizeMetric(candidates.MaxBayDimension_m);

    score = ...
        wBayVolume    * volumeNorm + ...
        wSurfaceArea  * areaNorm + ...
        wCount        * countNorm + ...
        wMaxDimension * maxDimNorm;

    ranked = candidates;
    ranked.Score = score;

    ranked = sortrows(ranked, 'Score', 'ascend');
end


function xNorm = normalizeMetric(x)

    xmin = min(x);
    xmax = max(x);

    if abs(xmax - xmin) < 1e-12
        xNorm = zeros(size(x));
    else
        xNorm = (x - xmin) / (xmax - xmin);
    end
end
