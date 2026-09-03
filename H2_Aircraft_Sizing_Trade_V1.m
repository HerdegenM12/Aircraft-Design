%% H2_Aircraft_Sizing_Trade_V1.m
% AEE 468 - Long-Range Hydrogen Transport UAV
%
% PURPOSE
% This script performs a preliminary aircraft-level sizing trade instead of
% starting from a fixed tank geometry.
%
% It sweeps:
%   - dry aircraft mass
%   - delivered hydrogen payload
%   - tank gravimetric efficiency
%   - wing loading
%   - aspect ratio
%   - fuel-cell vs hydrogen-turbine propulsion
%
% For every design point it solves the complete mission:
%
%   origin -> 3500 nmi outbound -> deliver H2 payload
%          -> 3500 nmi return -> reserves
%
% and calculates:
%   - propulsion/reserve H2 required
%   - total origin H2
%   - pressure-vessel system mass
%   - MTOW
%   - wing area
%   - span
%   - mean aerodynamic chord
%   - cruise CL
%   - cruise propulsive power
%   - approximate installed propulsion power
%   - approximate propulsion-system mass
%   - total H2 internal gas volume
%   - nominal operating cost / delivered ton-mile
%
% IMPORTANT
% ----------
% 1) This is a CONCEPTUAL sizing model.
% 2) The Type V tank gravimetric efficiencies and propulsion specific-power
%    values below are USER-DEFINED TECHNOLOGY ASSUMPTIONS, not certified
%    hardware data. Replace them with values supported by your research.
% 3) "Dry aircraft mass" includes structure, landing gear, avionics,
%    controls, thermal systems, and propulsion equipment, but EXCLUDES:
%       - stored H2
%       - H2 pressure vessels
% 4) Capital cost is not included.
% 5) The cost model is intentionally simple and transparent so the inputs
%    can be replaced later with researched operating-cost values.
%
% Recommended use:
%   First run the script unchanged.
%   Then inspect:
%       Results_Feasible.csv
%       Best_Designs_By_Tank_Efficiency.csv
%       Best_50000kg_Dry_Designs.csv
%
% ========================================================================

clear; clc; close all;

%% ========================================================================
%                           MISSION REQUIREMENTS
% ========================================================================

oneWayRange_nmi         = 3500;
cruiseSpeed_kts         = 250;
cruiseAltitude_ft       = 24000;

% Aerodynamic assumptions
LD_cruise               = 24;
LD_loiter               = 20;
CLmax_landing            = 2.2;

% Reserve assumptions
nonCruiseEnergyAllowance = 0.05;   % takeoff/climb/descent as equivalent range
reserveLoiter_min        = 60;     % emergency loiter
contingencyFraction      = 0.05;   % 5% of nominal mission H2 burn

%% ========================================================================
%                         HYDROGEN PROPERTIES
% ========================================================================

tankPressure_bar         = 300;
rhoH2_kgm3               = 20.5;   % USER ASSUMPTION - replace with adopted value
usableH2Fraction         = 0.95;
LHV_H2_Jkg               = 120e6;

%% ========================================================================
%                       DESIGN TRADE VARIABLES
% ========================================================================

% The user currently wants ~50,000 kg dry mass as a central starting point.
dryMassCandidates_kg     = (35000:5000:70000).';

payloadCandidates_t      = [10 15 20 25].';

% Technology sensitivity. These are NOT claims about available hardware.
tankGravEffCandidates    = [0.10 0.12 0.15 0.18 0.20 0.25 0.30].';

% kg/m^2
wingLoadingCandidates    = [300 350 400 450 500].';

aspectRatioCandidates    = [6 7 8 9].';

propulsionTypes          = ["fuelcell"; "turbine"];

%% ========================================================================
%                       PROPULSION ASSUMPTIONS
% ========================================================================

% Fuel-cell-electric energy chain
etaFuelCell              = 0.55;
etaInverter              = 0.98;
etaMotor                 = 0.96;
etaPropeller_FC          = 0.85;

