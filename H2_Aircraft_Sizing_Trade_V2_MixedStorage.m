%% H2_Aircraft_Sizing_Trade_V2_MixedStorage.m
% AEE 468 - Long-Range Hydrogen Transport UAV
%
% VERSION 2: STORAGE-ROUTE COMPARISON
%
% This script compares TWO hydrogen transportation/storage architectures:
%
% ROUTE 1 - ALL_GH2
%   - Deliverable payload: compressed gaseous H2 (GH2)
%   - Propulsion + reserve: compressed gaseous H2 (GH2)
%   - GH2 stored in nominal ~300 bar Type V pressure vessels
%
% ROUTE 2 - LH2_PAYLOAD_GH2_FUEL
%   - Deliverable payload: cryogenic liquid hydrogen (LH2)
%   - Propulsion + reserve: compressed gaseous H2 (GH2)
%   - Separate cryogenic payload tanks and high-pressure propulsion tanks
%
% IMPORTANT RFP NOTE:
% The current AEE 468 RFP requires hydrogen to be stored exclusively in
% Type V pressure vessels at approximately 300 bar. Therefore the LH2 route
% is a DESIGN TRADE / ALTERNATE ARCHITECTURE unless the instructor approves
% relaxation of the storage-state requirement.
%
% PURPOSE
% -------
% The script evaluates how changing ONLY the payload storage state affects:
%   - mission H2 burn
%   - tank-system mass
%   - MTOW
%   - H2 volume
%   - wing area and span
%   - propulsion power
%   - first-pass operating/conditioning cost per delivered ton-mile
%
% It also produces a first-pass tank-bank sizing table for the best mixed
% storage design.
%
% DISCLAIMER
% ----------
% This is a conceptual sizing model, NOT a certified tank design.
% Cryogenic tank structural mass, insulation, pressure, thermal cycling,
% boil-off, venting, plumbing, supports, crashworthiness, and detailed
% composite design require separate engineering analyses.
%
% ========================================================================

clear; clc; close all;

%% ========================================================================
%                         MISSION REQUIREMENTS
% ========================================================================

oneWayRange_nmi          = 3500;
cruiseSpeed_kts          = 250;
loiterSpeed_kts          = 200;
cruiseAltitude_ft        = 24000;

LD_cruise                = 24;
LD_loiter                = 20;
CLmax_landing             = 2.2;

nonCruiseEnergyAllowance = 0.05;
reserveLoiter_min         = 60;
contingencyFraction       = 0.05;

%% ========================================================================
%                       HYDROGEN PROPERTY ASSUMPTIONS
% ========================================================================

% ---------- GH2 ----------
GH2_pressure_bar          = 300;
rho_GH2_kgm3              = 20.5;   % preliminary assumption near 300 bar
GH2_usable_fraction       = 0.95;

% ---------- LH2 ----------
rho_LH2_kgm3              = 70.8;   % liquid H2 near normal boiling point
LH2_fill_fraction         = 0.95;   % allows ullage / operating margin

% Optional payload boil-off assumption.
% Expressed as percent of LH2 payload mass lost per day.
% Set = 0 for a zero-vent / actively managed design assumption.
LH2_boiloff_percent_per_day = 0.10;

% Time from loading to payload delivery.
% Outbound flight time is automatically added.
preDepartureHold_hr       = 2.0;

LHV_H2_Jkg                = 120e6;

%% ========================================================================
%                           DESIGN VARIABLES
% ========================================================================

% Dry aircraft mass excludes:
%   - stored hydrogen
%   - GH2 pressure vessels
%   - LH2 cryogenic payload tanks
%
% It SHOULD include propulsion equipment, airframe, landing gear,
% avionics, controls, thermal systems, etc.
dryMassCandidates_kg      = (50000:70000:100000:150000).';

payloadCandidates_t       = [10 15 20 25].';

% GH2 Type V system gravimetric efficiency:
% eta = mH2/(mH2 + mTank)
%
% TECHNOLOGY ASSUMPTION - replace with researched values.
GH2tankGravEffCandidates  = [0.10 0.12 0.15 0.18 0.20 0.25 0.30].';

% Cryogenic payload-tank gravimetric efficiency.
% One baseline value is used for the main route comparison.
% Replace with the value selected from your cryotank research.
LH2tankGravEff            = 0.24;

wingLoadingCandidates     = [300 350 400 450 500].';   % kg/m^2
aspectRatioCandidates     = [6 7 8 9].';

propulsionTypes           = ["fuelcell"; "turbine"];

