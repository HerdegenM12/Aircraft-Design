%% H2_Aircraft_Sizing_Trade_V3_AllLH2_FuelCell_DuctedFan.m
% AEE 468 - Long-Range Hydrogen Transport UAV
%
% BASELINE ARCHITECTURE IN THIS VERSION
% -------------------------------------
%   * UAV / blended-wing-body conceptual aircraft
%   * ALL onboard hydrogen stored as cryogenic liquid hydrogen (LH2)
%   * LH2 serves BOTH:
%         1) deliverable payload
%         2) propulsion + reserve fuel
%   * Propulsion:
%         LH2 -> vaporizer -> PEM fuel cell -> inverter -> motor
%             -> electric ducted fan
%   * No separate 300-bar GH2 propulsion tanks
%   * Payload LH2 tanks and propulsion/reserve LH2 tanks are treated as
%     separate logical tank banks so they can be arranged around the CG.
%
% IMPORTANT RFP NOTE
% ------------------
% The original AEE 468 RFP specifies ~300 bar Type V pressure-vessel
% storage. An all-LH2 architecture is therefore an ALTERNATE STORAGE ROUTE
% unless your instructor approves this requirement change.
%
% PURPOSE
% -------
% This script performs an aircraft-level sizing sweep and calculates:
%   - outbound propulsion LH2
%   - return propulsion LH2 after payload delivery
%   - contingency + emergency reserve LH2
%   - total LH2 loaded at origin
%   - payload and propulsion cryotank masses
%   - payload and propulsion tank volumes
%   - MTOW
%   - wing area, span, cruise CL, stall speed
%   - cruise and installed electric ducted-fan power
%   - estimated propulsion-system mass
%   - first-pass operating cost per delivered ton-nmi
%
% It also generates candidate sizes for separate:
%   - LH2 payload tanks
%   - LH2 propulsion/reserve tanks
%
% CG DESIGN INTENT
% ----------------
% Payload tank centroids should be placed close to the aircraft design CG.
% Propulsion tanks should be installed in matched left/right and fore/aft
% groups and depleted symmetrically.
%
% LIMITATIONS
% -----------
% Conceptual model only. It does NOT yet include:
%   - detailed cryotank composite/metal structural analysis
%   - insulation thickness and thermal bridges
%   - tank pressure evolution
%   - detailed vent / zero-boil-off hardware
%   - structural BWB weight model
%   - detailed drag polar
%   - takeoff field-length sizing
%   - electric distribution cable/bus sizing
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

LD_cruise                = 24;       % preliminary fixed value
LD_loiter                = 20;
CLmax_landing            = 2.2;

% Approximate takeoff/climb/descent/maneuver allowance.
nonCruiseEnergyAllowance = 0.05;

% Reserve assumptions.
reserveLoiter_min        = 60;
contingencyFraction      = 0.05;

%% ========================================================================
%                       LIQUID HYDROGEN PROPERTIES
% ========================================================================

rho_LH2_kgm3             = 70.8;     % near normal boiling point
LH2_fillFraction         = 0.95;     % ullage / operating margin
LHV_H2_Jkg               = 120e6;

% Optional conservative boil-off assumptions.
%
% Set both to zero for a zero-vent / active-management baseline.
payloadBoiloff_pct_day   = 0.00;
fuelBoiloff_pct_day      = 0.00;

preDepartureHold_hr      = 2.0;

%% ========================================================================
%                       DESIGN TRADE VARIABLES
% ========================================================================

% Dry aircraft mass EXCLUDES:
%   - stored LH2
%   - LH2 tanks
%
% Dry mass SHOULD include:
%   - airframe/structure
%   - landing gear
%   - avionics/UAV systems
%   - fuel cells
%   - electric motors/inverters
%   - ducted fans
%   - thermal-management equipment
%   - plumbing and other aircraft systems
%
% The propulsion-mass calculation later is used as a consistency check;
% it is NOT added again to MTOW.
dryMassCandidates_kg     = (40000:10000:120000).';

payloadCandidates_t      = [10 15 20 25].';

% Separate cryotank gravimetric-efficiency assumptions are allowed because
% the payload tanks and smaller propulsion tanks may not have identical
% mass fractions.
%
% etaTank = m_H2 / (m_H2 + m_tank)
%
% These are TECHNOLOGY ASSUMPTIONS. Replace with researched values.
payloadTankEffCandidates = [0.18 0.20 0.22 0.24 0.26 0.28 0.30].';
fuelTankGravEff          = 0.22;

wingLoadingCandidates    = [300 350 400 450 500].';   % kg/m^2
aspectRatioCandidates    = [6 7 8 9].';

%% ========================================================================
%                    FUEL-CELL + DUCTED-FAN SYSTEM
% ========================================================================

etaFuelCell              = 0.55;
etaInverter              = 0.98;
etaMotor                 = 0.96;