% Hydrogen turbine / turboprop energy chain
etaTurbineThermal        = 0.40;
etaGearbox               = 0.98;
etaPropeller_Turbine     = 0.85;

% Installed power margin above start-of-cruise requirement.
% This is a placeholder for takeoff/climb sizing.
installedPowerFactor     = 1.80;

% USER-DEFINED technology assumptions for propulsion mass.
% Replace with researched system-level values.
specificPower_FC_kWkg          = 1.5;  % fuel-cell system electrical output
specificPower_MotorInv_kWkg    = 5.0;  % motor + inverter mechanical output
specificPower_Turbine_kWkg     = 5.0;  % turbine shaft output

% Optional consistency check:
% A propulsion estimate greater than the assumed total dry mass is rejected.
rejectIfPropulsionExceedsDryMass = true;

%% ========================================================================
%                         OPERATING COST MODEL
% ========================================================================

% USER-DEFINED scenario costs. Replace with researched values.
H2_price_per_kg                 = 4.00;   % $/kg H2 consumed
maintenanceCost_per_flight_hr   = 1500;   % $/flight-hour
remoteOpsCost_per_flight_hr     = 400;    % $/flight-hour
airportHandlingCost_per_mission = 5000;   % $/round-trip mission

% Reserve H2 is carried but assumed NOT consumed in the nominal cost case.
% Therefore nominal cost uses outbound + return H2 burn, not unused reserve.

%% ========================================================================
%                      OPTIONAL SCREENING LIMITS
% ========================================================================

% Leave as Inf if you do not want a hard span limit.
maxSpan_m                  = Inf;

% Cruise CL screening. This is a conceptual filter only.
maxCruiseCL                = 1.35;

% Stall speed screening. Leave Inf to report without rejecting.
maxMTOWStallSpeed_kts      = Inf;

%% ========================================================================
%                          PREALLOCATE RESULTS
% ========================================================================

nDry   = numel(dryMassCandidates_kg);
nPay   = numel(payloadCandidates_t);
nTank  = numel(tankGravEffCandidates);
nWS    = numel(wingLoadingCandidates);
nAR    = numel(aspectRatioCandidates);
nProp  = numel(propulsionTypes);

nCases = nDry*nPay*nTank*nWS*nAR*nProp;

R = repmat(struct( ...
    'PropulsionType',"", ...
    'DryMass_kg',NaN, ...
    'Payload_t',NaN, ...
    'TankGravEff',NaN, ...
    'WingLoading_kgm2',NaN, ...
    'AspectRatio',NaN, ...
    'Feasible',false, ...
    'FailureReason',"", ...
    'OverallH2Efficiency',NaN, ...
    'OutboundH2_kg',NaN, ...
    'ReturnH2_kg',NaN, ...
    'ReserveH2_kg',NaN, ...
    'PropulsionReserveH2_kg',NaN, ...
    'TotalOriginH2_kg',NaN, ...
    'TankSystemMass_kg',NaN, ...
    'MTOW_kg',NaN, ...
    'InternalH2Volume_m3',NaN, ...
    'WingArea_m2',NaN, ...
    'Span_m',NaN, ...
    'MeanChord_m',NaN, ...
    'CruiseCL',NaN, ...
    'MTOW_StallSpeed_kts',NaN, ...
    'CruiseUsefulPower_MW',NaN, ...
    'CruiseShaftPower_MW',NaN, ...
    'InstalledPower_MW',NaN, ...
    'PropulsionMass_kg',NaN, ...
    'PropulsionFractionOfDry',NaN, ...
    'NominalMissionTime_hr',NaN, ...
    'NominalOperatingCost_USD',NaN, ...
    'CostPerTonMile_USD',NaN, ...
    'H2BurnPerDeliveredH2',NaN), nCases, 1);

%% ========================================================================
%                              TRADE LOOP
% ========================================================================

idx = 0;