storageRoutes             = ["ALL_GH2"; ...
                             "LH2_PAYLOAD_GH2_FUEL"];

%% ========================================================================
%                       PROPULSION ASSUMPTIONS
% ========================================================================

% Fuel-cell electric
etaFuelCell               = 0.55;
etaInverter               = 0.98;
etaMotor                  = 0.96;
etaPropeller_FC           = 0.85;

% Hydrogen turbine / turboprop
etaTurbineThermal         = 0.40;
etaGearbox                = 0.98;
etaPropeller_Turbine      = 0.85;

installedPowerFactor      = 1.80;

% Technology assumptions for system-level propulsion mass.
specificPower_FC_kWkg       = 1.5;
specificPower_MotorInv_kWkg = 5.0;
specificPower_Turbine_kWkg  = 5.0;

rejectIfPropulsionExceedsDryMass = true;

%% ========================================================================
%                    STORAGE-CONDITIONING COST MODEL
% ========================================================================

% These are scenario inputs, not universal constants.
H2_price_per_kg                 = 4.00;
electricityPrice_per_kWh        = 0.07;

% Approximate energy required to prepare hydrogen for the storage state.
% Replace with project-selected values.
GH2_compressionEnergy_kWhkg     = 3.0;
LH2_liquefactionEnergy_kWhkg    = 10.0;

maintenanceCost_per_flight_hr   = 1500;
remoteOpsCost_per_flight_hr     = 400;
airportHandlingCost_per_mission = 5000;

%% ========================================================================
%                       GEOMETRIC SCREENING
% ========================================================================

maxSpan_m                   = Inf;
maxCruiseCL                 = 1.35;
maxMTOWStallSpeed_kts       = Inf;

%% ========================================================================
%                       TANK-BANK CONFIGURATION
% ========================================================================

% For the best mixed-storage design, generate conceptual bank geometry.
%
% LH2: fewer/larger tanks generally reduce surface-area-to-volume ratio.
LH2_payloadTankCounts       = [2 4 6 8];

% GH2: more tanks are useful for CG management and distributed packaging.
GH2_fuelTankCounts          = 4:4:40;

% Geometric assumptions: cylinder + two hemispherical end caps.
LH2_tankAspectRatio         = 3.0;  % Ltotal/D
GH2_tankAspectRatio         = 4.0;  % Ltotal/D

%% ========================================================================
%                             RESULTS
% ========================================================================

rows = struct([]);

fprintf('\nRunning mixed-storage aircraft sizing trade...\n');