% Ducted-fan propulsive efficiency.
% Replace with your selected fan/BLI design value later.
etaDuctedFan             = 0.78;

% LH2 vaporization / conditioning efficiency.
% Waste heat from the fuel-cell system may eventually be integrated here.
etaFuelConditioning      = 0.99;

etaOverall = ...
    etaFuelConditioning * ...
    etaFuelCell * ...
    etaInverter * ...
    etaMotor * ...
    etaDuctedFan;

% Installed power margin above start-of-cruise shaft/fan power.
installedPowerFactor     = 1.80;

% SYSTEM-LEVEL specific-power assumptions for feasibility checking only.
% Replace with researched values.
specificPower_FC_kWkg          = 1.5;
specificPower_MotorInvFan_kWkg = 4.0;

rejectIfPropulsionExceedsDryMass = true;

%% ========================================================================
%                       OPERATING COST ASSUMPTIONS
% ========================================================================

% Scenario assumptions - replace with your selected cost basis.
H2_price_per_kg                 = 4.00;
electricityPrice_per_kWh        = 0.07;

% Approximate liquefaction energy required for hydrogen loaded as LH2.
LH2_liquefactionEnergy_kWhkg    = 10.0;

maintenanceCost_per_flight_hr   = 1500;
remoteOpsCost_per_flight_hr     = 400;
airportHandlingCost_per_mission = 5000;

%% ========================================================================
%                         GEOMETRIC SCREENING
% ========================================================================

maxSpan_m                   = Inf;
maxCruiseCL                 = 1.35;
maxMTOWStallSpeed_kts       = Inf;

%% ========================================================================
%                    CRYOGENIC TANK-BANK CANDIDATES
% ========================================================================

% Fewer/larger tanks are favored for LH2 to reduce surface-area/volume.
% Even numbers support symmetric placement.
payloadTankCountCandidates  = [2 4 6 8];
fuelTankCountCandidates     = [2 4 6 8];

% Cylinder + two hemispherical end caps.
% ARtank = total tank length / diameter.
payloadTankAspectRatio      = 3.0;
fuelTankAspectRatio         = 3.5;

%% ========================================================================
%                       RESULT STORAGE
% ========================================================================

rows = struct([]);

fprintf('\nRunning all-LH2 fuel-cell ducted-fan sizing trade...\n');

%% ========================================================================
%                          MAIN DESIGN LOOP
% ========================================================================