for ip = 1:nProp

    propulsionType = propulsionTypes(ip);

    [etaOverall, etaProp] = getPropulsionEfficiency( ...
        propulsionType, ...
        etaFuelCell, etaInverter, etaMotor, etaPropeller_FC, ...
        etaTurbineThermal, etaGearbox, etaPropeller_Turbine);

    for id = 1:nDry
        dryMass_kg = dryMassCandidates_kg(id);

        for iy = 1:nPay
            payload_t = payloadCandidates_t(iy);
            payload_kg = payload_t*1000;

            for it = 1:nTank
                etaTank = tankGravEffCandidates(it);

                % Mission solution depends on dry mass, payload, tank
                % efficiency, and propulsion efficiency, but NOT wing
                % loading or aspect ratio in this simplified L/D model.
                [mission, missionFeasible, missionReason] = solveMissionH2( ...
                    payload_kg, ...
                    dryMass_kg, ...
                    etaTank, ...
                    oneWayRange_nmi, ...
                    cruiseSpeed_kts, ...
                    LD_cruise, ...
                    cruiseSpeed_kts, ...
                    LD_loiter, ...
                    reserveLoiter_min, ...
                    contingencyFraction, ...
                    nonCruiseEnergyAllowance, ...
                    etaOverall, ...
                    LHV_H2_Jkg);

                for iw = 1:nWS
                    WS = wingLoadingCandidates(iw);

                    for ia = 1:nAR
                        AR = aspectRatioCandidates(ia);

                        idx = idx + 1;

                        R(idx).PropulsionType = propulsionType;
                        R(idx).DryMass_kg = dryMass_kg;
                        R(idx).Payload_t = payload_t;
                        R(idx).TankGravEff = etaTank;
                        R(idx).WingLoading_kgm2 = WS;
                        R(idx).AspectRatio = AR;
                        R(idx).OverallH2Efficiency = etaOverall;

                        if ~missionFeasible
                            R(idx).Feasible = false;
                            R(idx).FailureReason = missionReason;
                            continue
                        end

                        %% Mission / weight outputs
                        MTOW_kg = mission.takeoffMass_kg;

                        internalH2Volume_m3 = ...
                            mission.totalOriginH2_kg / ...
                            (rhoH2_kgm3*usableH2Fraction);

                        %% Wing sizing
                        S_m2 = MTOW_kg / WS;
                        b_m = sqrt(AR*S_m2);
                        cbar_m = S_m2/b_m;

                        %% Atmosphere / cruise CL
                        rhoCruise = isaDensity(cruiseAltitude_ft);
                        V_mps = cruiseSpeed_kts*0.514444;
                        q_Pa = 0.5*rhoCruise*V_mps^2;

                        W_N = MTOW_kg*9.80665;
                        CLcruise = W_N/(q_Pa*S_m2);

                        %% MTOW stall speed reference
                        rhoSL = 1.225;
                        Vs_mps = sqrt( ...
                            2*W_N/(rhoSL*S_m2*CLmax_landing));
                        Vs_kts = Vs_mps/0.514444;

                        %% Cruise power
                        D_N = W_N/LD_cruise;

                        % Useful thrust power delivered to the airplane
                        Puseful_W = D_N*V_mps;

                        % Shaft/mechanical power into propeller
                        Pshaft_W = Puseful_W/etaProp;

                        % Preliminary installed shaft/mechanical power
                        Pinstalled_W = installedPowerFactor*Pshaft_W;

                        %% Propulsion-system mass estimate
                        if propulsionType == "fuelcell"

                            % Fuel-cell electrical output required at installed
                            % shaft power:
                            Pelectric_W = ...
                                Pinstalled_W/(etaMotor*etaInverter);

                            mFC_kg = ...
                                (Pelectric_W/1000)/specificPower_FC_kWkg;

                            mMotorInv_kg = ...
                                (Pinstalled_W/1000)/specificPower_MotorInv_kWkg;

                            mPropulsion_kg = mFC_kg + mMotorInv_kg;

                        else
                            mPropulsion_kg = ...
                                (Pinstalled_W/1000)/specificPower_Turbine_kWkg;
                        end

                        propFracDry = mPropulsion_kg/dryMass_kg;

                        %% Nominal operating cost
                        nominalFlightTime_hr = ...
                            2*oneWayRange_nmi/cruiseSpeed_kts;

                        nominalH2Consumed_kg = ...
                            mission.outboundH2_kg + mission.returnH2_kg;

                        costH2 = nominalH2Consumed_kg*H2_price_per_kg;

                        costMaint = ...
                            nominalFlightTime_hr*maintenanceCost_per_flight_hr;

                        costRemote = ...
                            nominalFlightTime_hr*remoteOpsCost_per_flight_hr;

                        nominalCost = ...
                            costH2 + costMaint + costRemote + ...
                            airportHandlingCost_per_mission;

                        deliveredTonMiles = ...
                            payload_t*oneWayRange_nmi;

                        costPerTonMile = ...
                            nominalCost/deliveredTonMiles;

                        burnPerDelivered = ...
                            nominalH2Consumed_kg/payload_kg;

                        %% Feasibility screening
                        feasible = true;
                        failureReason = "";

                        if b_m > maxSpan_m
                            feasible = false;
                            failureReason = "Span exceeds selected limit";
                        elseif CLcruise > maxCruiseCL
                            feasible = false;
                            failureReason = "Cruise CL exceeds selected limit";
                        elseif Vs_kts > maxMTOWStallSpeed_kts
                            feasible = false;
                            failureReason = "MTOW stall speed exceeds selected limit";
                        elseif rejectIfPropulsionExceedsDryMass && ...
                                mPropulsion_kg >= dryMass_kg
                            feasible = false;
                            failureReason = "Propulsion mass >= assumed dry mass";
                        end

                        %% Save
                        R(idx).Feasible = feasible;
                        R(idx).FailureReason = failureReason;

                        R(idx).OutboundH2_kg = mission.outboundH2_kg;
                        R(idx).ReturnH2_kg = mission.returnH2_kg;
                        R(idx).ReserveH2_kg = ...
                            mission.contingencyH2_kg + ...
                            mission.loiterReserveH2_kg;
                        R(idx).PropulsionReserveH2_kg = ...
                            mission.totalPropulsionReserveH2_kg;
                        R(idx).TotalOriginH2_kg = ...
                            mission.totalOriginH2_kg;
                        R(idx).TankSystemMass_kg = ...
                            mission.tankSystemMass_kg;
                        R(idx).MTOW_kg = MTOW_kg;
                        R(idx).InternalH2Volume_m3 = ...
                            internalH2Volume_m3;

                        R(idx).WingArea_m2 = S_m2;
                        R(idx).Span_m = b_m;
                        R(idx).MeanChord_m = cbar_m;
                        R(idx).CruiseCL = CLcruise;
                        R(idx).MTOW_StallSpeed_kts = Vs_kts;

                        R(idx).CruiseUsefulPower_MW = Puseful_W/1e6;
                        R(idx).CruiseShaftPower_MW = Pshaft_W/1e6;
                        R(idx).InstalledPower_MW = Pinstalled_W/1e6;
                        R(idx).PropulsionMass_kg = mPropulsion_kg;
                        R(idx).PropulsionFractionOfDry = propFracDry;

                        R(idx).NominalMissionTime_hr = ...
                            nominalFlightTime_hr;
                        R(idx).NominalOperatingCost_USD = nominalCost;
                        R(idx).CostPerTonMile_USD = costPerTonMile;
                        R(idx).H2BurnPerDeliveredH2 = burnPerDelivered;
                    end
                end
            end
        end
    end