for ir = 1:numel(storageRoutes)

    route = storageRoutes(ir);

    for ip = 1:numel(propulsionTypes)

        propulsionType = propulsionTypes(ip);

        [etaOverall, etaProp] = getPropulsionEfficiency( ...
            propulsionType, ...
            etaFuelCell, etaInverter, etaMotor, etaPropeller_FC, ...
            etaTurbineThermal, etaGearbox, etaPropeller_Turbine);

        for id = 1:numel(dryMassCandidates_kg)

            dryMass_kg = dryMassCandidates_kg(id);

            for iy = 1:numel(payloadCandidates_t)

                deliveredPayload_t = payloadCandidates_t(iy);
                deliveredPayload_kg = deliveredPayload_t*1000;

                % Determine how much payload must be loaded at origin.
                if route == "LH2_PAYLOAD_GH2_FUEL"

                    outboundTime_hr = oneWayRange_nmi/cruiseSpeed_kts;
                    payloadStorageTime_days = ...
                        (preDepartureHold_hr + outboundTime_hr)/24;

                    boiloffFraction = 1 - exp( ...
                        -(LH2_boiloff_percent_per_day/100)* ...
                        payloadStorageTime_days);

                    loadedPayload_kg = ...
                        deliveredPayload_kg/(1-boiloffFraction);

                    payloadBoiloff_kg = ...
                        loadedPayload_kg - deliveredPayload_kg;

                else
                    loadedPayload_kg = deliveredPayload_kg;
                    payloadBoiloff_kg = 0;
                    boiloffFraction = 0;
                end

                for it = 1:numel(GH2tankGravEffCandidates)

                    etaGH2tank = GH2tankGravEffCandidates(it);

                    % Solve mission fuel requirement for this storage route.
                    [mission, missionFeasible, missionReason] = ...
                        solveMissionForStorageRoute( ...
                        route, ...
                        loadedPayload_kg, ...
                        deliveredPayload_kg, ...
                        payloadBoiloff_kg, ...
                        dryMass_kg, ...
                        etaGH2tank, ...
                        LH2tankGravEff, ...
                        oneWayRange_nmi, ...
                        cruiseSpeed_kts, ...
                        loiterSpeed_kts, ...
                        LD_cruise, ...
                        LD_loiter, ...
                        reserveLoiter_min, ...
                        contingencyFraction, ...
                        nonCruiseEnergyAllowance, ...
                        etaOverall, ...
                        LHV_H2_Jkg);

                    for iw = 1:numel(wingLoadingCandidates)

                        WS = wingLoadingCandidates(iw);

                        for ia = 1:numel(aspectRatioCandidates)

                            AR = aspectRatioCandidates(ia);

                            % Initialize row
                            newRow = struct;
                            newRow.StorageRoute = route;
                            newRow.PropulsionType = propulsionType;
                            newRow.DryMass_kg = dryMass_kg;
                            newRow.DeliveredPayload_t = deliveredPayload_t;
                            newRow.LoadedPayload_kg = loadedPayload_kg;
                            newRow.PayloadBoiloff_kg = payloadBoiloff_kg;
                            newRow.GH2TankGravEff = etaGH2tank;
                            newRow.LH2TankGravEff = LH2tankGravEff;
                            newRow.WingLoading_kgm2 = WS;
                            newRow.AspectRatio = AR;
                            newRow.Feasible = false;
                            newRow.FailureReason = missionReason;

                            % Defaults
                            newRow.MTOW_kg = NaN;
                            newRow.GH2FuelReserve_kg = NaN;
                            newRow.GH2TankMass_kg = NaN;
                            newRow.PayloadTankMass_kg = NaN;
                            newRow.TotalTankMass_kg = NaN;
                            newRow.GH2FuelVolume_m3 = NaN;
                            newRow.PayloadVolume_m3 = NaN;
                            newRow.TotalH2Volume_m3 = NaN;
                            newRow.WingArea_m2 = NaN;
                            newRow.Span_m = NaN;
                            newRow.CruiseCL = NaN;
                            newRow.StallSpeed_kts = NaN;
                            newRow.InstalledPower_MW = NaN;
                            newRow.PropulsionMass_kg = NaN;
                            newRow.NominalH2Consumed_kg = NaN;
                            newRow.ConditioningEnergy_kWh = NaN;
                            newRow.NominalCost_USD = NaN;
                            newRow.CostPerTonMile_USD = NaN;
                            newRow.H2BurnPerDeliveredH2 = NaN;

                            if ~missionFeasible
                                rows = [rows; newRow]; %#ok<AGROW>
                                continue
                            end

                            MTOW_kg = mission.takeoffMass_kg;

                            %% ------------------------------------------------
                            % Storage volume
                            %% ------------------------------------------------

                            GH2FuelVolume_m3 = ...
                                mission.totalPropulsionReserveH2_kg / ...
                                (rho_GH2_kgm3*GH2_usable_fraction);

                            if route == "ALL_GH2"

                                payloadVolume_m3 = ...
                                    loadedPayload_kg / ...
                                    (rho_GH2_kgm3*GH2_usable_fraction);

                                payloadTankMass_kg = ...
                                    loadedPayload_kg*(1/etaGH2tank - 1);

                                conditioningEnergy_kWh = ...
                                    (loadedPayload_kg + ...
                                    mission.totalPropulsionReserveH2_kg) * ...
                                    GH2_compressionEnergy_kWhkg;

                            else

                                payloadVolume_m3 = ...
                                    loadedPayload_kg / ...
                                    (rho_LH2_kgm3*LH2_fill_fraction);

                                payloadTankMass_kg = ...
                                    loadedPayload_kg*(1/LH2tankGravEff - 1);

                                conditioningEnergy_kWh = ...
                                    loadedPayload_kg*LH2_liquefactionEnergy_kWhkg + ...
                                    mission.totalPropulsionReserveH2_kg* ...
                                    GH2_compressionEnergy_kWhkg;
                            end

                            totalH2Volume_m3 = ...
                                GH2FuelVolume_m3 + payloadVolume_m3;

                            %% ------------------------------------------------
                            % Wing sizing
                            %% ------------------------------------------------

                            S_m2 = MTOW_kg/WS;
                            b_m = sqrt(AR*S_m2);

                            rhoCruise = isaDensity(cruiseAltitude_ft);
                            V_mps = cruiseSpeed_kts*0.514444;
                            q_Pa = 0.5*rhoCruise*V_mps^2;

                            W_N = MTOW_kg*9.80665;
                            CLcruise = W_N/(q_Pa*S_m2);

                            rhoSL = 1.225;
                            Vs_mps = sqrt( ...
                                2*W_N/(rhoSL*S_m2*CLmax_landing));

                            Vs_kts = Vs_mps/0.514444;

                            %% ------------------------------------------------
                            % Propulsion sizing
                            %% ------------------------------------------------

                            D_N = W_N/LD_cruise;
                            Puseful_W = D_N*V_mps;
                            Pshaft_W = Puseful_W/etaProp;
                            Pinstalled_W = installedPowerFactor*Pshaft_W;

                            if propulsionType == "fuelcell"

                                Pelectric_W = ...
                                    Pinstalled_W/(etaMotor*etaInverter);

                                mFC_kg = ...
                                    (Pelectric_W/1000)/ ...
                                    specificPower_FC_kWkg;

                                mMotorInv_kg = ...
                                    (Pinstalled_W/1000)/ ...
                                    specificPower_MotorInv_kWkg;

                                mPropulsion_kg = mFC_kg + mMotorInv_kg;

                            else

                                mPropulsion_kg = ...
                                    (Pinstalled_W/1000)/ ...
                                    specificPower_Turbine_kWkg;
                            end

                            %% ------------------------------------------------
                            % Cost
                            %% ------------------------------------------------

                            nominalFlightTime_hr = ...
                                2*oneWayRange_nmi/cruiseSpeed_kts;

                            nominalH2Consumed_kg = ...
                                mission.outboundH2_kg + ...
                                mission.returnH2_kg;

                            costConsumedH2 = ...
                                nominalH2Consumed_kg*H2_price_per_kg;

                            conditioningCost = ...
                                conditioningEnergy_kWh* ...
                                electricityPrice_per_kWh;

                            maintenanceCost = ...
                                nominalFlightTime_hr* ...
                                maintenanceCost_per_flight_hr;

                            remoteOpsCost = ...
                                nominalFlightTime_hr* ...
                                remoteOpsCost_per_flight_hr;

                            nominalCost = ...
                                costConsumedH2 + ...
                                conditioningCost + ...
                                maintenanceCost + ...
                                remoteOpsCost + ...
                                airportHandlingCost_per_mission;

                            deliveredTonMiles = ...
                                deliveredPayload_t*oneWayRange_nmi;

                            costPerTonMile = ...
                                nominalCost/deliveredTonMiles;

                            burnPerDelivered = ...
                                nominalH2Consumed_kg/deliveredPayload_kg;

                            %% ------------------------------------------------
                            % Feasibility screening
                            %% ------------------------------------------------

                            feasible = true;
                            reason = "";

                            if b_m > maxSpan_m
                                feasible = false;
                                reason = "Span exceeds limit";

                            elseif CLcruise > maxCruiseCL
                                feasible = false;
                                reason = "Cruise CL exceeds limit";

                            elseif Vs_kts > maxMTOWStallSpeed_kts
                                feasible = false;
                                reason = "Stall speed exceeds limit";

                            elseif rejectIfPropulsionExceedsDryMass && ...
                                    mPropulsion_kg >= dryMass_kg
                                feasible = false;
                                reason = "Propulsion mass >= dry mass";
                            end

                            %% ------------------------------------------------
                            % Save row
                            %% ------------------------------------------------

                            newRow.Feasible = feasible;
                            newRow.FailureReason = reason;
                            newRow.MTOW_kg = MTOW_kg;

                            newRow.GH2FuelReserve_kg = ...
                                mission.totalPropulsionReserveH2_kg;

                            newRow.GH2TankMass_kg = ...
                                mission.GH2FuelTankMass_kg;

                            newRow.PayloadTankMass_kg = ...
                                payloadTankMass_kg;

                            newRow.TotalTankMass_kg = ...
                                mission.GH2FuelTankMass_kg + ...
                                payloadTankMass_kg;

                            newRow.GH2FuelVolume_m3 = GH2FuelVolume_m3;
                            newRow.PayloadVolume_m3 = payloadVolume_m3;
                            newRow.TotalH2Volume_m3 = totalH2Volume_m3;

                            newRow.WingArea_m2 = S_m2;
                            newRow.Span_m = b_m;
                            newRow.CruiseCL = CLcruise;
                            newRow.StallSpeed_kts = Vs_kts;

                            newRow.InstalledPower_MW = ...
                                Pinstalled_W/1e6;

                            newRow.PropulsionMass_kg = ...
                                mPropulsion_kg;

                            newRow.NominalH2Consumed_kg = ...
                                nominalH2Consumed_kg;

                            newRow.ConditioningEnergy_kWh = ...
                                conditioningEnergy_kWh;

                            newRow.NominalCost_USD = nominalCost;
                            newRow.CostPerTonMile_USD = costPerTonMile;
                            newRow.H2BurnPerDeliveredH2 = burnPerDelivered;

                            rows = [rows; newRow]; %#ok<AGROW>
                        end
                    end
                end
            end
        end
    end