for id = 1:numel(dryMassCandidates_kg)

    dryMass_kg = dryMassCandidates_kg(id);

    for iy = 1:numel(payloadCandidates_t)

        deliveredPayload_t = payloadCandidates_t(iy);
        deliveredPayload_kg = deliveredPayload_t*1000;

        % Payload must remain onboard until destination.
        outboundTime_hr = oneWayRange_nmi/cruiseSpeed_kts;
        payloadStorageTime_days = ...
            (preDepartureHold_hr + outboundTime_hr)/24;

        payloadBoiloffFraction = ...
            1 - exp(-(payloadBoiloff_pct_day/100)* ...
            payloadStorageTime_days);

        loadedPayloadLH2_kg = ...
            deliveredPayload_kg/(1-payloadBoiloffFraction);

        payloadBoiloff_kg = ...
            loadedPayloadLH2_kg - deliveredPayload_kg;

        for ie = 1:numel(payloadTankEffCandidates)

            etaPayloadTank = payloadTankEffCandidates(ie);

            % Mission fuel remains onboard for portions of the complete
            % round trip. Use round-trip time for a conservative boil-off
            % margin on the propulsion/reserve bank.
            roundTripTime_hr = ...
                2*oneWayRange_nmi/cruiseSpeed_kts + ...
                preDepartureHold_hr;

            fuelStorageTime_days = roundTripTime_hr/24;

            fuelBoiloffFraction = ...
                1 - exp(-(fuelBoiloff_pct_day/100)* ...
                fuelStorageTime_days);

            [mission, missionFeasible, missionReason] = ...
                solveAllLH2Mission( ...
                loadedPayloadLH2_kg, ...
                deliveredPayload_kg, ...
                payloadBoiloff_kg, ...
                dryMass_kg, ...
                etaPayloadTank, ...
                fuelTankGravEff, ...
                fuelBoiloffFraction, ...
                oneWayRange_nmi, ...
                LD_cruise, ...
                loiterSpeed_kts, ...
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

                    newRow = struct;

                    newRow.DryMass_kg = dryMass_kg;
                    newRow.DeliveredPayload_t = deliveredPayload_t;
                    newRow.PayloadTankGravEff = etaPayloadTank;
                    newRow.FuelTankGravEff = fuelTankGravEff;
                    newRow.WingLoading_kgm2 = WS;
                    newRow.AspectRatio = AR;

                    newRow.Feasible = false;
                    newRow.FailureReason = missionReason;

                    newRow.OverallH2Efficiency = etaOverall;

                    newRow.PayloadLH2Loaded_kg = loadedPayloadLH2_kg;
                    newRow.PayloadBoiloff_kg = payloadBoiloff_kg;

                    newRow.OutboundLH2Burn_kg = NaN;
                    newRow.ReturnLH2Burn_kg = NaN;
                    newRow.ReserveLH2_kg = NaN;

                    newRow.MissionLH2Loaded_kg = NaN;
                    newRow.TotalLH2AtOrigin_kg = NaN;

                    newRow.PayloadTankMass_kg = NaN;
                    newRow.FuelTankMass_kg = NaN;
                    newRow.TotalTankMass_kg = NaN;

                    newRow.PayloadTankVolume_m3 = NaN;
                    newRow.FuelTankVolume_m3 = NaN;
                    newRow.TotalTankVolume_m3 = NaN;

                    newRow.MTOW_kg = NaN;
                    newRow.WingArea_m2 = NaN;
                    newRow.Span_m = NaN;
                    newRow.MeanChord_m = NaN;
                    newRow.CruiseCL = NaN;
                    newRow.StallSpeed_kts = NaN;

                    newRow.CruiseUsefulPower_MW = NaN;
                    newRow.CruiseFanPower_MW = NaN;
                    newRow.InstalledPower_MW = NaN;
                    newRow.PropulsionMass_kg = NaN;
                    newRow.PropulsionFractionDry = NaN;

                    newRow.NominalH2Consumed_kg = NaN;
                    newRow.LiquefactionEnergy_kWh = NaN;
                    newRow.NominalOperatingCost_USD = NaN;
                    newRow.CostPerTonMile_USD = NaN;
                    newRow.H2BurnPerDeliveredH2 = NaN;

                    if ~missionFeasible
                        rows(end+1) = newRow; %#ok<SAGROW>
                        continue
                    end

                    %% ----------------------------------------------------
                    % Tank volume
                    %% ----------------------------------------------------

                    payloadTankVolume_m3 = ...
                        loadedPayloadLH2_kg / ...
                        (rho_LH2_kgm3*LH2_fillFraction);

                    fuelTankVolume_m3 = ...
                        mission.missionLH2Loaded_kg / ...
                        (rho_LH2_kgm3*LH2_fillFraction);

                    totalTankVolume_m3 = ...
                        payloadTankVolume_m3 + ...
                        fuelTankVolume_m3;

                    %% ----------------------------------------------------
                    % Aircraft wing sizing
                    %% ----------------------------------------------------

                    MTOW_kg = mission.takeoffMass_kg;

                    S_m2 = MTOW_kg/WS;
                    b_m = sqrt(AR*S_m2);
                    cbar_m = S_m2/b_m;

                    rhoCruise = isaDensity(cruiseAltitude_ft);
                    V_mps = cruiseSpeed_kts*0.514444;
                    q_Pa = 0.5*rhoCruise*V_mps^2;

                    W_N = MTOW_kg*9.80665;

                    CLcruise = W_N/(q_Pa*S_m2);

                    rhoSL = 1.225;

                    Vs_mps = sqrt( ...
                        2*W_N/(rhoSL*S_m2*CLmax_landing));

                    Vs_kts = Vs_mps/0.514444;

                    %% ----------------------------------------------------
                    % Electric ducted-fan propulsion sizing
                    %% ----------------------------------------------------

                    D_N = W_N/LD_cruise;

                    % Useful aircraft thrust power.
                    Puseful_W = D_N*V_mps;

                    % Mechanical fan-shaft power.
                    Pfan_W = Puseful_W/etaDuctedFan;

                    Pinstalled_W = ...
                        installedPowerFactor*Pfan_W;

                    % Electrical power from fuel-cell system required for
                    % installed fan power.
                    Pelectric_W = ...
                        Pinstalled_W/(etaMotor*etaInverter);

                    mFC_kg = ...
                        (Pelectric_W/1000)/specificPower_FC_kWkg;

                    mMotorFan_kg = ...
                        (Pinstalled_W/1000)/ ...
                        specificPower_MotorInvFan_kWkg;

                    mPropulsion_kg = ...
                        mFC_kg + mMotorFan_kg;

                    propFracDry = ...
                        mPropulsion_kg/dryMass_kg;

                    %% ----------------------------------------------------
                    % Cost model
                    %% ----------------------------------------------------

                    nominalFlightTime_hr = ...
                        2*oneWayRange_nmi/cruiseSpeed_kts;

                    nominalH2Consumed_kg = ...
                        mission.outboundH2_kg + ...
                        mission.returnH2_kg;

                    % H2 used as propulsion fuel.
                    costFuelH2 = ...
                        nominalH2Consumed_kg*H2_price_per_kg;

                    % Any unrecovered boil-off is a transport loss.
                    boiloffLoss_kg = ...
                        payloadBoiloff_kg + ...
                        mission.fuelBoiloffLoaded_kg;

                    costBoiloff = ...
                        boiloffLoss_kg*H2_price_per_kg;

                    % All LH2 loaded at origin must be liquefied.
                    liquefactionEnergy_kWh = ...
                        mission.totalLH2AtOrigin_kg * ...
                        LH2_liquefactionEnergy_kWhkg;

                    liquefactionCost = ...
                        liquefactionEnergy_kWh * ...
                        electricityPrice_per_kWh;

                    maintenanceCost = ...
                        nominalFlightTime_hr* ...
                        maintenanceCost_per_flight_hr;

                    remoteOpsCost = ...
                        nominalFlightTime_hr* ...
                        remoteOpsCost_per_flight_hr;

                    nominalCost = ...
                        costFuelH2 + ...
                        costBoiloff + ...
                        liquefactionCost + ...
                        maintenanceCost + ...
                        remoteOpsCost + ...
                        airportHandlingCost_per_mission;

                    deliveredTonMiles = ...
                        deliveredPayload_t*oneWayRange_nmi;

                    costPerTonMile = ...
                        nominalCost/deliveredTonMiles;

                    burnPerDelivered = ...
                        nominalH2Consumed_kg/deliveredPayload_kg;

                    %% ----------------------------------------------------
                    % Feasibility screening
                    %% ----------------------------------------------------

                    feasible = true;
                    reason = "";

                    if b_m > maxSpan_m

                        feasible = false;
                        reason = "Span exceeds selected limit";

                    elseif CLcruise > maxCruiseCL

                        feasible = false;
                        reason = "Cruise CL exceeds selected limit";

                    elseif Vs_kts > maxMTOWStallSpeed_kts

                        feasible = false;
                        reason = "Stall speed exceeds selected limit";

                    elseif rejectIfPropulsionExceedsDryMass && ...
                            mPropulsion_kg >= dryMass_kg

                        feasible = false;
                        reason = "Propulsion mass >= assumed dry mass";
                    end

                    %% ----------------------------------------------------
                    % Save row
                    %% ----------------------------------------------------

                    newRow.Feasible = feasible;
                    newRow.FailureReason = reason;

                    newRow.OutboundLH2Burn_kg = ...
                        mission.outboundH2_kg;

                    newRow.ReturnLH2Burn_kg = ...
                        mission.returnH2_kg;

                    newRow.ReserveLH2_kg = ...
                        mission.contingencyH2_kg + ...
                        mission.loiterReserveH2_kg;

                    newRow.MissionLH2Loaded_kg = ...
                        mission.missionLH2Loaded_kg;

                    newRow.TotalLH2AtOrigin_kg = ...
                        mission.totalLH2AtOrigin_kg;

                    newRow.PayloadTankMass_kg = ...
                        mission.payloadTankMass_kg;

                    newRow.FuelTankMass_kg = ...
                        mission.fuelTankMass_kg;

                    newRow.TotalTankMass_kg = ...
                        mission.payloadTankMass_kg + ...
                        mission.fuelTankMass_kg;

                    newRow.PayloadTankVolume_m3 = ...
                        payloadTankVolume_m3;

                    newRow.FuelTankVolume_m3 = ...
                        fuelTankVolume_m3;

                    newRow.TotalTankVolume_m3 = ...
                        totalTankVolume_m3;

                    newRow.MTOW_kg = MTOW_kg;
                    newRow.WingArea_m2 = S_m2;
                    newRow.Span_m = b_m;
                    newRow.MeanChord_m = cbar_m;
                    newRow.CruiseCL = CLcruise;
                    newRow.StallSpeed_kts = Vs_kts;

                    newRow.CruiseUsefulPower_MW = ...
                        Puseful_W/1e6;

                    newRow.CruiseFanPower_MW = ...
                        Pfan_W/1e6;

                    newRow.InstalledPower_MW = ...
                        Pinstalled_W/1e6;

                    newRow.PropulsionMass_kg = ...
                        mPropulsion_kg;

                    newRow.PropulsionFractionDry = ...
                        propFracDry;

                    newRow.NominalH2Consumed_kg = ...
                        nominalH2Consumed_kg;

                    newRow.LiquefactionEnergy_kWh = ...
                        liquefactionEnergy_kWh;

                    newRow.NominalOperatingCost_USD = ...
                        nominalCost;

                    newRow.CostPerTonMile_USD = ...
                        costPerTonMile;

                    newRow.H2BurnPerDeliveredH2 = ...
                        burnPerDelivered;

                    rows = [rows; newRow];
                end
            end
        end
    end
end

%% ========================================================================
%                         CREATE RESULT TABLES
% ========================================================================

Results = struct2table(rows);

FeasibleResults = Results(Results.Feasible,:);

if isempty(FeasibleResults)

    warning(['No feasible designs were found under the current ' ...
             'assumptions.']);

else

    FeasibleResults = ...
        sortrows(FeasibleResults, ...
        'CostPerTonMile_USD','ascend');
end

writetable(Results, ...
    'AllLH2_Results_All.csv');

writetable(FeasibleResults, ...
    'AllLH2_Results_Feasible.csv');

%% ========================================================================
%                 BEST DESIGN BY PAYLOAD-TANK EFFICIENCY
% ========================================================================

BestByTankEfficiency = table;

if ~isempty(FeasibleResults)

    bestRows = table;

    for ie = 1:numel(payloadTankEffCandidates)

        etaPayloadTank = payloadTankEffCandidates(ie);

        mask = ...
            abs(FeasibleResults.PayloadTankGravEff - ...
            etaPayloadTank) < 1e-12;

        sub = FeasibleResults(mask,:);

        if ~isempty(sub)

            [~,imin] = min(sub.CostPerTonMile_USD);

            bestRows = [bestRows; sub(imin,:)]; %#ok<AGROW>
        end
    end

    BestByTankEfficiency = bestRows;

    writetable(BestByTankEfficiency, ...
        'AllLH2_Best_By_Tank_Efficiency.csv');
end

%% ========================================================================
%                 BEST DESIGNS AT 50,000 kg DRY MASS
% ========================================================================

Best50tDry = table;

if ~isempty(FeasibleResults)

    sub50 = FeasibleResults( ...
        FeasibleResults.DryMass_kg == 50000,:);

    if ~isempty(sub50)

        sub50 = sortrows( ...
            sub50,'CostPerTonMile_USD','ascend');

        Best50tDry = ...
            sub50(1:min(30,height(sub50)),:);

        writetable(Best50tDry, ...
            'AllLH2_Best_50000kg_Dry.csv');
    end
end

%% ========================================================================
%               SELECT A BALANCED BASELINE FOR TANK SIZING
% ========================================================================

% Instead of automatically choosing the absolute cheapest technology case,
% select a defensible baseline technology assumption here.
selectedPayloadTankEff = 0.24;
selectedPayload_t       = 15;

BaselineCandidates = FeasibleResults( ...
    abs(FeasibleResults.PayloadTankGravEff - ...
        selectedPayloadTankEff) < 1e-12 & ...
    FeasibleResults.DeliveredPayload_t == selectedPayload_t, :);

if ~isempty(BaselineCandidates)

    % Select lowest-cost design among those technology/payload assumptions.
    BaselineCandidates = ...
        sortrows(BaselineCandidates, ...
        'CostPerTonMile_USD','ascend');

    Baseline = BaselineCandidates(1,:);

    writetable(Baseline, ...
        'AllLH2_Selected_Baseline.csv');

    %% --------------------------------------------------------------------
    % Generate candidate payload-tank dimensions
    %% --------------------------------------------------------------------

    PayloadTankCandidates = sizeTankBank( ...
        Baseline.PayloadLH2Loaded_kg, ...
        rho_LH2_kgm3, ...
        LH2_fillFraction, ...
        payloadTankCountCandidates, ...
        payloadTankAspectRatio, ...
        "PAYLOAD_LH2");

    %% --------------------------------------------------------------------
    % Generate candidate propulsion/reserve tank dimensions
    %% --------------------------------------------------------------------

    FuelTankCandidates = sizeTankBank( ...
        Baseline.MissionLH2Loaded_kg, ...
        rho_LH2_kgm3, ...
        LH2_fillFraction, ...
        fuelTankCountCandidates, ...
        fuelTankAspectRatio, ...
        "PROPULSION_LH2");

    TankBankCandidates = ...
        [PayloadTankCandidates; FuelTankCandidates];

    writetable(TankBankCandidates, ...
        'AllLH2_Selected_Baseline_Tank_Banks.csv');

else

    Baseline = table;
    TankBankCandidates = table;

    warning(['No feasible design matches the selected baseline ' ...
             'payload and tank-efficiency assumptions.']);
end

%% ========================================================================
%                         COMMAND-WINDOW OUTPUT
% ========================================================================

fprintf('\n===============================================================\n');
fprintf(' ALL-LH2 FUEL-CELL DUCTED-FAN SIZING COMPLETE\n');
fprintf('===============================================================\n');

fprintf('\nArchitecture:\n');
fprintf('  Storage:        all onboard H2 is cryogenic LH2\n');
fprintf('  Payload:        LH2\n');
fprintf('  Propulsion:     LH2 -> vaporizer -> PEMFC -> electric ducted fans\n');
fprintf('  Separate GH2 tanks: NONE\n');

fprintf('\nMission:\n');
fprintf('  One-way range:        %.0f nmi\n',oneWayRange_nmi);
fprintf('  Round trip:           %.0f nmi\n',2*oneWayRange_nmi);
fprintf('  Cruise speed:         %.0f kt\n',cruiseSpeed_kts);
fprintf('  Cruise altitude:      %.0f ft\n',cruiseAltitude_ft);
fprintf('  Overall H2 efficiency %.3f\n',etaOverall);

fprintf('\nCases evaluated: %d\n',height(Results));
fprintf('Feasible cases:  %d\n',height(FeasibleResults));

if ~isempty(Baseline)

    fprintf('\nSELECTED BASELINE\n');

    displayColumns = { ...
        'DryMass_kg', ...
        'DeliveredPayload_t', ...
        'PayloadTankGravEff', ...
        'FuelTankGravEff', ...
        'WingLoading_kgm2', ...
        'AspectRatio', ...
        'MTOW_kg', ...
        'TotalLH2AtOrigin_kg', ...
        'TotalTankMass_kg', ...
        'TotalTankVolume_m3', ...
        'WingArea_m2', ...
        'Span_m', ...
        'InstalledPower_MW', ...
        'PropulsionMass_kg', ...
        'CostPerTonMile_USD', ...
        'H2BurnPerDeliveredH2'};

    disp(Baseline(:,displayColumns));

    fprintf('\nCONCEPTUAL CRYOGENIC TANK-BANK SIZES\n');
    disp(TankBankCandidates);
end

fprintf('\nFiles written:\n');
fprintf('  AllLH2_Results_All.csv\n');
fprintf('  AllLH2_Results_Feasible.csv\n');
fprintf('  AllLH2_Best_By_Tank_Efficiency.csv\n');
fprintf('  AllLH2_Best_50000kg_Dry.csv\n');
fprintf('  AllLH2_Selected_Baseline.csv\n');
fprintf('  AllLH2_Selected_Baseline_Tank_Banks.csv\n');

fprintf('\nCG NOTE:\n');
fprintf(['Payload tanks should be arranged symmetrically with their combined\n' ...
         'centroid near the design CG. Propulsion tanks should be depleted\n' ...
         'from matched left/right and fore/aft banks to minimize CG travel.\n']);

fprintf('===============================================================\n');

%% ========================================================================
%                                PLOTS
% ========================================================================

if ~isempty(FeasibleResults)

    % Cost vs payload for selected payload-tank technology level.
    figure;
    hold on;
    grid on;

    for id = 1:numel(dryMassCandidates_kg)

        dm = dryMassCandidates_kg(id);

        y = nan(size(payloadCandidates_t));

        for iy = 1:numel(payloadCandidates_t)

            p = payloadCandidates_t(iy);

            mask = ...
                FeasibleResults.DryMass_kg == dm & ...
                FeasibleResults.DeliveredPayload_t == p & ...
                abs(FeasibleResults.PayloadTankGravEff - ...
                selectedPayloadTankEff) < 1e-12;

            sub = FeasibleResults(mask,:);

            if ~isempty(sub)
                y(iy) = min(sub.CostPerTonMile_USD);
            end
        end

        plot(payloadCandidates_t,y,'-o', ...
            'DisplayName',sprintf('Dry mass %.0f t',dm/1000), ...
            'LineWidth',1.1);
    end

    xlabel('Delivered LH_2 Payload (t)');
    ylabel('Minimum Cost ($/delivered ton-nmi)');
    title(sprintf( ...
        'All-LH2 Payload Trade, Payload Tank Efficiency = %.0f%%', ...
        100*selectedPayloadTankEff));
    legend('Location','best');


    % MTOW vs payload for selected technology level.
    figure;
    hold on;
    grid on;

    for id = 1:numel(dryMassCandidates_kg)

        dm = dryMassCandidates_kg(id);

        y = nan(size(payloadCandidates_t));

        for iy = 1:numel(payloadCandidates_t)

            p = payloadCandidates_t(iy);

            mask = ...
                FeasibleResults.DryMass_kg == dm & ...
                FeasibleResults.DeliveredPayload_t == p & ...
                abs(FeasibleResults.PayloadTankGravEff - ...
                selectedPayloadTankEff) < 1e-12;

            sub = FeasibleResults(mask,:);

            if ~isempty(sub)
                y(iy) = min(sub.MTOW_kg)/1000;
            end
        end

        plot(payloadCandidates_t,y,'-o', ...
            'DisplayName',sprintf('Dry mass %.0f t',dm/1000), ...
            'LineWidth',1.1);
    end

    xlabel('Delivered LH_2 Payload (t)');
    ylabel('Minimum MTOW (t)');
    title('All-LH2 Aircraft MTOW vs Payload');
    legend('Location','best');


    % Tank volume vs payload at selected technology level.
    figure;
    hold on;
    grid on;

    for id = 1:numel(dryMassCandidates_kg)

        dm = dryMassCandidates_kg(id);

        y = nan(size(payloadCandidates_t));

        for iy = 1:numel(payloadCandidates_t)

            p = payloadCandidates_t(iy);

            mask = ...
                FeasibleResults.DryMass_kg == dm & ...
                FeasibleResults.DeliveredPayload_t == p & ...
                abs(FeasibleResults.PayloadTankGravEff - ...
                selectedPayloadTankEff) < 1e-12;

            sub = FeasibleResults(mask,:);

            if ~isempty(sub)
                y(iy) = min(sub.TotalTankVolume_m3);
            end
        end

        plot(payloadCandidates_t,y,'-o', ...
            'DisplayName',sprintf('Dry mass %.0f t',dm/1000), ...
            'LineWidth',1.1);
    end

    xlabel('Delivered LH_2 Payload (t)');
    ylabel('Total LH_2 Internal Tank Volume (m^3)');
    title('All-LH2 Tank Volume vs Payload');
    legend('Location','best');
end

%% ========================================================================
%                            LOCAL FUNCTIONS
% ========================================================================

function [mission,feasible,reason] = solveAllLH2Mission( ...
    loadedPayloadLH2_kg, ...
    deliveredPayload_kg, ...
    payloadBoiloff_kg, ...
    dryMass_kg, ...
    etaPayloadTank, ...
    etaFuelTank, ...
    fuelBoiloffFraction, ...
    oneWayRange_nmi, ...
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

    if etaPayloadTank <= 0 || etaPayloadTank >= 1 || ...
       etaFuelTank <= 0 || etaFuelTank >= 1

        reason = "Invalid cryotank gravimetric efficiency";
        return
    end

    R_eff_nmi = ...
        oneWayRange_nmi*(1+nonCruiseAllowance);

    % The root variable is total propulsion/reserve LH2 LOADED at origin.
    residual = @(missionLH2Loaded_kg) ...
        allLH2Residual( ...
        missionLH2Loaded_kg, ...
        loadedPayloadLH2_kg, ...
        deliveredPayload_kg, ...
        payloadBoiloff_kg, ...
        dryMass_kg, ...
        etaPayloadTank, ...
        etaFuelTank, ...
        fuelBoiloffFraction, ...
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
            nExpand < 70 && upper < 1e9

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

        reason = "No finite self-consistent LH2 mission solution";
        return
    end

    try

        missionLH2Loaded_kg = ...
            fzero(residual,[lower upper]);

        d = evaluateAllLH2Mission( ...
            missionLH2Loaded_kg, ...
            loadedPayloadLH2_kg, ...
            deliveredPayload_kg, ...
            payloadBoiloff_kg, ...
            dryMass_kg, ...
            etaPayloadTank, ...
            etaFuelTank, ...
            fuelBoiloffFraction, ...
            R_eff_nmi, ...
            LDcruise, ...
            loiterSpeed_kts, ...
            LDloiter, ...
            reserveLoiter_min, ...
            contingencyFraction, ...
            etaOverall, ...
            LHV);

        mission = d;

        feasible = true;

    catch
        reason = "Numerical LH2 mission solution failed";
    end
end


function F = allLH2Residual( ...
    missionLH2Loaded_kg, ...
    loadedPayloadLH2_kg, ...
    deliveredPayload_kg, ...
    payloadBoiloff_kg, ...
    dryMass_kg, ...
    etaPayloadTank, ...
    etaFuelTank, ...
    fuelBoiloffFraction, ...
    R_eff_nmi, ...
    LDcruise, ...
    loiterSpeed_kts, ...
    LDloiter, ...
    reserveLoiter_min, ...
    contingencyFraction, ...
    etaOverall, ...
    LHV)

    d = evaluateAllLH2Mission( ...
        missionLH2Loaded_kg, ...
        loadedPayloadLH2_kg, ...
        deliveredPayload_kg, ...
        payloadBoiloff_kg, ...
        dryMass_kg, ...
        etaPayloadTank, ...
        etaFuelTank, ...
        fuelBoiloffFraction, ...
        R_eff_nmi, ...
        LDcruise, ...
        loiterSpeed_kts, ...
        LDloiter, ...
        reserveLoiter_min, ...
        contingencyFraction, ...
        etaOverall, ...
        LHV);

    requiredUsableMissionLH2_kg = ...
        d.outboundH2_kg + ...
        d.returnH2_kg + ...
        d.contingencyH2_kg + ...
        d.loiterReserveH2_kg;

    usableLoadedMissionLH2_kg = ...
        missionLH2Loaded_kg*(1-fuelBoiloffFraction);

    F = ...
        usableLoadedMissionLH2_kg - ...
        requiredUsableMissionLH2_kg;
end


function d = evaluateAllLH2Mission( ...
    missionLH2Loaded_kg, ...
    loadedPayloadLH2_kg, ...
    deliveredPayload_kg, ...
    payloadBoiloff_kg, ...
    dryMass_kg, ...
    etaPayloadTank, ...
    etaFuelTank, ...
    fuelBoiloffFraction, ...
    R_eff_nmi, ...
    LDcruise, ...
    loiterSpeed_kts, ...
    LDloiter, ...
    reserveLoiter_min, ...
    contingencyFraction, ...
    etaOverall, ...
    LHV)

    % Separate tank-bank masses.
    payloadTankMass_kg = ...
        loadedPayloadLH2_kg*(1/etaPayloadTank - 1);

    fuelTankMass_kg = ...
        missionLH2Loaded_kg*(1/etaFuelTank - 1);

    totalLH2AtOrigin_kg = ...
        loadedPayloadLH2_kg + ...
        missionLH2Loaded_kg;

    takeoffMass_kg = ...
        dryMass_kg + ...
        payloadTankMass_kg + ...
        fuelTankMass_kg + ...
        totalLH2AtOrigin_kg;

    % Outbound leg: payload remains onboard.
    [outboundH2_kg,massAfterOutbound_kg] = ...
        cruiseRangeBurn( ...
        takeoffMass_kg, ...
        R_eff_nmi, ...
        LDcruise, ...
        etaOverall, ...
        LHV);

    % At destination all payload LH2 leaves the aircraft:
    % delivered payload + any unrecovered payload boiloff margin.
    massAfterPayloadDelivery_kg = ...
        massAfterOutbound_kg - ...
        deliveredPayload_kg - ...
        payloadBoiloff_kg;

    if massAfterPayloadDelivery_kg <= 0
        error('Nonphysical aircraft mass after payload delivery.');
    end

    % Return leg at reduced mass.
    [returnH2_kg,massAfterReturn_kg] = ...
        cruiseRangeBurn( ...
        massAfterPayloadDelivery_kg, ...
        R_eff_nmi, ...
        LDcruise, ...
        etaOverall, ...
        LHV);

    nominalMissionBurn_kg = ...
        outboundH2_kg + returnH2_kg;

    contingencyH2_kg = ...
        contingencyFraction*nominalMissionBurn_kg;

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

    d.payloadTankMass_kg = payloadTankMass_kg;
    d.fuelTankMass_kg = fuelTankMass_kg;

    d.missionLH2Loaded_kg = missionLH2Loaded_kg;
    d.totalLH2AtOrigin_kg = totalLH2AtOrigin_kg;

    d.fuelBoiloffLoaded_kg = ...
        missionLH2Loaded_kg*fuelBoiloffFraction;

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
    fillFraction, ...
    tankCounts, ...
    aspectRatio, ...
    bankName)

% Conceptual internal tank sizing.
%
% Geometry:
%   cylindrical center section + two hemispherical end caps
%
%   V = pi*r^2*Lcyl + 4/3*pi*r^3
%
% aspectRatio = Ltotal / D
%
% Thus:
%   Lcyl = 2*r*(AR-1)
%
%   V = pi*r^3*(2*AR - 2/3)

    requiredInternalVolume_m3 = ...
        usableH2_kg/(density_kgm3*fillFraction);

    n = numel(tankCounts);

    Bank = strings(n,1);
    NTanks = zeros(n,1);
    H2Each_kg = zeros(n,1);
    InternalVolumeEach_m3 = zeros(n,1);
    InternalDiameter_m = zeros(n,1);
    CylindricalLength_m = zeros(n,1);
    TotalInternalLength_m = zeros(n,1);
    TotalInternalSurfaceArea_m2 = zeros(n,1);

    for i = 1:n

        N = tankCounts(i);

        Veach = requiredInternalVolume_m3/N;

        r = ...
            (Veach/(pi*(2*aspectRatio - 2/3)))^(1/3);

        D = 2*r;
        Ltotal = 2*r*aspectRatio;
        Lcyl = max(0,Ltotal-D);

        areaEach = ...
            2*pi*r*Lcyl + ...
            4*pi*r^2;

        Bank(i) = bankName;
        NTanks(i) = N;
        H2Each_kg(i) = usableH2_kg/N;
        InternalVolumeEach_m3(i) = Veach;
        InternalDiameter_m(i) = D;
        CylindricalLength_m(i) = Lcyl;
        TotalInternalLength_m(i) = Ltotal;
        TotalInternalSurfaceArea_m2(i) = N*areaEach;
    end

    T = table( ...
        Bank, ...
        NTanks, ...
        H2Each_kg, ...
        InternalVolumeEach_m3, ...
        InternalDiameter_m, ...
        CylindricalLength_m, ...
        TotalInternalLength_m, ...
        TotalInternalSurfaceArea_m2);
end