end

%% ========================================================================
%                           CONVERT TO TABLE
% ========================================================================

Results = struct2table(R);

FeasibleResults = Results(Results.Feasible,:);

if isempty(FeasibleResults)
    warning(['No feasible design points were found with the current ' ...
             'technology and screening assumptions.']);
else
    FeasibleResults = sortrows( ...
        FeasibleResults, 'CostPerTonMile_USD', 'ascend');
end

writetable(Results, 'Results_All.csv');
writetable(FeasibleResults, 'Results_Feasible.csv');

%% ========================================================================
%                 BEST DESIGN AT EACH TANK EFFICIENCY
% ========================================================================

BestByTankEff = table;

if ~isempty(FeasibleResults)

    rowList = [];

    for ip = 1:numel(propulsionTypes)
        pType = propulsionTypes(ip);

        for it = 1:numel(tankGravEffCandidates)
            etaTank = tankGravEffCandidates(it);

            mask = ...
                FeasibleResults.PropulsionType == pType & ...
                abs(FeasibleResults.TankGravEff-etaTank) < 1e-12;

            subset = FeasibleResults(mask,:);

            if ~isempty(subset)
                [~,imin] = min(subset.CostPerTonMile_USD);
                rowList = [rowList; subset(imin,:)]; %#ok<AGROW>
            end
        end
    end

    BestByTankEff = rowList;
    BestByTankEff = sortrows( ...
        BestByTankEff, ...
        {'TankGravEff','PropulsionType'}, ...
        {'ascend','ascend'});

    writetable(BestByTankEff, ...
        'Best_Designs_By_Tank_Efficiency.csv');