end

%% ========================================================================
%                             TABLE OUTPUT
% ========================================================================

Results = struct2table(rows);

FeasibleResults = Results(Results.Feasible,:);

if ~isempty(FeasibleResults)
    FeasibleResults = sortrows( ...
        FeasibleResults, ...
        'CostPerTonMile_USD', ...
        'ascend');
end

writetable(Results, ...
    'MixedStorage_Results_All.csv');

writetable(FeasibleResults, ...
    'MixedStorage_Results_Feasible.csv');

%% ========================================================================
%                STORAGE-ROUTE COMPARISON AT 50 t DRY
% ========================================================================

Comparison50t = table;

if ~isempty(FeasibleResults)

    mask50 = FeasibleResults.DryMass_kg == 50000;

    F50 = FeasibleResults(mask50,:);

    bestRows = table;

    for ir = 1:numel(storageRoutes)

        route = storageRoutes(ir);

        for ip = 1:numel(propulsionTypes)

            prop = propulsionTypes(ip);

            for iy = 1:numel(payloadCandidates_t)

                p = payloadCandidates_t(iy);

                for it = 1:numel(GH2tankGravEffCandidates)

                    e = GH2tankGravEffCandidates(it);

                    mask = ...
                        F50.StorageRoute == route & ...
                        F50.PropulsionType == prop & ...
                        F50.DeliveredPayload_t == p & ...
                        abs(F50.GH2TankGravEff-e) < 1e-12;

                    sub = F50(mask,:);

                    if ~isempty(sub)
                        [~,imin] = min(sub.CostPerTonMile_USD);
                        bestRows = [bestRows; sub(imin,:)]; %#ok<AGROW>
                    end
                end
            end
        end
    end

    Comparison50t = bestRows;

    writetable(Comparison50t, ...
        'Storage_Route_Comparison_50tDry.csv');