end

%% ========================================================================
%               BEST DESIGNS NEAR 50,000 kg DRY MASS
% ========================================================================

targetDryMass_kg = 50000;
dryTol_kg = 1; % exact match exists in current sweep

Best50000 = FeasibleResults( ...
    abs(FeasibleResults.DryMass_kg-targetDryMass_kg) <= dryTol_kg, :);

if ~isempty(Best50000)
    Best50000 = sortrows( ...
        Best50000, 'CostPerTonMile_USD', 'ascend');

    Best50000 = Best50000(1:min(30,height(Best50000)),:);

    writetable(Best50000, ...
        'Best_50000kg_Dry_Designs.csv');
end

%% ========================================================================
%                          COMMAND-WINDOW OUTPUT
% ========================================================================

fprintf('\n===============================================================\n');
fprintf(' AEE 468 H2 AIRCRAFT SIZING TRADE COMPLETE\n');
fprintf('===============================================================\n');

fprintf('\nMission:\n');
fprintf('  One-way range:               %.0f nmi\n', oneWayRange_nmi);
fprintf('  Round-trip nominal range:    %.0f nmi\n', 2*oneWayRange_nmi);
fprintf('  Cruise speed:                %.0f kt TAS\n', cruiseSpeed_kts);
fprintf('  Cruise altitude:             %.0f ft\n', cruiseAltitude_ft);
fprintf('  Assumed cruise L/D:          %.1f\n', LD_cruise);

fprintf('\nCases evaluated:               %d\n', height(Results));
fprintf('Feasible cases:                %d\n', height(FeasibleResults));

if ~isempty(FeasibleResults)

    fprintf('\nTOP 15 LOWEST-COST FEASIBLE DESIGN POINTS\n');
    displayColumns = { ...
        'PropulsionType', ...
        'DryMass_kg', ...
        'Payload_t', ...
        'TankGravEff', ...
        'WingLoading_kgm2', ...
        'AspectRatio', ...
        'MTOW_kg', ...
        'WingArea_m2', ...
        'Span_m', ...
        'InstalledPower_MW', ...
        'PropulsionMass_kg', ...
        'TotalOriginH2_kg', ...
        'CostPerTonMile_USD', ...
        'H2BurnPerDeliveredH2'};

    disp(FeasibleResults( ...
        1:min(15,height(FeasibleResults)), ...
        displayColumns));

    fprintf('\nBEST 50,000 kg DRY-MASS DESIGN POINTS\n');

    if isempty(Best50000)
        fprintf('No feasible 50,000 kg dry-mass points under current assumptions.\n');
    else
        disp(Best50000(:,displayColumns));
    end
end

fprintf('\nFILES WRITTEN:\n');
fprintf('  Results_All.csv\n');
fprintf('  Results_Feasible.csv\n');
fprintf('  Best_Designs_By_Tank_Efficiency.csv\n');
fprintf('  Best_50000kg_Dry_Designs.csv\n');

fprintf('\nIMPORTANT INTERPRETATION:\n');
fprintf(['Do NOT compare cost rows with different tank efficiencies as though\n' ...
         'those tank technologies are equally available. First select a\n' ...
         'defensible Type V gravimetric efficiency from research, then use\n' ...
         'the best design within that technology level.\n']);

fprintf('===============================================================\n');

%% ========================================================================
%                                PLOTS
% ========================================================================

if ~isempty(FeasibleResults)

    % Best cost vs dry mass, separated by propulsion type.
    figure;
    hold on;
    grid on;

    for ip = 1:numel(propulsionTypes)
        pType = propulsionTypes(ip);

        bestCostByDry = nan(size(dryMassCandidates_kg));

        for id = 1:numel(dryMassCandidates_kg)
            dm = dryMassCandidates_kg(id);

            mask = ...
                FeasibleResults.PropulsionType == pType & ...
                FeasibleResults.DryMass_kg == dm;

            sub = FeasibleResults(mask,:);

            if ~isempty(sub)
                bestCostByDry(id) = min(sub.CostPerTonMile_USD);
            end
        end

        plot( ...
            dryMassCandidates_kg/1000, ...
            bestCostByDry, ...
            '-o', ...
            'DisplayName', char(pType), ...
            'LineWidth',1.2);
    end

    xlabel('Dry Aircraft Mass (t)');
    ylabel('Minimum Operating Cost ($/delivered ton-nmi)');
    title('Best Cost vs. Assumed Dry Aircraft Mass');
    legend('Location','best');


    % MTOW vs tank gravimetric efficiency for 50 t dry / 20 t payload.
    figure;
    hold on;
    grid on;

    for ip = 1:numel(propulsionTypes)
        pType = propulsionTypes(ip);

        y = nan(size(tankGravEffCandidates));

        for it = 1:numel(tankGravEffCandidates)
            e = tankGravEffCandidates(it);

            mask = ...
                FeasibleResults.PropulsionType == pType & ...
                FeasibleResults.DryMass_kg == 50000 & ...
                FeasibleResults.Payload_t == 20 & ...
                abs(FeasibleResults.TankGravEff-e) < 1e-12;

            sub = FeasibleResults(mask,:);

            if ~isempty(sub)
                y(it) = min(sub.MTOW_kg)/1000;
            end
        end

        plot( ...
            100*tankGravEffCandidates, ...
            y, '-o', ...
            'DisplayName',char(pType), ...
            'LineWidth',1.2);
    end

    xlabel('Tank Gravimetric Efficiency (%)');
    ylabel('Minimum MTOW for Screened Geometry (t)');
    title('50 t Dry / 20 t Payload: MTOW vs. Tank Efficiency');
    legend('Location','best');


    % Cost vs payload for 50 t dry mass.
    figure;
    hold on;
    grid on;

    for ip = 1:numel(propulsionTypes)
        pType = propulsionTypes(ip);

        y = nan(size(payloadCandidates_t));

        for iy = 1:numel(payloadCandidates_t)
            p = payloadCandidates_t(iy);

            mask = ...
                FeasibleResults.PropulsionType == pType & ...
                FeasibleResults.DryMass_kg == 50000 & ...
                FeasibleResults.Payload_t == p;

            sub = FeasibleResults(mask,:);

            if ~isempty(sub)
                y(iy) = min(sub.CostPerTonMile_USD);
            end
        end

        plot( ...
            payloadCandidates_t, ...
            y, '-o', ...
            'DisplayName',char(pType), ...
            'LineWidth',1.2);
    end

    xlabel('Delivered H_2 Payload (t)');
    ylabel('Minimum Operating Cost ($/delivered ton-nmi)');
    title('50 t Dry Aircraft: Payload Trade');
    legend('Location','best');
end

%% ========================================================================
%                            LOCAL FUNCTIONS
% ========================================================================