end

%% ========================================================================
%            FIND BEST MIXED-STORAGE DESIGN AND SIZE TANK BANKS
% ========================================================================

MixedFeasible = FeasibleResults( ...
    FeasibleResults.StorageRoute == "LH2_PAYLOAD_GH2_FUEL", :);

if ~isempty(MixedFeasible)

    bestMixed = MixedFeasible(1,:);

    fprintf('\n===============================================================\n');
    fprintf(' BEST MIXED-STORAGE DESIGN FROM CURRENT ASSUMPTIONS\n');
    fprintf('===============================================================\n');

    displayColumns = { ...
        'PropulsionType', ...
        'DryMass_kg', ...
        'DeliveredPayload_t', ...
        'GH2TankGravEff', ...
        'LH2TankGravEff', ...
        'MTOW_kg', ...
        'WingArea_m2', ...
        'Span_m', ...
        'InstalledPower_MW', ...
        'GH2FuelReserve_kg', ...
        'GH2FuelVolume_m3', ...
        'PayloadVolume_m3', ...
        'TotalTankMass_kg', ...
        'CostPerTonMile_USD'};

    disp(bestMixed(:,displayColumns));

    %% Payload LH2 tank-bank candidates

    LH2Bank = sizeTankBank( ...
        bestMixed.LoadedPayload_kg, ...
        rho_LH2_kgm3, ...
        LH2_fill_fraction, ...
        LH2_payloadTankCounts, ...
        LH2_tankAspectRatio, ...
        "LH2_PAYLOAD");

    %% Propulsion GH2 tank-bank candidates

    GH2Bank = sizeTankBank( ...
        bestMixed.GH2FuelReserve_kg, ...
        rho_GH2_kgm3, ...
        GH2_usable_fraction, ...
        GH2_fuelTankCounts, ...
        GH2_tankAspectRatio, ...
        "GH2_FUEL");

    TankBankCandidates = [LH2Bank; GH2Bank];

    writetable(TankBankCandidates, ...
        'Best_Mixed_Storage_Tank_Banks.csv');

    fprintf('\nCONCEPTUAL TANK-BANK OPTIONS\n');
    disp(TankBankCandidates);

end

%% ========================================================================
%                              PLOTS
% ========================================================================