function [etaOverall, etaProp] = getPropulsionEfficiency( ...
    propulsionType, ...
    etaFuelCell, etaInverter, etaMotor, etaPropFC, ...
    etaTurbineThermal, etaGearbox, etaPropTurbine)

    switch lower(string(propulsionType))
        case "fuelcell"
            etaOverall = ...
                etaFuelCell*etaInverter*etaMotor*etaPropFC;
            etaProp = etaPropFC;

        case "turbine"
            etaOverall = ...
                etaTurbineThermal*etaGearbox*etaPropTurbine;
            etaProp = etaPropTurbine;

        otherwise
            error('Unknown propulsion type.');
    end
end


function [mission, feasible, reason] = solveMissionH2( ...
    payload_kg, ...
    dryMass_kg, ...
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

    mission = struct;
    feasible = false;
    reason = "";

    if etaTank <= 0 || etaTank >= 1
        reason = "Invalid tank gravimetric efficiency";
        return
    end

    R_eff_nmi = oneWayRange_nmi*(1+nonCruiseAllowance);

    residual = @(fuelLoaded_kg) missionResidual( ...
        fuelLoaded_kg, ...
        payload_kg, ...
        dryMass_kg, ...
        etaTank, ...
        R_eff_nmi, ...
        LDcruise, ...
        loiterSpeed_kts, ...
        LDloiter, ...
        reserveLoiter_min, ...
        contingencyFraction, ...
        etaOverall, ...
        LHV);

    lower = 0;
    upper = max(payload_kg,5000);

    try
        fLower = residual(lower);
        fUpper = residual(upper);
    catch
        reason = "Mission evaluation failed";
        return
    end

    nExpand = 0;

    while sign(fLower) == sign(fUpper) && ...
            nExpand < 60 && upper < 1e9

        upper = upper*1.75 + 1000;

        try
            fUpper = residual(upper);
        catch
            reason = "Mission evaluation failed during bracketing";
            return
        end

        nExpand = nExpand + 1;
    end

    if sign(fLower) == sign(fUpper)
        reason = "No finite self-consistent H2 solution";
        return
    end

    try
        fuelLoaded_kg = fzero(residual,[lower upper]);

        details = evaluateMission( ...
            fuelLoaded_kg, ...
            payload_kg, ...
            dryMass_kg, ...
            etaTank, ...
            R_eff_nmi, ...
            LDcruise, ...
            loiterSpeed_kts, ...
            LDloiter, ...
            reserveLoiter_min, ...
            contingencyFraction, ...
            etaOverall, ...
            LHV);

        mission = details;
        mission.totalPropulsionReserveH2_kg = fuelLoaded_kg;
        mission.totalOriginH2_kg = payload_kg + fuelLoaded_kg;

        feasible = true;

    catch
        reason = "Numerical mission solution failed";
    end
end


function F = missionResidual( ...
    fuelLoaded_kg, ...
    payload_kg, ...
    dryMass_kg, ...
    etaTank, ...
    R_eff_nmi, ...
    LDcruise, ...
    loiterSpeed_kts, ...
    LDloiter, ...
    reserveLoiter_min, ...
    contingencyFraction, ...
    etaOverall, ...
    LHV)

    d = evaluateMission( ...
        fuelLoaded_kg, ...
        payload_kg, ...
        dryMass_kg, ...
        etaTank, ...
        R_eff_nmi, ...
        LDcruise, ...
        loiterSpeed_kts, ...
        LDloiter, ...
        reserveLoiter_min, ...
        contingencyFraction, ...
        etaOverall, ...
        LHV);

    requiredFuel = ...
        d.outboundH2_kg + ...
        d.returnH2_kg + ...
        d.contingencyH2_kg + ...
        d.loiterReserveH2_kg;

    F = fuelLoaded_kg - requiredFuel;
end


function d = evaluateMission( ...
    fuelLoaded_kg, ...
    payload_kg, ...
    dryMass_kg, ...
    etaTank, ...
    R_eff_nmi, ...
    LDcruise, ...
    loiterSpeed_kts, ...
    LDloiter, ...
    reserveLoiter_min, ...
    contingencyFraction, ...
    etaOverall, ...
    LHV)

    totalOriginH2_kg = payload_kg + fuelLoaded_kg;

    tankSystemMass_kg = ...
        totalOriginH2_kg*(1/etaTank - 1);

    takeoffMass_kg = ...
        dryMass_kg + tankSystemMass_kg + totalOriginH2_kg;

    [outboundH2_kg, massAfterOutbound_kg] = ...
        cruiseRangeBurn( ...
        takeoffMass_kg, ...
        R_eff_nmi, ...
        LDcruise, ...
        etaOverall, ...
        LHV);

    massAfterPayloadDelivery_kg = ...
        massAfterOutbound_kg - payload_kg;

    if massAfterPayloadDelivery_kg <= 0
        error('Nonphysical mass after payload delivery.');
    end

    [returnH2_kg, massAfterReturn_kg] = ...
        cruiseRangeBurn( ...
        massAfterPayloadDelivery_kg, ...
        R_eff_nmi, ...
        LDcruise, ...
        etaOverall, ...
        LHV);

    nominalBurn_kg = outboundH2_kg + returnH2_kg;

    contingencyH2_kg = ...
        contingencyFraction*nominalBurn_kg;

    loiterReserveH2_kg = ...
        loiterTimeBurn( ...
        massAfterReturn_kg, ...
        reserveLoiter_min, ...
        loiterSpeed_kts, ...
        LDloiter, ...
        etaOverall, ...
        LHV);

    d.outboundH2_kg = outboundH2_kg;
    d.returnH2_kg = returnH2_kg;
    d.contingencyH2_kg = contingencyH2_kg;
    d.loiterReserveH2_kg = loiterReserveH2_kg;
    d.tankSystemMass_kg = tankSystemMass_kg;
    d.takeoffMass_kg = takeoffMass_kg;
    d.massAfterOutbound_kg = massAfterOutbound_kg;
    d.massAfterPayloadDelivery_kg = massAfterPayloadDelivery_kg;
    d.massAfterReturn_kg = massAfterReturn_kg;
end


function [burn_kg, finalMass_kg] = cruiseRangeBurn( ...
    initialMass_kg, ...
    range_nmi, ...
    LD, ...
    etaOverall, ...
    LHV)

    g = 9.80665;
    R_m = range_nmi*1852;

    exponent = ...
        -g*R_m/(LD*etaOverall*LHV);

    finalMass_kg = initialMass_kg*exp(exponent);

    burn_kg = initialMass_kg-finalMass_kg;
end


function burn_kg = loiterTimeBurn( ...
    initialMass_kg, ...
    time_min, ...
    speed_kts, ...
    LD, ...
    etaOverall, ...
    LHV)

    g = 9.80665;
    V_mps = speed_kts*0.514444;
    t_s = time_min*60;

    exponent = ...
        -g*V_mps*t_s/(LD*etaOverall*LHV);

    finalMass_kg = initialMass_kg*exp(exponent);

    burn_kg = initialMass_kg-finalMass_kg;
end


function rho = isaDensity(altitude_ft)
% ISA troposphere density model, sufficient for the 18k-30k ft range.

    h = altitude_ft*0.3048;

    T0 = 288.15;
    p0 = 101325;
    rho0 = 1.225;
    g = 9.80665;
    R = 287.05287;
    L = 0.0065;

    if h <= 11000
        T = T0-L*h;
        p = p0*(T/T0)^(g/(R*L));
        rho = p/(R*T);
    else
        % Included for completeness.
        T11 = T0-L*11000;
        p11 = p0*(T11/T0)^(g/(R*L));
        T = T11;
        p = p11*exp(-g*(h-11000)/(R*T));
        rho = p/(R*T);
    end

    % Keep rho0 referenced so MATLAB does not flag it as unused in some
    % code-analysis configurations.
    if altitude_ft == 0
        rho = rho0;
    end
end