if ~isempty(Comparison50t)

    % Compare minimum MTOW vs payload for each storage route
    figure;
    hold on;
    grid on;

    for ir = 1:numel(storageRoutes)

        route = storageRoutes(ir);

        y = nan(size(payloadCandidates_t));

        for iy = 1:numel(payloadCandidates_t)

            p = payloadCandidates_t(iy);

            mask = ...
                Comparison50t.StorageRoute == route & ...
                Comparison50t.PropulsionType == "fuelcell" & ...
                Comparison50t.DeliveredPayload_t == p;

            sub = Comparison50t(mask,:);

            if ~isempty(sub)
                y(iy) = min(sub.MTOW_kg)/1000;
            end
        end

        plot(payloadCandidates_t,y,'-o', ...
            'DisplayName',char(route), ...
            'LineWidth',1.2);
    end

    xlabel('Delivered H_2 Payload (t)');
    ylabel('Minimum MTOW (t)');
    title('50 t Dry Aircraft: Storage Route MTOW Comparison');
    legend('Location','best');


    % Compare payload storage volume only
    figure;
    hold on;
    grid on;

    for ir = 1:numel(storageRoutes)

        route = storageRoutes(ir);

        y = nan(size(payloadCandidates_t));

        for iy = 1:numel(payloadCandidates_t)

            p = payloadCandidates_t(iy);

            mask = ...
                Comparison50t.StorageRoute == route & ...
                Comparison50t.PropulsionType == "fuelcell" & ...
                Comparison50t.DeliveredPayload_t == p;

            sub = Comparison50t(mask,:);

            if ~isempty(sub)
                y(iy) = min(sub.PayloadVolume_m3);
            end
        end

        plot(payloadCandidates_t,y,'-o', ...
            'DisplayName',char(route), ...
            'LineWidth',1.2);
    end

    xlabel('Delivered H_2 Payload (t)');
    ylabel('Payload Storage Internal Volume (m^3)');
    title('GH_2 vs LH_2 Payload Storage Volume');
    legend('Location','best');


    % Compare cost
    figure;
    hold on;
    grid on;

    for ir = 1:numel(storageRoutes)

        route = storageRoutes(ir);

        y = nan(size(payloadCandidates_t));

        for iy = 1:numel(payloadCandidates_t)

            p = payloadCandidates_t(iy);

            mask = ...
                Comparison50t.StorageRoute == route & ...
                Comparison50t.PropulsionType == "fuelcell" & ...
                Comparison50t.DeliveredPayload_t == p;

            sub = Comparison50t(mask,:);

            if ~isempty(sub)
                y(iy) = min(sub.CostPerTonMile_USD);
            end
        end

        plot(payloadCandidates_t,y,'-o', ...
            'DisplayName',char(route), ...
            'LineWidth',1.2);
    end

    xlabel('Delivered H_2 Payload (t)');
    ylabel('Minimum Cost ($/delivered ton-nmi)');
    title('50 t Dry Aircraft: Storage Route Cost Comparison');
    legend('Location','best');
end

%% ========================================================================
%                         COMMAND-WINDOW SUMMARY
% ========================================================================

fprintf('\n===============================================================\n');
fprintf(' MIXED STORAGE TRADE COMPLETE\n');
fprintf('===============================================================\n');
fprintf('Files written:\n');
fprintf('  MixedStorage_Results_All.csv\n');
fprintf('  MixedStorage_Results_Feasible.csv\n');
fprintf('  Storage_Route_Comparison_50tDry.csv\n');
fprintf('  Best_Mixed_Storage_Tank_Banks.csv (if mixed route feasible)\n');

fprintf('\nMain storage assumptions:\n');
fprintf('  GH2 density:                    %.2f kg/m^3\n',rho_GH2_kgm3);
fprintf('  LH2 density:                    %.2f kg/m^3\n',rho_LH2_kgm3);
fprintf('  LH2 cryotank grav. efficiency: %.1f %%\n',100*LH2tankGravEff);
fprintf('  LH2 boil-off assumption:       %.3f %%/day\n', ...
    LH2_boiloff_percent_per_day);
fprintf('  GH2 compression energy:        %.2f kWh/kg\n', ...
    GH2_compressionEnergy_kWhkg);
fprintf('  LH2 liquefaction energy:       %.2f kWh/kg\n', ...
    LH2_liquefactionEnergy_kWhkg);

fprintf('\nIMPORTANT:\n');
fprintf(['The mixed route separates the payload cryotanks from the GH2 fuel\n' ...
         'tanks. For CG control, locate LH2 payload tanks symmetrically as\n' ...
         'close as practical to the design CG, and place GH2 fuel tanks in\n' ...
         'matched left/right + fore/aft banks with controlled draw order.\n']);
fprintf('===============================================================\n');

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


function [mission,feasible,reason] = solveMissionForStorageRoute( ...
    route, ...
    loadedPayload_kg, ...
    deliveredPayload_kg, ...
    payloadBoiloff_kg, ...
    dryMass_kg, ...
    etaGH2tank, ...
    etaLH2tank, ...
    oneWayRange_nmi, ...
    cruiseSpeed_kts, ...
    loiterSpeed_kts, ...
    LDcruise, ...
    LDloiter, ...
    reserveLoiter_min, ...
    contingencyFraction, ...
    nonCruiseAllowance, ...
    etaOverall, ...
    LHV)

    mission = struct;
    feasible = false;
    reason = "";

    if etaGH2tank <= 0 || etaGH2tank >= 1
        reason = "Invalid GH2 tank gravimetric efficiency";
        return
    end

    R_eff_nmi = oneWayRange_nmi*(1+nonCruiseAllowance);

    residual = @(fuelLoaded_kg) routeResidual( ...
        fuelLoaded_kg, ...
        route, ...
        loadedPayload_kg, ...
        deliveredPayload_kg, ...
        payloadBoiloff_kg, ...
        dryMass_kg, ...
        etaGH2tank, ...
        etaLH2tank, ...
        R_eff_nmi, ...
        LDcruise, ...
        loiterSpeed_kts, ...
        LDloiter, ...
        reserveLoiter_min, ...
        contingencyFraction, ...
        etaOverall, ...
        LHV);

    lower = 0;
    upper = max(deliveredPayload_kg,5000);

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

        d = evaluateRouteMission( ...
            fuelLoaded_kg, ...
            route, ...
            loadedPayload_kg, ...
            deliveredPayload_kg, ...
            payloadBoiloff_kg, ...
            dryMass_kg, ...
            etaGH2tank, ...
            etaLH2tank, ...
            R_eff_nmi, ...
            LDcruise, ...
            loiterSpeed_kts, ...
            LDloiter, ...
            reserveLoiter_min, ...
            contingencyFraction, ...
            etaOverall, ...
            LHV);

        mission = d;
        mission.totalPropulsionReserveH2_kg = fuelLoaded_kg;

        feasible = true;

    catch
        reason = "Numerical mission solution failed";
    end
end


function F = routeResidual( ...
    fuelLoaded_kg, ...
    route, ...
    loadedPayload_kg, ...
    deliveredPayload_kg, ...
    payloadBoiloff_kg, ...
    dryMass_kg, ...
    etaGH2tank, ...
    etaLH2tank, ...
    R_eff_nmi, ...
    LDcruise, ...
    loiterSpeed_kts, ...
    LDloiter, ...
    reserveLoiter_min, ...
    contingencyFraction, ...
    etaOverall, ...
    LHV)

    d = evaluateRouteMission( ...
        fuelLoaded_kg, ...
        route, ...
        loadedPayload_kg, ...
        deliveredPayload_kg, ...
        payloadBoiloff_kg, ...
        dryMass_kg, ...
        etaGH2tank, ...
        etaLH2tank, ...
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

    F = fuelLoaded_kg-requiredFuel;
end


function d = evaluateRouteMission( ...
    fuelLoaded_kg, ...
    route, ...
    loadedPayload_kg, ...
    deliveredPayload_kg, ...
    payloadBoiloff_kg, ...
    dryMass_kg, ...
    etaGH2tank, ...
    etaLH2tank, ...
    R_eff_nmi, ...
    LDcruise, ...
    loiterSpeed_kts, ...
    LDloiter, ...
    reserveLoiter_min, ...
    contingencyFraction, ...
    etaOverall, ...
    LHV)

    % GH2 propulsion/reserve tank mass
    GH2FuelTankMass_kg = ...
        fuelLoaded_kg*(1/etaGH2tank - 1);

    % Payload tank mass depends on storage route
    if route == "ALL_GH2"

        payloadTankMass_kg = ...
            loadedPayload_kg*(1/etaGH2tank - 1);

    elseif route == "LH2_PAYLOAD_GH2_FUEL"

        payloadTankMass_kg = ...
            loadedPayload_kg*(1/etaLH2tank - 1);

    else
        error('Unknown storage route.');
    end

    takeoffMass_kg = ...
        dryMass_kg + ...
        GH2FuelTankMass_kg + ...
        payloadTankMass_kg + ...
        fuelLoaded_kg + ...
        loadedPayload_kg;

    % Outbound propulsion burn.
    [outboundH2_kg,massAfterOutbound_kg] = ...
        cruiseRangeBurn( ...
        takeoffMass_kg, ...
        R_eff_nmi, ...
        LDcruise, ...
        etaOverall, ...
        LHV);

    % The current model approximates boil-off as occurring before delivery.
    % Payload boil-off leaves the aircraft; delivered payload is unloaded.
    massAfterPayloadDelivery_kg = ...
        massAfterOutbound_kg - ...
        deliveredPayload_kg - ...
        payloadBoiloff_kg;

    if massAfterPayloadDelivery_kg <= 0
        error('Nonphysical mass after payload delivery.');
    end

    [returnH2_kg,massAfterReturn_kg] = ...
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

    d.GH2FuelTankMass_kg = GH2FuelTankMass_kg;
    d.payloadTankMass_kg = payloadTankMass_kg;

    d.takeoffMass_kg = takeoffMass_kg;
    d.massAfterOutbound_kg = massAfterOutbound_kg;
    d.massAfterPayloadDelivery_kg = massAfterPayloadDelivery_kg;
    d.massAfterReturn_kg = massAfterReturn_kg;
end


function [burn_kg,finalMass_kg] = cruiseRangeBurn( ...
    initialMass_kg,range_nmi,LD,etaOverall,LHV)

    g = 9.80665;
    R_m = range_nmi*1852;

    exponent = ...
        -g*R_m/(LD*etaOverall*LHV);

    finalMass_kg = ...
        initialMass_kg*exp(exponent);

    burn_kg = ...
        initialMass_kg-finalMass_kg;
end


function burn_kg = loiterTimeBurn( ...
    initialMass_kg,time_min,speed_kts,LD,etaOverall,LHV)

    g = 9.80665;
    V_mps = speed_kts*0.514444;
    t_s = time_min*60;

    exponent = ...
        -g*V_mps*t_s/(LD*etaOverall*LHV);

    finalMass_kg = ...
        initialMass_kg*exp(exponent);

    burn_kg = ...
        initialMass_kg-finalMass_kg;
end


function rho = isaDensity(altitude_ft)

    h = altitude_ft*0.3048;

    T0 = 288.15;
    p0 = 101325;
    g = 9.80665;
    R = 287.05287;
    L = 0.0065;

    if h <= 11000

        T = T0-L*h;
        p = p0*(T/T0)^(g/(R*L));
        rho = p/(R*T);

    else

        T11 = T0-L*11000;
        p11 = p0*(T11/T0)^(g/(R*L));

        T = T11;
        p = p11*exp(-g*(h-11000)/(R*T));

        rho = p/(R*T);
    end
end


function T = sizeTankBank( ...
    usableH2_kg, ...
    density_kgm3, ...
    usableVolumeFraction, ...
    tankCounts, ...
    aspectRatio, ...
    bankName)

% Cylinder + hemispherical end caps.
%
% Vtank = pi*r^2*Lcyl + 4/3*pi*r^3
%
% aspectRatio = Ltotal/D
%
% Lcyl = 2*r*(AR-1)
%
% Vtank = pi*r^3*(2*AR - 2/3)

    totalRequiredVolume_m3 = ...
        usableH2_kg/(density_kgm3*usableVolumeFraction);

    n = numel(tankCounts);

    Bank = strings(n,1);
    NTanks = zeros(n,1);
    H2Each_kg = zeros(n,1);
    InternalVolumeEach_m3 = zeros(n,1);
    InternalDiameter_m = zeros(n,1);
    CylindricalLength_m = zeros(n,1);
    TotalInternalLength_m = zeros(n,1);

    for i = 1:n

        N = tankCounts(i);
        Veach = totalRequiredVolume_m3/N;

        r = ...
            (Veach/(pi*(2*aspectRatio - 2/3)))^(1/3);

        D = 2*r;
        Ltotal = 2*r*aspectRatio;
        Lcyl = max(0,Ltotal-D);

        Bank(i) = bankName;
        NTanks(i) = N;
        H2Each_kg(i) = usableH2_kg/N;
        InternalVolumeEach_m3(i) = Veach;
        InternalDiameter_m(i) = D;
        CylindricalLength_m(i) = Lcyl;
        TotalInternalLength_m(i) = Ltotal;
    end

    T = table( ...
        Bank, ...
        NTanks, ...
        H2Each_kg, ...
        InternalVolumeEach_m3, ...
        InternalDiameter_m, ...
        CylindricalLength_m, ...
        TotalInternalLength_m);
end
