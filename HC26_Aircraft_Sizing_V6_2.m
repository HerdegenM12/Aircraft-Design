%% HC-26 aircraft sizing V6.2
% AEE 468 | Requirements-controlled conceptual sizing and verification
% Derived from H2_Aircraft_Sizing_Trade_V5_3.m.
% V6.2 retains the V5.3 LH2 / fuel-cell electric model as the reference.
% The report's proposed SWITCH hybrid and 300-bar storage are unresolved.
% A nominal screening pass is NOT a full-aircraft compliance finding.
% Run this script from the MATLAB working directory. No extra toolbox assumed.

clear; clc; close all;
format compact;

%% Output settings
% Change this one line to choose where all result folders are created.
outputRoot = fullfile(pwd,'HC26_V6_Results');
% Example: outputRoot = '/Users/yourname/Documents/HC26_Results';
% Each run has its own folder so previous results are preserved.
runTag = ['Run_' datestr(now,'yyyymmdd_HHMMSS')];
outputFolder = fullfile(outputRoot,runTag);
runSuffix = 1;
while isfolder(outputFolder)
    outputFolder = fullfile(outputRoot,sprintf('%s_%02d',runTag,runSuffix));
    runSuffix = runSuffix+1;
end
[folderOK,folderMessage] = mkdir(outputFolder);
assert(folderOK,'Could not create results folder: %s',folderMessage);
fprintf('Results folder: %s\n',outputFolder);

%% Plot defaults
set(groot,'defaultAxesFontSize',14);
set(groot,'defaultAxesLabelFontSizeMultiplier',1.05);
set(groot,'defaultLegendFontSize',12);
set(groot,'defaultLineLineWidth',1.8);

fprintf('\nHC-26 V6.2 - requirements-controlled conceptual sizing\n');

%% Master design requirements
% Values here are the single source of truth for the nominal requirements.
% Targets retain V5.3/report values. Evaluation grids are proposed, not RFP limits.
Req = struct;
Req.Designation = "HC-26";
Req.Configuration = "Unmanned BWB";
Req.PropulsionModel = "Four fuel-cell electric ducted fans";
Req.StorageModel = "Cryogenic LH2";
Req.ArchitectureResolved = false; % report also specifies SWITCH / 300 bar GH2
Req.OneWayRange_nmi = 3500;
Req.RoundTripRange_nmi = 7000;
Req.Payload_t = 20;
Req.PayloadTradeRange_t = [10 25];
Req.CruiseSpeed_kts = 250;
Req.CruiseAltitude_ft = 24000;
Req.CruiseSpeedRange_kts = [200 300];
Req.CruiseAltitudeRange_ft = [18000 30000];
Req.LoiterSpeed_kts = 200;
Req.ReserveLoiter_min = 60;
Req.ContingencyFraction = 0.05;
Req.NonCruiseRangeAllowance = 0.05;
Req.OnboardCrew = 0;
Req.IntermediateRefueling = false;
Req.FanCount = 4;
Req.MaxTakeoffField_m = 3200;
Req.ReferenceRunway_ft = 14000; % report reference; not a universal airport limit
Req.MaxApproachSpeed_kts = 166;
Req.MaxCruiseCL = 1.35;
Req.ClimbSpeed_kts = 200;
Req.ClimbAltitude_ft = 10000;
Req.ClimbRate_fpm = 1000;
Req.ThrustMarginCruiseClimb = 1.10;
Req.OEISecondSegmentGradient = 0.030;
Req.MaxDistinctTankSizes = 3;
Req.MassClosureTolerance = 0.001;
Req.Objective = "minimum_cost";
% Future sizing requirements: NaN = not yet established / not verified.
Req.MaxLandingField_m = NaN;
Req.MaxWingspan_m = NaN; % airport-specific; no arbitrary 737 wingspan cap
Req.MinStaticMargin_MAC = NaN;
Req.MaxStaticMargin_MAC = NaN;
Req.AlternateRange_nmi = NaN;
Req.MaxGroundHold_hr = NaN;
Req.LimitLoadPositive = 2.5; % proposed transport benchmark
Req.LimitLoadNegative = -1.0;
Req.UltimateFactor = 1.5;

%% Proposed verification conditions
% These cases verify the same selected aircraft; no resizing between cases.
% They are screening scenarios, NOT certified operating conditions.
Test.CruiseSpeed_kts = 200:25:300;
Test.CruiseAltitude_ft = 18000:3000:30000;
Test.AirportElevation_ft = [0 2000 5000 8000];
Test.DeltaISA_C = [-20 0 20 35];
Test.ThrustRatingFraction = [1 0.9]; % assumed available fraction, NOT an engine deck
Test.Payload_t = [10 15 20 25]; % fixed-aircraft capacity checks, not resized designs
Test.HeadwindEachLeg_kts = [0 25 50]; % adverse headwind on both legs, sensitivity
Test.DragMultiplier = [1 1.10 1.20];
Test.EfficiencyMultiplier = [1 0.90];
Test.GroundHold_hr = [0 12 24]; % additional hold sensitivity
Test.Boiloff_pct_day = [0 0.5 1.0]; % illustrative, not validated tank data

%% Mission inputs derived from requirements
oneWayRange_nmi = Req.OneWayRange_nmi;
cruiseSpeed_kts = Req.CruiseSpeed_kts;
cruiseAltitude_ft = Req.CruiseAltitude_ft;
loiterSpeed_kts = Req.LoiterSpeed_kts;
reserveLoiter_min = Req.ReserveLoiter_min;
nonCruiseRangeAllowance = Req.NonCruiseRangeAllowance;
contingencyFraction = Req.ContingencyFraction;
payloadCandidates_t = Req.Payload_t; % keep nominal trade at 20 t
baselineObjective = Req.Objective;

%% Airport / low-speed / takeoff constraints
g0 = 9.80665;
rhoSL_kgm3 = 1.225;

% Landing / approach screen used in the earlier model.
maxApproachSpeed_kts = Req.MaxApproachSpeed_kts;
CLmaxLanding = 2.20;
maxCruiseCL = Req.MaxCruiseCL;

maxStallSpeed_kts = maxApproachSpeed_kts/1.30;
stallLimit_mps = maxStallSpeed_kts*0.514444;
maxWingLoadingLanding_Nm2 = ...
    0.5*rhoSL_kgm3*stallLimit_mps^2*CLmaxLanding;
maxWingLoadingLanding_kgm2 = maxWingLoadingLanding_Nm2/g0;

% Commercial-airport conceptual takeoff target used in the latest trade.
% This is a team sizing target, not a universal certification limit.
% The current value is 3200 m and can be tightened in later airport studies.
maxTakeoffFieldLength_m = Req.MaxTakeoffField_m;

% Standard-day sea-level benchmark for the first pass. Change these to run
% hot/high sensitivity cases (e.g. altitude=3000 ft, deltaISA=+20 C).
takeoffAltitude_ft = 0;
takeoffDeltaISA_C = 0;

% Conceptual takeoff configuration assumptions.
CLmaxTakeoff = 2.00;
CLgroundFraction = 0.70;          % CL during ground roll / CLmax_TO
CD0TakeoffIncrement = 0.015;      % flap + gear + takeoff configuration drag
oswaldTakeoff = 0.75;
rollingFrictionCoeff = 0.020;     % dry paved runway
VLOFfactor = 1.20;                % V_LOF / Vstall_TO
V2factor = 1.20;                  % V2 / Vstall_TO
obstacleHeight_m = 10.668;        % 35 ft
fieldLengthFactor = 1.15;         % conceptual margin on simple AEO distance

% 14 CFR 25.121(b): four-engine second-segment OEI climb >= 3.0% at V2.
oeiSecondSegmentGradientRequired = Req.OEISecondSegmentGradient;

% A preliminary all-engines climb requirement retained from V4.2.
climbSpeed_kts = Req.ClimbSpeed_kts;
climbAltitude_ft = Req.ClimbAltitude_ft;
requiredClimbRate_fpm = Req.ClimbRate_fpm;
thrustMarginCruiseClimb = Req.ThrustMarginCruiseClimb;

% W/S search. The upper bound is set by landing approach speed and the 600 kg/m^2 search cap.
minWingLoadingCandidate_kgm2 = 350;
wingLoadingStep_kgm2 = 25;
maxWingLoadingCandidate_kgm2 = min( ...
    600, ...
    floor(maxWingLoadingLanding_kgm2/wingLoadingStep_kgm2)*wingLoadingStep_kgm2);
wingLoadingCandidates_kgm2 = ...
    (minWingLoadingCandidate_kgm2:wingLoadingStep_kgm2: ...
     maxWingLoadingCandidate_kgm2).';

if isempty(wingLoadingCandidates_kgm2)
    error('No W/S candidates satisfy the landing/approach constraint.');
end

%% BWB geometry trade variables
aspectRatioCandidates = [6 7 8].';
sweepCandidates_deg = [20 25 30].';
taperCandidates = [0.35 0.45].';
tcCenterCandidates = [0.20 0.22].';
tcOuter = 0.12;
centerbodySpanFractionCandidates = [0.38 0.42].';
centerbodyChordFactorCandidates = [1.9 2.1].';

% Requested propulsion architecture update.
fanCount = Req.FanCount;

%% Aerodynamic model
% Flow-chart cross-check relation from the course workflow.
K_LD = 15.0;
LDcruiseFractionOfMax = 0.866;
LDmodelForMission = "dragpolar";

% Drag-polar assumptions retained from V4.2 pending higher-fidelity CFD.
equivalentSkinFrictionCoeff = 0.0030;
CD0_misc = 0.0025;
oswaldEfficiencyUnswept = 0.84;
fanDuctWettedAreaFraction = 0.08;

%% Liquid-hydrogen storage
rhoLH2_kgm3 = 70.8;
LH2fillFraction = 0.95;
LHV_H2_Jkg = 120e6;

% Zero-vent / actively managed conceptual assumption.
payloadBoiloff_pct_day = 0.00;
fuelBoiloff_pct_day = 0.00;
preDepartureHold_hr = 2.0;

% Updated tank assumption:
% eta_tank = mH2/(mH2 + bare tank mass)
% Recent composite aviation LH2 tank studies report roughly 50% tank-level
% gravimetric efficiency, while full system efficiency can be mid-40% after
% supports, valves, piping, etc. Here eta=0.50 and 15% ancillary tank mass
% yields ~46.5% effective system gravimetric efficiency.
tankLevelGravEff = 0.50;
tankAncillaryFraction = 0.15;

% Tank packaging candidates.
payloadTankCountCandidates = [4 6 8 10 12 16];
fuelTankCountCandidates = [4 6 8 10 12 16 20];
payloadTankAspectRatio = 3.0;
fuelTankAspectRatio = 3.5;
tankDepthUtilization = 0.82;
tankLengthUtilization = 0.85;
enforceTankPackaging = true;

% Detailed tank / center-of-gravity layout used after a baseline is selected.
% Three tank size classes are used to keep the number of distinct tank
% designs small while providing trim authority. Tank count is not the same
% as number of distinct tank sizes.
payloadTankCountDetailed = 12;
payloadTankAspectRatioDetailed = 4.5;
mainFuelTankCountDetailed = 8;
trimFuelTankCountDetailed = 4;
mainFuelFractionDetailed = 0.70;   % 70% of mission fuel in main tanks
fuelTankAspectRatioDetailed = 4.0;

% Longitudinal CG coordinate is measured from the front of the centerbody
% reference chord. The target below is conceptual and must later be replaced
% by a neutral-point/static-margin analysis.
cgTargetFractionCenterbodyChord = 0.50;
trimTankOffsetFractionChord = 0.15;

% Preliminary component stations for longitudinal CG accounting.
% These values are fractions of the centerbody reference chord.
structureCG_fracC = 0.50;
landingGearCG_fracC = 0.52;
controlsAvionicsCG_fracC = 0.18;
otherSystemsCG_fracC = 0.50;
fuelCellCG_fracC = 0.55;
motorFanCG_fracC = 0.82;
electricalCG_fracC = 0.50;
thermalCG_fracC = 0.55;
fuelConditioningCG_fracC = 0.48;

%% Fuel-cell electric propulsion model
% This preserves the existing V5.3 fuel-cell / electric-fan architecture.
% If the team finalizes a hydrogen-turbine hybrid architecture, this section
% should be replaced rather than mixing turbine and fuel-cell equations.
etaFuelConditioning = 0.99;
etaFuelCell = 0.55;
etaInverter = 0.98;
etaMotor = 0.96;
etaDuctedFan = 0.78;

specificPower_FC_kWkg = 1.5;
specificPower_MotorFan_kWkg = 4.0;
specificPower_Electrical_kWkg = 10.0;
thermalSpecific_kWkg = 3.0;
fuelConditioningMassFracFC = 0.05;

%% Empty-weight model
% Component-fraction model retained from V4.2.
baseStructureFractionMTOW = 0.055;
landingGearFractionMTOW = 0.020;

% UAV-specific flight controls / avionics
uavControlsAvionicsFractionMTOW = 0.012;
otherSystemsFractionMTOW = 0.012;

structureARExponent = 0.20;
sweepMassPenaltyPerDeg = 0.003;

%% MTOW iteration
initialMTOWGuess_kg = 220000;
MTOWconvergenceTolerance = Req.MassClosureTolerance;  % 0.1%
maxOuterIterations = 300;
iterationRelaxation = 0.35;

%% Cost model
H2price_per_kg = 6.00; % revised report cost assumptions
electricityPrice_per_kWh = 0.13;
LH2liquefactionEnergy_kWhkg = 10.0;
maintenanceCost_per_flight_hr = 1500;
remoteOpsCost_per_flight_hr = 400;
airportHandlingCost_perMission = 5000;

%% Input consistency checks
assert(abs(Req.RoundTripRange_nmi-2*Req.OneWayRange_nmi)<1e-9, ...
    'Round-trip range must equal two delivery legs.');
assert(Req.Payload_t>=Req.PayloadTradeRange_t(1) && ...
    Req.Payload_t<=Req.PayloadTradeRange_t(2),'Payload outside design range.');
assert(Req.CruiseSpeed_kts>=Req.CruiseSpeedRange_kts(1) && ...
    Req.CruiseSpeed_kts<=Req.CruiseSpeedRange_kts(2),'Cruise speed outside range.');
assert(Req.CruiseAltitude_ft>=Req.CruiseAltitudeRange_ft(1) && ...
    Req.CruiseAltitude_ft<=Req.CruiseAltitudeRange_ft(2),'Cruise altitude outside range.');
assert(Req.FanCount==4,'V6.2 OEI benchmark is configured for four fans.');
assert(payloadBoiloff_pct_day==0 && fuelBoiloff_pct_day==0, ...
    'V6.2 nominal CG model assumes zero boiloff; nonzero loss is screened separately.');
assert(all([etaFuelCell etaFuelConditioning etaInverter etaMotor etaDuctedFan]>0) && ...
    all([etaFuelCell etaFuelConditioning etaInverter etaMotor etaDuctedFan]<=1), ...
    'Invalid propulsion efficiency.');

%% Design trade loop
rows = struct([]);
caseCounter = 0;

for ip = 1:numel(payloadCandidates_t)
    deliveredPayload_t = payloadCandidates_t(ip);
    deliveredPayload_kg = deliveredPayload_t*1000;

    outboundTime_hr = oneWayRange_nmi/cruiseSpeed_kts;
    payloadStorageTime_days = ...
        (preDepartureHold_hr + outboundTime_hr)/24;
    payloadBoiloffFraction = ...
        1 - exp(-(payloadBoiloff_pct_day/100)*payloadStorageTime_days);
    loadedPayloadLH2_kg = ...
        deliveredPayload_kg/(1-payloadBoiloffFraction);
    payloadBoiloff_kg = loadedPayloadLH2_kg - deliveredPayload_kg;

    fuelStorageTime_hr = ...
        preDepartureHold_hr + ...
        2*oneWayRange_nmi/cruiseSpeed_kts + ...
        reserveLoiter_min/60;
    fuelStorageTime_days = fuelStorageTime_hr/24;
    fuelBoiloffFraction = ...
        1 - exp(-(fuelBoiloff_pct_day/100)*fuelStorageTime_days);

    for iWS = 1:numel(wingLoadingCandidates_kgm2)
        wingLoading_kgm2 = wingLoadingCandidates_kgm2(iWS);

        for iAR = 1:numel(aspectRatioCandidates)
            AR = aspectRatioCandidates(iAR);

            for iSweep = 1:numel(sweepCandidates_deg)
                sweep_deg = sweepCandidates_deg(iSweep);

                for iTaper = 1:numel(taperCandidates)
                    taper = taperCandidates(iTaper);

                    for iTC = 1:numel(tcCenterCandidates)
                        tcCenter = tcCenterCandidates(iTC);

                        for iCB = 1:numel(centerbodySpanFractionCandidates)
                            centerbodySpanFraction = ...
                                centerbodySpanFractionCandidates(iCB);

                            for iCF = 1:numel(centerbodyChordFactorCandidates)
                                centerbodyChordFactor = ...
                                    centerbodyChordFactorCandidates(iCF);

                                caseCounter = caseCounter + 1;

                                p = struct;
                                p.initialMTOWGuess_kg = initialMTOWGuess_kg;
                                p.loadedPayloadLH2_kg = loadedPayloadLH2_kg;
                                p.deliveredPayload_kg = deliveredPayload_kg;
                                p.payloadBoiloff_kg = payloadBoiloff_kg;
                                p.fuelBoiloffFraction = fuelBoiloffFraction;
                                p.oneWayRange_nmi = oneWayRange_nmi;
                                p.cruiseSpeed_kts = cruiseSpeed_kts;
                                p.cruiseAltitude_ft = cruiseAltitude_ft;
                                p.climbSpeed_kts = climbSpeed_kts;
                                p.climbAltitude_ft = climbAltitude_ft;
                                p.requiredClimbRate_fpm = requiredClimbRate_fpm;
                                p.thrustMarginCruiseClimb = thrustMarginCruiseClimb;
                                p.loiterSpeed_kts = loiterSpeed_kts;
                                p.nonCruiseRangeAllowance = nonCruiseRangeAllowance;
                                p.contingencyFraction = contingencyFraction;
                                p.reserveLoiter_min = reserveLoiter_min;
                                p.wingLoading_kgm2 = wingLoading_kgm2;
                                p.AR = AR;
                                p.sweep_deg = sweep_deg;
                                p.taper = taper;
                                p.tcCenter = tcCenter;
                                p.tcOuter = tcOuter;
                                p.centerbodySpanFraction = centerbodySpanFraction;
                                p.centerbodyChordFactor = centerbodyChordFactor;
                                p.fanCount = fanCount;
                                p.K_LD = K_LD;
                                p.LDcruiseFractionOfMax = LDcruiseFractionOfMax;
                                p.LDmodelForMission = LDmodelForMission;
                                p.equivalentSkinFrictionCoeff = equivalentSkinFrictionCoeff;
                                p.CD0_misc = CD0_misc;
                                p.oswaldEfficiencyUnswept = oswaldEfficiencyUnswept;
                                p.fanDuctWettedAreaFraction = fanDuctWettedAreaFraction;
                                p.tankLevelGravEff = tankLevelGravEff;
                                p.tankAncillaryFraction = tankAncillaryFraction;
                                p.rhoLH2_kgm3 = rhoLH2_kgm3;
                                p.LH2fillFraction = LH2fillFraction;
                                p.LHV_H2_Jkg = LHV_H2_Jkg;
                                p.etaFuelConditioning = etaFuelConditioning;
                                p.etaFuelCell = etaFuelCell;
                                p.etaInverter = etaInverter;
                                p.etaMotor = etaMotor;
                                p.etaDuctedFan = etaDuctedFan;
                                p.specificPower_FC_kWkg = specificPower_FC_kWkg;
                                p.specificPower_MotorFan_kWkg = specificPower_MotorFan_kWkg;
                                p.specificPower_Electrical_kWkg = specificPower_Electrical_kWkg;
                                p.thermalSpecific_kWkg = thermalSpecific_kWkg;
                                p.fuelConditioningMassFracFC = fuelConditioningMassFracFC;
                                p.baseStructureFractionMTOW = baseStructureFractionMTOW;
                                p.landingGearFractionMTOW = landingGearFractionMTOW;
                                p.uavControlsAvionicsFractionMTOW = uavControlsAvionicsFractionMTOW;
                                p.otherSystemsFractionMTOW = otherSystemsFractionMTOW;
                                p.structureARExponent = structureARExponent;
                                p.sweepMassPenaltyPerDeg = sweepMassPenaltyPerDeg;
                                p.payloadTankCountCandidates = payloadTankCountCandidates;
                                p.fuelTankCountCandidates = fuelTankCountCandidates;
                                p.payloadTankAspectRatio = payloadTankAspectRatio;
                                p.fuelTankAspectRatio = fuelTankAspectRatio;
                                p.tankDepthUtilization = tankDepthUtilization;
                                p.tankLengthUtilization = tankLengthUtilization;
                                p.enforceTankPackaging = enforceTankPackaging;
                                p.CLmaxLanding = CLmaxLanding;
                                p.CLmaxTakeoff = CLmaxTakeoff;
                                p.CLgroundFraction = CLgroundFraction;
                                p.CD0TakeoffIncrement = CD0TakeoffIncrement;
                                p.oswaldTakeoff = oswaldTakeoff;
                                p.rollingFrictionCoeff = rollingFrictionCoeff;
                                p.VLOFfactor = VLOFfactor;
                                p.V2factor = V2factor;
                                p.obstacleHeight_m = obstacleHeight_m;
                                p.fieldLengthFactor = fieldLengthFactor;
                                p.maxTakeoffFieldLength_m = maxTakeoffFieldLength_m;
                                p.takeoffAltitude_ft = takeoffAltitude_ft;
                                p.takeoffDeltaISA_C = takeoffDeltaISA_C;
                                p.oeiSecondSegmentGradientRequired = ...
                                    oeiSecondSegmentGradientRequired;
                                p.MTOWconvergenceTolerance = MTOWconvergenceTolerance;
                                p.maxOuterIterations = maxOuterIterations;
                                p.iterationRelaxation = iterationRelaxation;

                                design = convergeAircraft(p);

                                % Cost calculation retained as a comparison.
                                nominalFlightTime_hr = ...
                                    2*oneWayRange_nmi/cruiseSpeed_kts + ...
                                    reserveLoiter_min/60;

                                if design.Converged
                                    nominalH2Consumed_kg = ...
                                        design.MissionLH2Loaded_kg;
                                    liquefactionEnergy_kWh = ...
                                        design.TotalLH2AtOrigin_kg* ...
                                        LH2liquefactionEnergy_kWhkg;
                                    totalOperatingCost = ...
                                        nominalH2Consumed_kg*H2price_per_kg + ...
                                        liquefactionEnergy_kWh*electricityPrice_per_kWh + ...
                                        nominalFlightTime_hr*maintenanceCost_per_flight_hr + ...
                                        nominalFlightTime_hr*remoteOpsCost_per_flight_hr + ...
                                        airportHandlingCost_perMission;
                                    deliveredTonMiles = ...
                                        deliveredPayload_t*oneWayRange_nmi;
                                    costPerTonMile = ...
                                        totalOperatingCost/deliveredTonMiles;
                                else
                                    costPerTonMile = NaN;
                                end

                                feasible = ...
                                    design.Converged && ...
                                    design.MassClosureFraction <= MTOWconvergenceTolerance && ...
                                    design.CruiseCL <= maxCruiseCL && ...
                                    design.ApproachSpeed_kts <= maxApproachSpeed_kts && ...
                                    design.TakeoffFieldLength_m <= maxTakeoffFieldLength_m && ...
                                    design.OEISecondSegmentGradient + 1e-10 >= ...
                                        oeiSecondSegmentGradientRequired && ...
                                    (~enforceTankPackaging || design.TankPackagingFeasible);

                                r = struct;
                                r.Case = caseCounter;
                                r.Feasible = feasible;
                                r.FailureReason = nominalFailureReason(design, maxCruiseCL, ...
                                    maxApproachSpeed_kts,maxTakeoffFieldLength_m, ...
                                    oeiSecondSegmentGradientRequired,enforceTankPackaging,MTOWconvergenceTolerance);
                                r.NominalScreenPassed = feasible;
                                r.DeliveredPayload_t = deliveredPayload_t;
                                r.MTOW_kg = design.MTOW_kg;
                                r.EmptyMass_kg = design.EmptyMass_kg;
                                r.WingLoading_kgm2 = wingLoading_kgm2;
                                r.WingLoading_Nm2 = design.WingLoading_Nm2;
                                r.WingArea_m2 = design.WingArea_m2;
                                r.Span_m = design.Span_m;
                                r.AspectRatio = AR;
                                r.Sweep_deg = sweep_deg;
                                r.TaperRatio = taper;
                                r.Centerbody_tc = tcCenter;
                                r.CenterbodySpanFraction = centerbodySpanFraction;
                                r.CenterbodyChordFactor = centerbodyChordFactor;
                                r.CenterbodyChord_m = design.CenterbodyChord_m;
                                r.OuterRootChord_m = design.OuterRootChord_m;
                                r.TipChord_m = design.TipChord_m;
                                r.CenterbodySpan_m = design.CenterbodySpan_m;
                                r.MAC_m = design.MAC_m;
                                r.CD0 = design.CD0;
                                r.InducedDragK = design.InducedDragK;
                                r.GrossVolumeUpperBound_m3 = design.GrossVolumeUpperBound_m3;
                                r.MassClosureFraction = design.MassClosureFraction;
                                r.ThrustToWeightCruise = design.ThrustToWeightCruise;
                                r.ThrustToWeightClimb = design.ThrustToWeightClimb;
                                r.ThrustToWeightTakeoffField = ...
                                    design.ThrustToWeightTakeoffField;
                                r.ThrustToWeightOEI = design.ThrustToWeightOEI;
                                r.ThrustToWeightDesign = design.ThrustToWeightDesign;
                                r.InstalledThrust_kN = design.InstalledThrust_kN;
                                r.ThrustPerFan_kN = design.ThrustPerFan_kN;
                                r.InstalledPower_MW = design.InstalledPower_MW;
                                r.PowerPerFan_MW = design.PowerPerFan_MW;
                                r.TakeoffFieldLength_m = design.TakeoffFieldLength_m;
                                r.OEISecondSegmentGradient = ...
                                    design.OEISecondSegmentGradient;
                                r.StallSpeed_kts = design.StallSpeed_kts;
                                r.ApproachSpeed_kts = design.ApproachSpeed_kts;
                                r.CruiseCL = design.CruiseCL;
                                r.LDcruise = design.LDcruise_Used;
                                r.TotalLH2AtOrigin_kg = design.TotalLH2AtOrigin_kg;
                                r.MissionLH2Loaded_kg = design.MissionLH2Loaded_kg;
                                r.OutboundH2Burn_kg = design.OutboundH2Burn_kg;
                                r.ReturnH2Burn_kg = design.ReturnH2Burn_kg;
                                r.ContingencyH2_kg = design.ContingencyH2_kg;
                                r.LoiterReserveH2_kg = design.LoiterReserveH2_kg;
                                r.StructureMass_kg = design.StructureMass_kg;
                                r.LandingGearMass_kg = design.LandingGearMass_kg;
                                r.ControlsAvionicsMass_kg = design.ControlsAvionicsMass_kg;
                                r.OtherSystemsMass_kg = design.OtherSystemsMass_kg;
                                r.FuelCellMass_kg = design.FuelCellMass_kg;
                                r.MotorFanMass_kg = design.MotorFanMass_kg;
                                r.ElectricalSystemMass_kg = design.ElectricalSystemMass_kg;
                                r.ThermalSystemMass_kg = design.ThermalSystemMass_kg;
                                r.FuelConditioningMass_kg = design.FuelConditioningMass_kg;
                                r.TotalTankSystemMass_kg = ...
                                    design.TotalTankSystemMass_kg;
                                r.TotalTankVolume_m3 = design.TotalTankVolume_m3;
                                r.TankPackagingFeasible = design.TankPackagingFeasible;
                                r.CostPerTonMile_USD = costPerTonMile;
                                r.Iterations = design.Iterations;
                                r.ConvergenceError = design.ConvergenceError;

                                if isempty(rows)
                                    rows = r;
                                else
                                    rows(end+1) = r; %
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

%% Results / baseline selection
Results = struct2table(rows);
FeasibleResults = Results(Results.Feasible,:);

writetable(Results,fullfile(outputFolder,'V6_Results_All.csv'));
writetable(FeasibleResults,fullfile(outputFolder,'V6_Results_Feasible.csv'));

if isempty(FeasibleResults)
    warning('No nominal-screen designs found. Review takeoff, tank, or propulsion assumptions.');
    Baseline = Results([],:);
    writetable(Baseline,fullfile(outputFolder,'V6_Selected_Baseline.csv'));
else
    switch lower(baselineObjective)
        case "minimum_mtow"
            [~,idx] = min(FeasibleResults.MTOW_kg);
        case "minimum_cost"
            [~,idx] = min(FeasibleResults.CostPerTonMile_USD);
        otherwise
            error('Unknown baselineObjective.');
    end
    Baseline = FeasibleResults(idx,:);
    writetable(Baseline,fullfile(outputFolder,'V6_Selected_Baseline.csv'));
end

% Best design at each payload, by MTOW.
BestByPayload = table;
if ~isempty(FeasibleResults)
    temp = table;
    for ip = 1:numel(payloadCandidates_t)
        thisPayload = payloadCandidates_t(ip);
        sub = FeasibleResults(FeasibleResults.DeliveredPayload_t == thisPayload,:);
        if ~isempty(sub)
            [~,idx] = min(sub.MTOW_kg);
            temp = [temp; sub(idx,:)]; %
        end
    end
    BestByPayload = temp;
    writetable(BestByPayload,fullfile(outputFolder,'V6_Best_By_Payload.csv'));
end

fprintf('\nCases evaluated: %d\n',height(Results));
fprintf('Nominal-screen cases: %d\n',height(FeasibleResults));
fprintf('Four-engine OEI second-segment requirement: %.1f%%\n', ...
    100*oeiSecondSegmentGradientRequired);
fprintf('Maximum conceptual takeoff field length: %.0f m\n', ...
    maxTakeoffFieldLength_m);
fprintf('Landing W/S limit from %.0f kt approach: %.1f kg/m^2\n', ...
    maxApproachSpeed_kts,maxWingLoadingLanding_kgm2);

if ~isempty(Baseline)
    fprintf('\nSELECTED V6 NOMINAL BASELINE (%s)\n',baselineObjective);
    displayColumns = { ...
        'DeliveredPayload_t','MTOW_kg','EmptyMass_kg', ...
        'WingLoading_kgm2','WingArea_m2','Span_m','AspectRatio', ...
        'Sweep_deg','ThrustToWeightCruise','ThrustToWeightClimb', ...
        'ThrustToWeightTakeoffField','ThrustToWeightOEI', ...
        'ThrustToWeightDesign','InstalledThrust_kN','ThrustPerFan_kN', ...
        'InstalledPower_MW','PowerPerFan_MW','TakeoffFieldLength_m', ...
        'OEISecondSegmentGradient','ApproachSpeed_kts','LDcruise', ...
        'MissionLH2Loaded_kg','TotalTankSystemMass_kg', ...
        'TotalLH2AtOrigin_kg','TotalTankVolume_m3','CostPerTonMile_USD'};
    disp(Baseline(:,displayColumns));

    % Independent arithmetic checks requested after TA feedback.
    TWcheck = ...
        (Baseline.InstalledThrust_kN(1)*1000)/(Baseline.MTOW_kg(1)*g0);
    WScheck_kgm2 = Baseline.MTOW_kg(1)/Baseline.WingArea_m2(1);
    spanCheck_m = sqrt(Baseline.AspectRatio(1)*Baseline.WingArea_m2(1));
    fprintf('\nARITHMETIC CROSS-CHECKS\n');
    fprintf('T/W from thrust and weight: %.5f (stored %.5f)\n', ...
        TWcheck,Baseline.ThrustToWeightDesign(1));
    fprintf('m/S from MTOW and wing area: %.2f kg/m^2 (stored %.2f)\n', ...
        WScheck_kgm2,Baseline.WingLoading_kgm2(1));
    fprintf('Span from sqrt(AR*S): %.2f m (stored %.2f m)\n', ...
        spanCheck_m,Baseline.Span_m(1));
    fprintf('Takeoff field length: %.0f m <= %.0f m target\n', ...
        Baseline.TakeoffFieldLength_m(1),maxTakeoffFieldLength_m);
    fprintf('OEI second-segment gradient: %.2f%% >= %.2f%% requirement\n', ...
        100*Baseline.OEISecondSegmentGradient(1), ...
        100*oeiSecondSegmentGradientRequired);

    %% Detailed multi-tank layout and longitudinal CG analysis
    [TankLayout, TankGroups, CGEnvelope] = buildDetailedTankCGModel( ...
        Baseline, ...
        rhoLH2_kgm3,LH2fillFraction,tankLevelGravEff,tankAncillaryFraction, ...
        tankDepthUtilization,tankLengthUtilization, ...
        payloadTankCountDetailed,payloadTankAspectRatioDetailed, ...
        mainFuelTankCountDetailed,trimFuelTankCountDetailed, ...
        mainFuelFractionDetailed,fuelTankAspectRatioDetailed, ...
        cgTargetFractionCenterbodyChord,trimTankOffsetFractionChord, ...
        structureCG_fracC,landingGearCG_fracC,controlsAvionicsCG_fracC, ...
        otherSystemsCG_fracC,fuelCellCG_fracC,motorFanCG_fracC, ...
        electricalCG_fracC,thermalCG_fracC,fuelConditioningCG_fracC);

    writetable(TankLayout,fullfile(outputFolder,'V6_Tank_Layout.csv'));
    writetable(TankGroups,fullfile(outputFolder,'V6_Tank_Groups.csv'));
    writetable(CGEnvelope,fullfile(outputFolder,'V6_CG_Envelope.csv'));

    fprintf('\nDETAILED TANK / CG MODEL\n');
    disp(TankGroups);
    disp(CGEnvelope);
    fprintf('Maximum longitudinal CG excursion from %.1f%% chord target: %.2f%% of centerbody chord\n', ...
        100*cgTargetFractionCenterbodyChord, ...
        max(abs(CGEnvelope.CGShift_pctChord)));
end

%% Requirements verification and fixed-aircraft screening
% A nominal-screen pass permits comparison, not a claim of full feasibility.
% No baseline is re-sized in the verification sweeps below.
if ~isempty(Baseline)
    B = Baseline(1,:);
    fprintf('\nSELECTED GEOMETRY\n');
    fprintf('Centerbody chord: %.3f m\n',B.CenterbodyChord_m);
    fprintf('Outer-wing root chord: %.3f m\n',B.OuterRootChord_m);
    fprintf('Tip chord: %.3f m\n',B.TipChord_m);
    fprintf('Geometric MAC: %.3f m\n',B.MAC_m);
    fprintf('Centerbody span: %.3f m\n',B.CenterbodySpan_m);
    fprintf('Optimistic total wing volume ceiling: %.1f m^3\n',B.GrossVolumeUpperBound_m3);
    fprintf('Hydrogen storage internal volume: %.1f m^3\n',B.TotalTankVolume_m3);
    fprintf('Mass closure error: %.4f %%\n',100*B.MassClosureFraction);

    % Use the nominal CG state masses (retains payload hardware after offload).
    MassStates = CGEnvelope(:,{'State','AircraftMass_kg','PayloadH2_kg','MissionFuelRemaining_kg'});
    MassStates.WingLoading_kgm2 = MassStates.AircraftMass_kg/B.WingArea_m2;
    MassStates.ApproachSpeed_kts = 1.30*sqrt(2*MassStates.AircraftMass_kg*g0/ ...
        (rhoSL_kgm3*B.WingArea_m2*CLmaxLanding))/0.514444;
    writetable(MassStates,fullfile(outputFolder,'V6_Mission_Mass_States.csv'));

    % Nameplate thrust and shaft-power comparison only; actual available
    % thrust vs altitude/speed is unknown until a propulsion deck is supplied.
    FlightEnvelope = screenCruise(B,MassStates,Test,Req,etaDuctedFan);
    writetable(FlightEnvelope,fullfile(outputFolder,'V6_Cruise_Envelope.csv'));
    Field = screenField(B,MassStates,Test,Req,CLmaxTakeoff,CD0TakeoffIncrement, ...
        oswaldTakeoff,rollingFrictionCoeff,CLgroundFraction,VLOFfactor,V2factor, ...
        obstacleHeight_m,fieldLengthFactor,etaDuctedFan,CLmaxLanding);
    writetable(Field,fullfile(outputFolder,'V6_Field_Scenarios.csv'));
    etaOverall = etaFuelConditioning*etaFuelCell*etaInverter*etaMotor*etaDuctedFan;
    MissionCases = screenMission(B,Req,Test,etaOverall,LHV_H2_Jkg,preDepartureHold_hr);
    writetable(MissionCases,fullfile(outputFolder,'V6_Mission_Scenarios.csv'));

    % Per-tank checks are geometric screens, not a CAD packing solution.
    TankLayout.xMin_m = TankLayout.x_m-TankLayout.Length_m/2;
    TankLayout.xMax_m = TankLayout.x_m+TankLayout.Length_m/2;
    TankLayout.WithinReferenceChord = TankLayout.xMin_m>=0 & ...
        TankLayout.xMax_m<=B.CenterbodyChord_m;
    writetable(TankLayout,fullfile(outputFolder,'V6_Tank_Layout.csv'));
    Verification = verifyV6(B,Req,MassStates,TankLayout,TankGroups,FlightEnvelope,Field,MissionCases);
    writetable(Verification,fullfile(outputFolder,'V6_Requirements_Verification.csv'));
    fprintf('\nREQUIREMENTS VERIFICATION (conceptual screening only)\n');
    disp(Verification(:,{'ID','Requirement','Status','Actual','Limit','Units'}));
    fprintf('PASS: %d | FAIL: %d | NOT EVALUATED: %d\n', ...
        nnz(Verification.Status=="PASS"),nnz(Verification.Status=="FAIL"), ...
        nnz(Verification.Status=="NOT EVALUATED"));
    fprintf('Full aircraft verified: NO (architecture and required analyses unresolved).\n');
    fprintf('Nominal cost: $%.2f per mission | $%.4f per delivered ton-nmi\n', ...
        B.CostPerTonMile_USD*B.DeliveredPayload_t*Req.OneWayRange_nmi,B.CostPerTonMile_USD);

    %% Constraint curve numerical results
    % Matching plot recomputes the actual fixed-geometry drag polar at each W/S.
    WSplot = wingLoadingCandidates_kgm2; nWS = numel(WSplot);
    TWplot = nan(nWS,4);
    qCruise = 0.5*isaDensity(cruiseAltitude_ft)*(cruiseSpeed_kts*0.514444)^2;
    qClimb = 0.5*isaDensity(climbAltitude_ft)*(climbSpeed_kts*0.514444)^2;
    for j = 1:nWS
        ws = WSplot(j)*g0; cl = ws/qCruise; clc = ws/qClimb;
        to = calculateTakeoffConstraints(ws,B.AspectRatio,B.CD0,CLmaxTakeoff, ...
            CD0TakeoffIncrement,oswaldTakeoff,rollingFrictionCoeff,CLgroundFraction, ...
            VLOFfactor,V2factor,obstacleHeight_m,fieldLengthFactor,maxTakeoffFieldLength_m, ...
            takeoffAltitude_ft,takeoffDeltaISA_C,fanCount,oeiSecondSegmentGradientRequired);
        TWplot(j,:) = [thrustMarginCruiseClimb*(B.CD0/cl+B.InducedDragK*cl), ...
            thrustMarginCruiseClimb*(B.CD0/clc+B.InducedDragK*clc+ ...
            requiredClimbRate_fpm*0.00508/(climbSpeed_kts*0.514444)), ...
            to.TWtakeoffField,to.TWoei];
    end
    ConstraintCurves = table(WSplot(:),TWplot(:,1),TWplot(:,2),TWplot(:,3),TWplot(:,4), ...
        'VariableNames',{'WingLoading_kgm2','TW_CruiseWithMargin','TW_ClimbWithMargin','TW_Takeoff','TW_OEI'});
    writetable(ConstraintCurves,fullfile(outputFolder,'V6_Constraint_Curves.csv'));

    %% Trade-study figures (nominal screening)
    % Keep numerical exports available even if graphics fail.
    try
        lightFigure('MTOW vs wing loading');
        hCandidates = scatter(FeasibleResults.WingLoading_kgm2,FeasibleResults.MTOW_kg/1000,12,'filled');
        hold on; hSelected = scatter(B.WingLoading_kgm2,B.MTOW_kg/1000,85,'filled'); grid on;
        xlabel('Wing loading (kg/m^2)'); ylabel('MTOW (t)'); title('Nominal-screen configurations');
        setLegend([hCandidates hSelected],{'Candidates','Selected'},'northeast');
        lightFigure('Cost vs wing loading');
        hCandidates = scatter(FeasibleResults.WingLoading_kgm2,FeasibleResults.CostPerTonMile_USD,12,'filled');
        hold on; hSelected = scatter(B.WingLoading_kgm2,B.CostPerTonMile_USD,85,'filled'); grid on;
        xlabel('Wing loading (kg/m^2)'); ylabel('Operating cost (USD/ton-nmi)');
        title('Transportation cost trade'); setLegend([hCandidates hSelected],{'Candidates','Selected'},'northeast');
        lightFigure('Cost vs MTOW');
        hCandidates = scatter(FeasibleResults.MTOW_kg/1000,FeasibleResults.CostPerTonMile_USD,12,'filled');
        hold on; hSelected = scatter(B.MTOW_kg/1000,B.CostPerTonMile_USD,85,'filled'); grid on;
        xlabel('MTOW (t)'); ylabel('Operating cost (USD/ton-nmi)');
        title('Cost-weight trade'); setLegend([hCandidates hSelected],{'Candidates','Selected'},'northeast');

        lightFigure('Constraint analysis');
        hCurves = plot(WSplot,TWplot,'LineWidth',1.8); hold on; grid on;
        hLanding = xline(maxWingLoadingLanding_kgm2,'--','Landing limit','Color',[0.25 0.25 0.25]);
        hBaseline = scatter(B.WingLoading_kgm2,B.ThrustToWeightDesign,80,'filled');
        xlabel('Wing loading (kg/m^2)'); ylabel('Required T/W');
        setLegend([hCurves(:); hLanding; hBaseline], ...
            {'Cruise + margin','Climb + margin','Takeoff field','OEI second segment', ...
             'Landing limit','Selected'},'northeast');
        title('Nominal constraint analysis');
        lightFigure('Thrust loading comparison');
        bar([thrustMarginCruiseClimb*B.ThrustToWeightCruise, ...
            thrustMarginCruiseClimb*B.ThrustToWeightClimb,B.ThrustToWeightTakeoffField,B.ThrustToWeightOEI]);
        xticks(1:4); xticklabels({'Cruise + margin','Climb + margin','Takeoff','OEI'});
        yline(B.ThrustToWeightDesign,'--','Design T/W','Color',[0.25 0.25 0.25]); ylabel('Required T/W'); grid on;

        lightFigure('Mission mass states');
        plot(1:height(MassStates),MassStates.AircraftMass_kg/1000,'-o'); grid on;
        xticks(1:height(MassStates)); xticklabels(MassStates.State); xtickangle(20);
        ylabel('Aircraft mass (t)'); title('Nominal mission mass states');
        lightFigure('CG screening');
        plot(1:height(CGEnvelope),100*CGEnvelope.CGx_over_C,'-o'); hold on; grid on;
        yline(100*cgTargetFractionCenterbodyChord,'--','Conceptual CG target','Color',[0.25 0.25 0.25]);
        xticks(1:height(CGEnvelope)); xticklabels(CGEnvelope.State); xtickangle(20);
        ylabel('CG (% centerbody chord)'); title('Conceptual longitudinal CG (not stability proof)');

        lightFigure('Cruise envelope');
        ff = FlightEnvelope(FlightEnvelope.State==MassStates.State(1),:);
        % One row per speed/altitude combination, at the heaviest state.
        scatter(ff.Speed_kts,ff.Altitude_ft,85,ff.ShaftPowerRequired_MW,'filled');
        colorbar; grid on; xlabel('TAS (kt)'); ylabel('Altitude (ft)');
        title('Required shaft power (MW), nominal takeoff mass');
        lightFigure('Hot-high takeoff screen'); hold on; grid on;
        hField = gobjects(numel(Test.DeltaISA_C),1);
        fieldLabels = cell(numel(Test.DeltaISA_C),1);
        iField = 0;
        for t = Test.DeltaISA_C
            iField = iField+1;
            rr = Field(Field.State=="Origin departure" & Field.DeltaISA_C==t & ...
                Field.ThrustRatingFraction==1,:);
            fieldLabels{iField} = sprintf('ISA %+g C',t);
            hField(iField) = plot(rr.AirportElevation_ft,rr.AEOTakeoff_m,'-o');
        end
        hTarget = yline(Req.MaxTakeoffField_m,'--','Design target','Color',[0.25 0.25 0.25]); xlabel('Airport elevation (ft)');
        ylabel('Conceptual AEO field length (m)'); title('Fixed nominal thrust assumption');
        setLegend([hField; hTarget],[fieldLabels; {'Design target'}],'northwest');
    catch ME
        warning('Plot generation interrupted: %s. Available numerical results will still be exported.',ME.message);
    end
else
    warning('No baseline selected; scenario and verification outputs are not generated.');
end
%% Export figures and MATLAB results
% Only export figures created during this run (the script begins with close all).
figHandles = findall(groot,'Type','figure');
[~,figOrder] = sort(arrayfun(@(f) f.Number,figHandles));
figHandles = figHandles(figOrder);
for iFig = 1:numel(figHandles)
    fh = figHandles(iFig);
    try
        applyLightStyle(fh);
        drawnow;
    catch ME
        warning('Could not apply light formatting: %s',ME.message);
    end
    figName = regexprep(char(fh.Name),'[^a-zA-Z0-9]+','_');
    if isempty(figName), figName = 'Figure'; end
    fileStem = sprintf('Fig_%02d_%s',iFig,figName);
    try
        savefig(fh,fullfile(outputFolder,[fileStem '.fig']));
    catch ME
        warning('Could not save FIG %s: %s',fileStem,ME.message);
    end
    try
        exportgraphics(fh,fullfile(outputFolder,[fileStem '.png']), ...
            'Resolution',300,'BackgroundColor','white');
    catch
        % Compatibility fallback for older MATLAB releases.
        try
            print(fh,fullfile(outputFolder,[fileStem '.png']),'-dpng','-r300');
        catch ME
            warning('Could not save PNG %s: %s',fileStem,ME.message);
        end
    end
end

% Save all available result tables and the requirements / scenario inputs.
% When no baseline exists, only the available trade results are saved.
resultVariables = {'Req','Test','Results','FeasibleResults','Baseline', ...
    'BestByPayload','TankLayout','TankGroups','CGEnvelope','MassStates', ...
    'FlightEnvelope','Field','MissionCases','Verification','ConstraintCurves'};
existingVariables = who;
resultVariables = resultVariables(ismember(resultVariables,existingVariables));
save(fullfile(outputFolder,'V6_Run_Results.mat'),resultVariables{:});

% Package this run for sharing. The ZIP is outside the run folder.
archiveFile = [outputFolder '.zip'];
exportedFiles = dir(outputFolder);
exportedFiles = exportedFiles(~[exportedFiles.isdir]);
if ~isempty(exportedFiles)
    try
        zip(archiveFile,{exportedFiles.name},outputFolder);
        fprintf('ZIP archive: %s\n',archiveFile);
    catch ME
        warning('ZIP creation failed; the results folder is still available: %s',ME.message);
    end
end
fprintf('\nAll available results exported to: %s\n',outputFolder);
fprintf('V5 files and previous V6 runs are not overwritten.\n');

%% Local functions

function fh = lightFigure(name)
    % R2025a+ can inherit a dark theme even with a white figure background.
    fh = figure('Name',name,'Color','w');
    if isprop(fh,'Theme')
        try
            theme(fh,'light');
        catch
            % Explicit local colors below provide a compatibility fallback.
        end
    end
    set(fh,'Color','w','InvertHardcopy','off');
    % Figure-local defaults, without altering the MATLAB desktop theme.
    set(fh,'DefaultAxesColor','w','DefaultAxesXColor','k', ...
        'DefaultAxesYColor','k','DefaultAxesZColor','k', ...
        'DefaultTextColor','k','DefaultAxesGridColor',[0.65 0.65 0.65], ...
        'DefaultAxesColorOrder',[0.000 0.447 0.741; 0.850 0.325 0.098; ...
          0.466 0.674 0.188; 0.494 0.184 0.556; 0.301 0.745 0.933; ...
          0.635 0.078 0.184; 0.25 0.25 0.25]);
end

function lg = setLegend(handles,labels,position)
    % Explicit handles and cell-array labels avoid name/property ambiguity.
    lg = legend(handles,labels);
    set(lg,'Location',position,'Color','w','TextColor','k','EdgeColor',[0.4 0.4 0.4]);
end

function applyLightStyle(fh)
    % Explicit colors also protect exported figures in older MATLAB releases.
    set(fh,'Color','w','InvertHardcopy','off');
    ax = findall(fh,'Type','axes');
    for j = 1:numel(ax)
        set(ax(j),'Color','w','XColor','k','YColor','k','ZColor','k', ...
            'GridColor',[0.65 0.65 0.65]);
        set([ax(j).Title ax(j).XLabel ax(j).YLabel ax(j).ZLabel],'Color','k');
    end
    lg = findall(fh,'Type','legend');
    for j = 1:numel(lg)
        set(lg(j),'Color','w','TextColor','k','EdgeColor',[0.4 0.4 0.4]);
    end
    cb = findall(fh,'Type','colorbar');
    for j = 1:numel(cb)
        set(cb(j),'Color','k');
        cb(j).Label.Color = 'k';
    end
end

function design = convergeAircraft(p)
    design = initializeDesign();
    MTOWguess_kg = p.initialMTOWGuess_kg;
    converged = false;
    finalError = Inf;

    for iter = 1:p.maxOuterIterations
        geom = buildBWBGeometry( ...
            MTOWguess_kg,p.wingLoading_kgm2,p.AR,p.sweep_deg,p.taper, ...
            p.tcCenter,p.tcOuter,p.centerbodySpanFraction, ...
            p.centerbodyChordFactor);

        aero = calculateAerodynamics( ...
            MTOWguess_kg,geom,p.cruiseSpeed_kts,p.cruiseAltitude_ft, ...
            p.climbSpeed_kts,p.climbAltitude_ft,p.requiredClimbRate_fpm, ...
            p.sweep_deg,p.AR,p.K_LD,p.LDcruiseFractionOfMax, ...
            p.LDmodelForMission,p.equivalentSkinFrictionCoeff, ...
            p.CD0_misc,p.oswaldEfficiencyUnswept, ...
            p.fanDuctWettedAreaFraction);

        takeoff = calculateTakeoffConstraints( ...
            aero.WingLoading_Nm2,p.AR,aero.CD0,p.CLmaxTakeoff, ...
            p.CD0TakeoffIncrement,p.oswaldTakeoff,p.rollingFrictionCoeff, ...
            p.CLgroundFraction,p.VLOFfactor,p.V2factor,p.obstacleHeight_m, ...
            p.fieldLengthFactor,p.maxTakeoffFieldLength_m, ...
            p.takeoffAltitude_ft,p.takeoffDeltaISA_C,p.fanCount, ...
            p.oeiSecondSegmentGradientRequired);

        TWcruiseClimb = p.thrustMarginCruiseClimb * ...
            max(aero.ThrustToWeightCruise,aero.ThrustToWeightClimb);
        TWdesign = max([TWcruiseClimb, ...
                        takeoff.TWtakeoffField, ...
                        takeoff.TWoei]);

        if ~isfinite(TWdesign) || TWdesign <= 0
            design.FailureReason = "Invalid T/W requirement";
            return
        end

        % Re-evaluate achieved takeoff performance at the selected T/W.
        takeoffAchieved = evaluateTakeoffAtTW( ...
            aero.WingLoading_Nm2,p.AR,aero.CD0,p.CLmaxTakeoff, ...
            p.CD0TakeoffIncrement,p.oswaldTakeoff,p.rollingFrictionCoeff, ...
            p.CLgroundFraction,p.VLOFfactor,p.V2factor,p.obstacleHeight_m, ...
            p.fieldLengthFactor,p.takeoffAltitude_ft,p.takeoffDeltaISA_C, ...
            p.fanCount,TWdesign);

        mission = calculateMissionFromW0( ...
            MTOWguess_kg,p.loadedPayloadLH2_kg,p.deliveredPayload_kg, ...
            p.payloadBoiloff_kg,p.fuelBoiloffFraction,p.oneWayRange_nmi, ...
            p.nonCruiseRangeAllowance,p.cruiseSpeed_kts,p.loiterSpeed_kts, ...
            aero.LDcruise_Used,p.reserveLoiter_min,p.contingencyFraction, ...
            p.etaFuelConditioning,p.etaFuelCell,p.etaInverter,p.etaMotor, ...
            p.etaDuctedFan,p.LHV_H2_Jkg);

        if ~mission.Valid
            design.FailureReason = "Mission energy calculation invalid";
            return
        end

        % Tank mass / volume.
        payloadTankBareMass_kg = ...
            p.loadedPayloadLH2_kg*(1/p.tankLevelGravEff - 1);
        fuelTankBareMass_kg = ...
            mission.MissionLH2Loaded_kg*(1/p.tankLevelGravEff - 1);
        payloadTankMass_kg = ...
            payloadTankBareMass_kg*(1+p.tankAncillaryFraction);
        fuelTankMass_kg = ...
            fuelTankBareMass_kg*(1+p.tankAncillaryFraction);
        totalTankSystemMass_kg = payloadTankMass_kg + fuelTankMass_kg;

        payloadTankVolume_m3 = ...
            p.loadedPayloadLH2_kg/(p.rhoLH2_kgm3*p.LH2fillFraction);
        fuelTankVolume_m3 = ...
            mission.MissionLH2Loaded_kg/(p.rhoLH2_kgm3*p.LH2fillFraction);
        totalTankVolume_m3 = payloadTankVolume_m3 + fuelTankVolume_m3;

        % Tank packaging.
        maxTankDiameterAllowed_m = ...
            p.tankDepthUtilization*geom.CenterbodyChord_m*p.tcCenter;
        maxTankLengthAllowed_m = ...
            p.tankLengthUtilization*geom.CenterbodyChord_m;

        payloadBank = selectTankBank( ...
            p.loadedPayloadLH2_kg,p.rhoLH2_kgm3,p.LH2fillFraction, ...
            p.payloadTankCountCandidates,p.payloadTankAspectRatio, ...
            maxTankDiameterAllowed_m,maxTankLengthAllowed_m);
        fuelBank = selectTankBank( ...
            mission.MissionLH2Loaded_kg,p.rhoLH2_kgm3,p.LH2fillFraction, ...
            p.fuelTankCountCandidates,p.fuelTankAspectRatio, ...
            maxTankDiameterAllowed_m,maxTankLengthAllowed_m);
        tankPackagingFeasible = payloadBank.Feasible && fuelBank.Feasible;

        prop = sizeFuelCellElectricSystem( ...
            MTOWguess_kg,aero.LDcruise_Used,p.cruiseSpeed_kts, ...
            p.climbSpeed_kts,TWdesign,p.etaFuelCell,p.etaInverter, ...
            p.etaMotor,p.etaDuctedFan,p.specificPower_FC_kWkg, ...
            p.specificPower_MotorFan_kWkg,p.specificPower_Electrical_kWkg, ...
            p.thermalSpecific_kWkg,p.fuelConditioningMassFracFC,p.fanCount);

        empty = calculateEmptyMass( ...
            MTOWguess_kg,p.AR,p.sweep_deg,prop, ...
            p.baseStructureFractionMTOW,p.landingGearFractionMTOW, ...
            p.uavControlsAvionicsFractionMTOW,p.otherSystemsFractionMTOW, ...
            p.structureARExponent,p.sweepMassPenaltyPerDeg);

        MTOWnew_kg = ...
            empty.TotalEmptyMass_kg + ...
            totalTankSystemMass_kg + ...
            p.loadedPayloadLH2_kg + ...
            mission.MissionLH2Loaded_kg;

        if ~isfinite(MTOWnew_kg) || MTOWnew_kg <= 0
            design.FailureReason = "Invalid MTOW update";
            return
        end

        finalError = abs(MTOWnew_kg-MTOWguess_kg)/MTOWguess_kg;
        if finalError < p.MTOWconvergenceTolerance
            MTOWguess_kg = MTOWnew_kg;
            converged = true;
            break
        end

        MTOWguess_kg = ...
            (1-p.iterationRelaxation)*MTOWguess_kg + ...
            p.iterationRelaxation*MTOWnew_kg;
    end

    if ~converged
        design.Converged = false;
        design.Iterations = iter;
        design.ConvergenceError = finalError;
        design.FailureReason = "MTOW iteration did not converge";
        return
    end

    % One final evaluation at the converged MTOW.
    geom = buildBWBGeometry( ...
        MTOWguess_kg,p.wingLoading_kgm2,p.AR,p.sweep_deg,p.taper, ...
        p.tcCenter,p.tcOuter,p.centerbodySpanFraction,p.centerbodyChordFactor);
    aero = calculateAerodynamics( ...
        MTOWguess_kg,geom,p.cruiseSpeed_kts,p.cruiseAltitude_ft, ...
        p.climbSpeed_kts,p.climbAltitude_ft,p.requiredClimbRate_fpm, ...
        p.sweep_deg,p.AR,p.K_LD,p.LDcruiseFractionOfMax, ...
        p.LDmodelForMission,p.equivalentSkinFrictionCoeff,p.CD0_misc, ...
        p.oswaldEfficiencyUnswept,p.fanDuctWettedAreaFraction);
    takeoff = calculateTakeoffConstraints( ...
        aero.WingLoading_Nm2,p.AR,aero.CD0,p.CLmaxTakeoff, ...
        p.CD0TakeoffIncrement,p.oswaldTakeoff,p.rollingFrictionCoeff, ...
        p.CLgroundFraction,p.VLOFfactor,p.V2factor,p.obstacleHeight_m, ...
        p.fieldLengthFactor,p.maxTakeoffFieldLength_m,p.takeoffAltitude_ft, ...
        p.takeoffDeltaISA_C,p.fanCount,p.oeiSecondSegmentGradientRequired);
    TWcruiseClimb = p.thrustMarginCruiseClimb * ...
        max(aero.ThrustToWeightCruise,aero.ThrustToWeightClimb);
    TWdesign = max([TWcruiseClimb,takeoff.TWtakeoffField,takeoff.TWoei]);
    takeoffAchieved = evaluateTakeoffAtTW( ...
        aero.WingLoading_Nm2,p.AR,aero.CD0,p.CLmaxTakeoff, ...
        p.CD0TakeoffIncrement,p.oswaldTakeoff,p.rollingFrictionCoeff, ...
        p.CLgroundFraction,p.VLOFfactor,p.V2factor,p.obstacleHeight_m, ...
        p.fieldLengthFactor,p.takeoffAltitude_ft,p.takeoffDeltaISA_C, ...
        p.fanCount,TWdesign);
    mission = calculateMissionFromW0( ...
        MTOWguess_kg,p.loadedPayloadLH2_kg,p.deliveredPayload_kg, ...
        p.payloadBoiloff_kg,p.fuelBoiloffFraction,p.oneWayRange_nmi, ...
        p.nonCruiseRangeAllowance,p.cruiseSpeed_kts,p.loiterSpeed_kts, ...
        aero.LDcruise_Used,p.reserveLoiter_min,p.contingencyFraction, ...
        p.etaFuelConditioning,p.etaFuelCell,p.etaInverter,p.etaMotor, ...
        p.etaDuctedFan,p.LHV_H2_Jkg);
    prop = sizeFuelCellElectricSystem( ...
        MTOWguess_kg,aero.LDcruise_Used,p.cruiseSpeed_kts,p.climbSpeed_kts, ...
        TWdesign,p.etaFuelCell,p.etaInverter,p.etaMotor,p.etaDuctedFan, ...
        p.specificPower_FC_kWkg,p.specificPower_MotorFan_kWkg, ...
        p.specificPower_Electrical_kWkg,p.thermalSpecific_kWkg, ...
        p.fuelConditioningMassFracFC,p.fanCount);
    empty = calculateEmptyMass( ...
        MTOWguess_kg,p.AR,p.sweep_deg,prop,p.baseStructureFractionMTOW, ...
        p.landingGearFractionMTOW,p.uavControlsAvionicsFractionMTOW, ...
        p.otherSystemsFractionMTOW,p.structureARExponent, ...
        p.sweepMassPenaltyPerDeg);

    payloadTankBareMass_kg = ...
        p.loadedPayloadLH2_kg*(1/p.tankLevelGravEff - 1);
    fuelTankBareMass_kg = ...
        mission.MissionLH2Loaded_kg*(1/p.tankLevelGravEff - 1);
    payloadTankMass_kg = payloadTankBareMass_kg*(1+p.tankAncillaryFraction);
    fuelTankMass_kg = fuelTankBareMass_kg*(1+p.tankAncillaryFraction);
    totalTankSystemMass_kg = payloadTankMass_kg + fuelTankMass_kg;
    payloadTankVolume_m3 = ...
        p.loadedPayloadLH2_kg/(p.rhoLH2_kgm3*p.LH2fillFraction);
    fuelTankVolume_m3 = ...
        mission.MissionLH2Loaded_kg/(p.rhoLH2_kgm3*p.LH2fillFraction);
    totalTankVolume_m3 = payloadTankVolume_m3 + fuelTankVolume_m3;

    maxTankDiameterAllowed_m = ...
        p.tankDepthUtilization*geom.CenterbodyChord_m*p.tcCenter;
    maxTankLengthAllowed_m = p.tankLengthUtilization*geom.CenterbodyChord_m;
    payloadBank = selectTankBank( ...
        p.loadedPayloadLH2_kg,p.rhoLH2_kgm3,p.LH2fillFraction, ...
        p.payloadTankCountCandidates,p.payloadTankAspectRatio, ...
        maxTankDiameterAllowed_m,maxTankLengthAllowed_m);
    fuelBank = selectTankBank( ...
        mission.MissionLH2Loaded_kg,p.rhoLH2_kgm3,p.LH2fillFraction, ...
        p.fuelTankCountCandidates,p.fuelTankAspectRatio, ...
        maxTankDiameterAllowed_m,maxTankLengthAllowed_m);

    VSlanding_mps = sqrt(2*aero.WingLoading_Nm2/(1.225*p.CLmaxLanding));

    design.Converged = true;
    design.FailureReason = "";
    design.Iterations = iter;
    design.ConvergenceError = finalError;
    design.MTOW_kg = MTOWguess_kg;
    design.EmptyMass_kg = empty.TotalEmptyMass_kg;
    design.WingLoading_Nm2 = aero.WingLoading_Nm2;
    design.WingArea_m2 = geom.Sref_m2;
    design.Span_m = geom.Span_m;
    design.CenterbodyChord_m = geom.CenterbodyChord_m;
    design.OuterRootChord_m = geom.OuterRootChord_m;
    design.TipChord_m = geom.TipChord_m;
    design.CenterbodySpan_m = geom.CenterbodySpan_m;
    design.MAC_m = geom.MAC_m;
    design.CD0 = aero.CD0;
    design.InducedDragK = 1/(pi*min(max(p.oswaldEfficiencyUnswept*cosd(p.sweep_deg)^0.25,0.60),0.95)*p.AR);
    design.GrossVolumeUpperBound_m3 = geom.GrossVolumeUpperBound_m3;
    massSum = empty.TotalEmptyMass_kg+totalTankSystemMass_kg+ ...
        p.loadedPayloadLH2_kg+mission.MissionLH2Loaded_kg;
    design.MassClosureFraction = abs(massSum-MTOWguess_kg)/MTOWguess_kg;
    design.ThrustToWeightCruise = aero.ThrustToWeightCruise;
    design.ThrustToWeightClimb = aero.ThrustToWeightClimb;
    design.ThrustToWeightTakeoffField = takeoff.TWtakeoffField;
    design.ThrustToWeightOEI = takeoff.TWoei;
    design.ThrustToWeightDesign = TWdesign;
    design.InstalledThrust_kN = prop.InstalledThrust_kN;
    design.ThrustPerFan_kN = prop.ThrustPerFan_kN;
    design.InstalledPower_MW = prop.InstalledPower_MW;
    design.PowerPerFan_MW = prop.PowerPerFan_MW;
    design.TakeoffFieldLength_m = takeoffAchieved.FieldLength_m;
    design.OEISecondSegmentGradient = takeoffAchieved.OEIGradient;
    design.StallSpeed_kts = VSlanding_mps/0.514444;
    design.ApproachSpeed_kts = 1.30*design.StallSpeed_kts;
    design.CruiseCL = aero.CLcruise;
    design.LDcruise_Used = aero.LDcruise_Used;
    design.MissionLH2Loaded_kg = mission.MissionLH2Loaded_kg;
    design.TotalLH2AtOrigin_kg = mission.TotalLH2AtOrigin_kg;
    design.OutboundH2Burn_kg = mission.OutboundH2Burn_kg;
    design.ReturnH2Burn_kg = mission.ReturnH2Burn_kg;
    design.ContingencyH2_kg = mission.ContingencyH2_kg;
    design.LoiterReserveH2_kg = mission.LoiterReserveH2_kg;
    design.StructureMass_kg = empty.StructureMass_kg;
    design.LandingGearMass_kg = empty.LandingGearMass_kg;
    design.ControlsAvionicsMass_kg = empty.ControlsAvionicsMass_kg;
    design.OtherSystemsMass_kg = empty.OtherSystemsMass_kg;
    design.FuelCellMass_kg = prop.FuelCellMass_kg;
    design.MotorFanMass_kg = prop.MotorFanMass_kg;
    design.ElectricalSystemMass_kg = prop.ElectricalSystemMass_kg;
    design.ThermalSystemMass_kg = prop.ThermalSystemMass_kg;
    design.FuelConditioningMass_kg = prop.FuelConditioningMass_kg;
    design.TotalTankSystemMass_kg = totalTankSystemMass_kg;
    design.TotalTankVolume_m3 = totalTankVolume_m3;
    design.TankPackagingFeasible = payloadBank.Feasible && fuelBank.Feasible;
end

function geom = buildBWBGeometry(MTOW_kg,wingLoading_kgm2,AR,sweep_deg, ...
    taper,tcCenter,tcOuter,centerbodySpanFraction,centerbodyChordFactor)

    Sref = MTOW_kg/wingLoading_kgm2;
    span = sqrt(AR*Sref);
    centerbodySpan = centerbodySpanFraction*span;
    outerSemiSpan = 0.5*(span-centerbodySpan);

    denom = centerbodySpan*centerbodyChordFactor + ...
        outerSemiSpan*(1+taper);
    outerRootChord = Sref/denom;
    tipChord = taper*outerRootChord;
    centerbodyChord = centerbodyChordFactor*outerRootChord;

    centerbodyArea = centerbodySpan*centerbodyChord;
    outerWingArea = outerSemiSpan*(outerRootChord+tipChord);

    geom.Sref_m2 = Sref;
    geom.Span_m = span;
    geom.CenterbodySpan_m = centerbodySpan;
    geom.OuterSemiSpan_m = outerSemiSpan;
    geom.CenterbodyChord_m = centerbodyChord;
    geom.OuterRootChord_m = outerRootChord;
    geom.TipChord_m = tipChord;
    % Integral of c^2 across span for the piecewise constant/trapezoidal planform.
    outerChordSquaredIntegral = 2*outerSemiSpan/3 * ...
        (outerRootChord^2+outerRootChord*tipChord+tipChord^2);
    geom.MAC_m = (centerbodySpan*centerbodyChord^2+ ...
        outerChordSquaredIntegral)/Sref;
    % Optimistic volume ceiling: maximum section thickness everywhere along
    % each chord. NOT usable volume, NOT actual tank packing.
    geom.GrossVolumeUpperBound_m3 = centerbodySpan*tcCenter*centerbodyChord^2+ ...
        tcOuter*outerChordSquaredIntegral;
    geom.CenterbodyArea_m2 = centerbodyArea;
    geom.OuterWingArea_m2 = outerWingArea;
    geom.Sweep_deg = sweep_deg;
    geom.TaperRatio = taper;
    geom.tcCenter = tcCenter;
    geom.tcOuter = tcOuter;
end

function aero = calculateAerodynamics(MTOW_kg,geom,cruiseSpeed_kts, ...
    cruiseAltitude_ft,climbSpeed_kts,climbAltitude_ft,requiredClimbRate_fpm, ...
    sweep_deg,AR,K_LD,LDcruiseFractionOfMax,LDmodelForMission, ...
    equivalentSkinFrictionCoeff,CD0_misc,oswaldEfficiencyUnswept, ...
    fanDuctWettedAreaFraction)

    SwetCenter = geom.CenterbodyArea_m2*(1.977+0.52*geom.tcCenter);
    SwetOuter = geom.OuterWingArea_m2*(1.977+0.52*geom.tcOuter);
    SwetFanDuct = fanDuctWettedAreaFraction*geom.Sref_m2;
    Swet = SwetCenter+SwetOuter+SwetFanDuct;
    SwetOverSref = Swet/geom.Sref_m2;

    LDmaxFlow = K_LD*sqrt(AR/SwetOverSref);
    LDcruiseFlow = LDcruiseFractionOfMax*LDmaxFlow;

    rho = isaDensity(cruiseAltitude_ft);
    V = cruiseSpeed_kts*0.514444;
    q = 0.5*rho*V^2;
    W = MTOW_kg*9.80665;
    WS = W/geom.Sref_m2;
    CL = WS/q;

    CD0 = equivalentSkinFrictionCoeff*SwetOverSref+CD0_misc;
    e = oswaldEfficiencyUnswept*cosd(sweep_deg)^0.25;
    e = min(max(e,0.60),0.95);
    K = 1/(pi*e*AR);
    CD = CD0+K*CL^2;
    LDdragPolar = CL/CD;
    TWcruise = CD/CL;

    rhoClimb = isaDensity(climbAltitude_ft);
    Vclimb = climbSpeed_kts*0.514444;
    qClimb = 0.5*rhoClimb*Vclimb^2;
    CLclimb = WS/qClimb;
    CDclimb = CD0+K*CLclimb^2;
    ROC_mps = requiredClimbRate_fpm*0.00508;
    TWclimb = CDclimb/CLclimb+ROC_mps/Vclimb;

    switch lower(string(LDmodelForMission))
        case "flowchart"
            LDused = LDcruiseFlow;
        case "dragpolar"
            LDused = LDdragPolar;
        case "conservative_min"
            LDused = min(LDcruiseFlow,LDdragPolar);
        otherwise
            error('Unknown LD model.');
    end

    aero.Swet_m2 = Swet;
    aero.SwetOverSref = SwetOverSref;
    aero.CD0 = CD0;
    aero.CLcruise = CL;
    aero.LDcruise_Used = LDused;
    aero.LDcruise_Flowchart = LDcruiseFlow;
    aero.LDcruise_DragPolar = LDdragPolar;
    aero.WingLoading_Nm2 = WS;
    aero.ThrustToWeightCruise = TWcruise;
    aero.ThrustToWeightClimb = TWclimb;
end

function takeoff = calculateTakeoffConstraints(WS_Nm2,AR,CD0,CLmaxTO, ...
    CD0inc,eTO,muRoll,CLgroundFraction,VLOFfactor,V2factor,obstacleHeight_m, ...
    fieldLengthFactor,maxFieldLength_m,altitude_ft,deltaISA_C,fanCount, ...
    requiredOEIGradient)

    % Field-length T/W by bisection.
    TWlo = 0.03;
    TWhi = 0.50;
    fHi = estimateTakeoffFieldLength(WS_Nm2,AR,CD0,CLmaxTO,CD0inc,eTO, ...
        muRoll,CLgroundFraction,VLOFfactor,V2factor,obstacleHeight_m, ...
        fieldLengthFactor,altitude_ft,deltaISA_C,TWhi);

    if ~isfinite(fHi) || fHi > maxFieldLength_m
        TWfield = Inf;
    else
        for k = 1:60
            TWmid = 0.5*(TWlo+TWhi);
            fMid = estimateTakeoffFieldLength(WS_Nm2,AR,CD0,CLmaxTO, ...
                CD0inc,eTO,muRoll,CLgroundFraction,VLOFfactor,V2factor, ...
                obstacleHeight_m,fieldLengthFactor,altitude_ft,deltaISA_C,TWmid);
            if fMid > maxFieldLength_m
                TWlo = TWmid;
            else
                TWhi = TWmid;
            end
        end
        TWfield = TWhi;
    end

    % Four-engine OEI second-segment requirement at V2.
    rho = takeoffDensity(altitude_ft,deltaISA_C);
    Vs = sqrt(2*WS_Nm2/(rho*CLmaxTO));
    V2 = V2factor*Vs;
    q2 = 0.5*rho*V2^2;
    CL2 = WS_Nm2/q2;
    Kto = 1/(pi*eTO*AR);
    CD2 = CD0+CD0inc+Kto*CL2^2;
    DW2 = CD2/CL2;
    remainingThrustFraction = (fanCount-1)/fanCount;
    TWoei = (DW2+requiredOEIGradient)/remainingThrustFraction;

    takeoff.TWtakeoffField = TWfield;
    takeoff.TWoei = TWoei;
end

function out = evaluateTakeoffAtTW(WS_Nm2,AR,CD0,CLmaxTO,CD0inc,eTO, ...
    muRoll,CLgroundFraction,VLOFfactor,V2factor,obstacleHeight_m, ...
    fieldLengthFactor,altitude_ft,deltaISA_C,fanCount,TW)

    out.FieldLength_m = estimateTakeoffFieldLength( ...
        WS_Nm2,AR,CD0,CLmaxTO,CD0inc,eTO,muRoll,CLgroundFraction, ...
        VLOFfactor,V2factor,obstacleHeight_m,fieldLengthFactor, ...
        altitude_ft,deltaISA_C,TW);

    rho = takeoffDensity(altitude_ft,deltaISA_C);
    Vs = sqrt(2*WS_Nm2/(rho*CLmaxTO));
    V2 = V2factor*Vs;
    q2 = 0.5*rho*V2^2;
    CL2 = WS_Nm2/q2;
    Kto = 1/(pi*eTO*AR);
    CD2 = CD0+CD0inc+Kto*CL2^2;
    DW2 = CD2/CL2;
    remainingThrustFraction = (fanCount-1)/fanCount;
    out.OEIGradient = remainingThrustFraction*TW-DW2;
end

function fieldLength_m = estimateTakeoffFieldLength(WS_Nm2,AR,CD0,CLmaxTO, ...
    CD0inc,eTO,muRoll,CLgroundFraction,VLOFfactor,V2factor,obstacleHeight_m, ...
    fieldLengthFactor,altitude_ft,deltaISA_C,TW)

    rho = takeoffDensity(altitude_ft,deltaISA_C);
    Vs = sqrt(2*WS_Nm2/(rho*CLmaxTO));
    Vlof = VLOFfactor*Vs;
    V2 = V2factor*Vs;

    Kto = 1/(pi*eTO*AR);
    CLground = CLgroundFraction*CLmaxTO;
    CDground = CD0+CD0inc+Kto*CLground^2;

    V = linspace(0.5,Vlof,300);
    q = 0.5*rho.*V.^2;
    LoverW = q*CLground/WS_Nm2;
    DoverW = q*CDground/WS_Nm2;
    normalFraction = max(1-LoverW,0);
    accel = 9.80665*(TW-DoverW-muRoll.*normalFraction);

    if any(accel <= 0) || ~all(isfinite(accel))
        fieldLength_m = Inf;
        return
    end

    % V dV = a ds
    groundRoll_m = trapz(V,V./accel);

    q2 = 0.5*rho*V2^2;
    CL2 = WS_Nm2/q2;
    CD2 = CD0+CD0inc+Kto*CL2^2;
    DW2 = CD2/CL2;
    climbGradientAEO = TW-DW2;
    if climbGradientAEO <= 0
        fieldLength_m = Inf;
        return
    end

    airborneDistance_m = obstacleHeight_m/climbGradientAEO;
    fieldLength_m = fieldLengthFactor*(groundRoll_m+airborneDistance_m);
end

function mission = calculateMissionFromW0(MTOW_kg,loadedPayloadLH2_kg, ...
    deliveredPayload_kg,payloadBoiloff_kg,fuelBoiloffFraction, ...
    oneWayRange_nmi,nonCruiseRangeAllowance,cruiseSpeed_kts,loiterSpeed_kts, ...
    LDcruise,reserveLoiter_min,contingencyFraction,etaFuelConditioning, ...
    etaFuelCell,etaInverter,etaMotor,etaDuctedFan,LHV)

    mission.Valid = false;
    etaOverall = etaFuelConditioning*etaFuelCell*etaInverter*etaMotor*etaDuctedFan;
    if etaOverall <= 0 || etaOverall >= 1 || LDcruise <= 0
        return
    end

    rangeEffective_nmi = oneWayRange_nmi*(1+nonCruiseRangeAllowance);
    [outBurn,massAfterOut] = cruiseRangeBurn( ...
        MTOW_kg,rangeEffective_nmi,LDcruise,etaOverall,LHV);

    payloadRemoved_kg = deliveredPayload_kg+payloadBoiloff_kg;
    massReturnStart_kg = massAfterOut-payloadRemoved_kg;
    if massReturnStart_kg <= 0
        return
    end

    [returnBurn,massAfterReturn] = cruiseRangeBurn( ...
        massReturnStart_kg,rangeEffective_nmi,LDcruise,etaOverall,LHV);

    nominalBurn = outBurn+returnBurn;
    contingencyH2 = contingencyFraction*nominalBurn;
    loiterReserve = loiterTimeBurn( ...
        massAfterReturn,reserveLoiter_min,loiterSpeed_kts,LDcruise, ...
        etaOverall,LHV);

    usableMissionLH2 = outBurn+returnBurn+contingencyH2+loiterReserve;
    missionLH2Loaded = usableMissionLH2/(1-fuelBoiloffFraction);

    mission.Valid = true;
    mission.MissionLH2Loaded_kg = missionLH2Loaded;
    mission.TotalLH2AtOrigin_kg = loadedPayloadLH2_kg+missionLH2Loaded;
    mission.OutboundH2Burn_kg = outBurn;
    mission.ReturnH2Burn_kg = returnBurn;
    mission.ContingencyH2_kg = contingencyH2;
    mission.LoiterReserveH2_kg = loiterReserve;
end

function prop = sizeFuelCellElectricSystem(MTOW_kg,LDcruise,cruiseSpeed_kts, ...
    climbSpeed_kts,TWdesign,etaFuelCell,etaInverter,etaMotor,etaDuctedFan, ...
    specificPower_FC_kWkg,specificPower_MotorFan_kWkg, ...
    specificPower_Electrical_kWkg,thermalSpecific_kWkg, ...
    fuelConditioningMassFracFC,fanCount)

    W = MTOW_kg*9.80665;
    Vcr = cruiseSpeed_kts*0.514444;
    Dcr = W/LDcruise;
    PusefulCruise_W = Dcr*Vcr;
    PfanCruise_W = PusefulCruise_W/etaDuctedFan;

    installedThrust_N = TWdesign*W;
    Vclimb = climbSpeed_kts*0.514444;
    PfanSizing_W = installedThrust_N*Vclimb/etaDuctedFan;
    Pinstalled_W = max(PfanCruise_W,PfanSizing_W);

    PelectricInstalled_W = Pinstalled_W/(etaMotor*etaInverter);
    PelectricCruise_W = PfanCruise_W/(etaMotor*etaInverter);

    mFC_kg = (PelectricInstalled_W/1000)/specificPower_FC_kWkg;
    mMotorFan_kg = (Pinstalled_W/1000)/specificPower_MotorFan_kWkg;
    mElectrical_kg = (PelectricInstalled_W/1000)/specificPower_Electrical_kWkg;
    Qwaste_W = PelectricCruise_W*(1/etaFuelCell-1);
    mThermal_kg = (Qwaste_W/1000)/thermalSpecific_kWkg;
    mFuelConditioning_kg = fuelConditioningMassFracFC*mFC_kg;

    prop.InstalledThrust_kN = installedThrust_N/1000;
    prop.ThrustPerFan_kN = installedThrust_N/1000/fanCount;
    prop.InstalledPower_MW = Pinstalled_W/1e6;
    prop.PowerPerFan_MW = Pinstalled_W/1e6/fanCount;
    prop.FuelCellMass_kg = mFC_kg;
    prop.MotorFanMass_kg = mMotorFan_kg;
    prop.ElectricalSystemMass_kg = mElectrical_kg;
    prop.ThermalSystemMass_kg = mThermal_kg;
    prop.FuelConditioningMass_kg = mFuelConditioning_kg;
end

function empty = calculateEmptyMass(MTOW_kg,AR,sweep_deg,prop, ...
    baseStructureFractionMTOW,landingGearFractionMTOW, ...
    uavControlsAvionicsFractionMTOW,otherSystemsFractionMTOW, ...
    structureARExponent,sweepMassPenaltyPerDeg)

    mPropulsion = prop.FuelCellMass_kg+prop.MotorFanMass_kg+ ...
        prop.ElectricalSystemMass_kg+prop.ThermalSystemMass_kg+ ...
        prop.FuelConditioningMass_kg;

    ARfactor = (AR/6)^structureARExponent;
    sweepFactor = 1+sweepMassPenaltyPerDeg*max(sweep_deg-20,0);

    structureMass = baseStructureFractionMTOW*ARfactor*sweepFactor*MTOW_kg;
    landingGearMass = landingGearFractionMTOW*MTOW_kg;
    controlsAvionicsMass = uavControlsAvionicsFractionMTOW*MTOW_kg;
    otherSystemsMass = otherSystemsFractionMTOW*MTOW_kg;

    empty.StructureMass_kg = structureMass;
    empty.LandingGearMass_kg = landingGearMass;
    empty.ControlsAvionicsMass_kg = controlsAvionicsMass;
    empty.OtherSystemsMass_kg = otherSystemsMass;
    empty.PropulsionMass_kg = mPropulsion;
    empty.TotalEmptyMass_kg = structureMass+landingGearMass+ ...
        controlsAvionicsMass+otherSystemsMass+mPropulsion;
end

function bank = selectTankBank(mH2_kg,rhoLH2,fillFraction,countCandidates, ...
    aspectRatio,maxDiameter_m,maxLength_m)

    bank.Feasible = false;
    bank.NTanks = NaN;
    bank.Diameter_m = NaN;
    bank.Length_m = NaN;

    if mH2_kg <= 0
        bank.Feasible = true;
        bank.NTanks = 0;
        bank.Diameter_m = 0;
        bank.Length_m = 0;
        return
    end

    totalLiquidVolume = mH2_kg/(rhoLH2*fillFraction);

    for N = countCandidates
        volumeEach = totalLiquidVolume/N;
        coeff = pi*(2*aspectRatio-2/3);
        r = (volumeEach/coeff)^(1/3);
        D = 2*r;
        L = 2*r*aspectRatio;

        if D <= maxDiameter_m && L <= maxLength_m
            bank.Feasible = true;
            bank.NTanks = N;
            bank.Diameter_m = D;
            bank.Length_m = L;
            return
        end
    end
end

function [burn_kg,finalMass_kg] = cruiseRangeBurn(initialMass_kg,range_nmi, ...
    LD,etaOverall,LHV)
    g = 9.80665;
    R_m = range_nmi*1852;
    exponent = -g*R_m/(LD*etaOverall*LHV);
    finalMass_kg = initialMass_kg*exp(exponent);
    burn_kg = initialMass_kg-finalMass_kg;
end

function burn_kg = loiterTimeBurn(initialMass_kg,time_min,speed_kts,LD, ...
    etaOverall,LHV)
    g = 9.80665;
    V = speed_kts*0.514444;
    t = time_min*60;
    exponent = -g*V*t/(LD*etaOverall*LHV);
    finalMass_kg = initialMass_kg*exp(exponent);
    burn_kg = initialMass_kg-finalMass_kg;
end

function rho = isaDensity(altitude_ft)
    h = altitude_ft*0.3048;
    T0 = 288.15;
    p0 = 101325;
    g = 9.80665;
    R = 287.05287;
    lapse = 0.0065;

    if h <= 11000
        T = T0-lapse*h;
        p = p0*(T/T0)^(g/(R*lapse));
        rho = p/(R*T);
    else
        T11 = T0-lapse*11000;
        p11 = p0*(T11/T0)^(g/(R*lapse));
        T = T11;
        p = p11*exp(-g*(h-11000)/(R*T));
        rho = p/(R*T);
    end
end

function rho = takeoffDensity(altitude_ft,deltaISA_C)
    h = altitude_ft*0.3048;
    R = 287.05287;
    g = 9.80665;
    T0 = 288.15;
    p0 = 101325;
    lapse = 0.0065;

    if h <= 11000
        Tisa = T0-lapse*h;
        p = p0*(Tisa/T0)^(g/(R*lapse));
    else
        T11 = T0-lapse*11000;
        p11 = p0*(T11/T0)^(g/(R*lapse));
        Tisa = T11;
        p = p11*exp(-g*(h-11000)/(R*Tisa));
    end

    Tactual = Tisa+deltaISA_C;
    rho = p/(R*Tactual);
end

function [TankLayout,TankGroups,CGEnvelope] = buildDetailedTankCGModel( ...
    Baseline,rhoLH2,fillFraction,tankEff,ancillaryFrac, ...
    depthUtil,lengthUtil,nPayload,ARpayload,nMain,nTrim,mainFuelFraction, ...
    ARfuel,cgTargetFrac,trimOffsetFrac,structureCGfrac,landingCGfrac, ...
    controlsCGfrac,otherCGfrac,fcCGfrac,motorCGfrac,electricalCGfrac, ...
    thermalCGfrac,fuelConditioningCGfrac)

    C = Baseline.CenterbodyChord_m(1);
    centerbodySpan = Baseline.CenterbodySpanFraction(1)*Baseline.Span_m(1);
    maxD = depthUtil*C*Baseline.Centerbody_tc(1);
    maxL = lengthUtil*C;

    payloadH2 = Baseline.DeliveredPayload_t(1)*1000;
    fuelH2 = Baseline.MissionLH2Loaded_kg(1);

    % Three tank size classes: payload, main mission fuel, and trim/reserve.
    mainFuelH2 = mainFuelFraction*fuelH2;
    trimFuelH2 = fuelH2-mainFuelH2;

    pay = detailedTankGroup(payloadH2,nPayload,rhoLH2,fillFraction, ...
        ARpayload,tankEff,ancillaryFrac,maxD,maxL);
    main = detailedTankGroup(mainFuelH2,nMain,rhoLH2,fillFraction, ...
        ARfuel,tankEff,ancillaryFrac,maxD,maxL);
    trim = detailedTankGroup(trimFuelH2,nTrim,rhoLH2,fillFraction, ...
        ARfuel,tankEff,ancillaryFrac,maxD,maxL);

    % Empty-aircraft moment from major component groups. Propulsion is split
    % so the aft motor/fan mass is not treated as if it were at the same
    % station as the fuel-cell and electrical equipment.
    emptyMasses = [ ...
        Baseline.StructureMass_kg(1), ...
        Baseline.LandingGearMass_kg(1), ...
        Baseline.ControlsAvionicsMass_kg(1), ...
        Baseline.OtherSystemsMass_kg(1), ...
        Baseline.FuelCellMass_kg(1), ...
        Baseline.MotorFanMass_kg(1), ...
        Baseline.ElectricalSystemMass_kg(1), ...
        Baseline.ThermalSystemMass_kg(1), ...
        Baseline.FuelConditioningMass_kg(1)];
    emptyXfrac = [structureCGfrac,landingCGfrac,controlsCGfrac,otherCGfrac, ...
        fcCGfrac,motorCGfrac,electricalCGfrac,thermalCGfrac, ...
        fuelConditioningCGfrac];
    emptyMoment = sum(emptyMasses.*(emptyXfrac*C));
    emptyMass = sum(emptyMasses);

    % Solve the common storage centroid required to place the fully loaded
    % aircraft at the conceptual target CG. Payload and main-fuel tanks are
    % centered here; trim tanks are placed symmetrically fore and aft.
    storageMass = payloadH2+fuelH2+pay.GroupTankMass_kg+ ...
        main.GroupTankMass_kg+trim.GroupTankMass_kg;
    takeoffMassFromParts = emptyMass+storageMass;
    xTarget = cgTargetFrac*C;
    xStorage = (xTarget*takeoffMassFromParts-emptyMoment)/storageMass;
    xTrimForward = xStorage-trimOffsetFrac*C;
    xTrimAft = xStorage+trimOffsetFrac*C;

    % Build individual tank list. Payload and main tanks are assumed to be
    % placed in left/right symmetric banks at the same longitudinal station.
    % The detailed lateral packing is intentionally left for CAD; y = 0 here
    % denotes a symmetric bank whose net lateral moment is zero.
    IDs = strings(0,1); Roles = strings(0,1); H2Cap = []; TankMass = [];
    Vol = []; AR = []; D = []; L = []; X = []; Y = []; GeometryOK = [];

    for i = 1:nPayload
        IDs(end+1,1) = "P"+string(i); %
        Roles(end+1,1) = "Payload"; %
        H2Cap(end+1,1) = pay.H2PerTank_kg; %
        TankMass(end+1,1) = pay.TankMassPerTank_kg; %
        Vol(end+1,1) = pay.VolumePerTank_m3; %
        AR(end+1,1) = ARpayload; %
        D(end+1,1) = pay.Diameter_m; %
        L(end+1,1) = pay.Length_m; %
        X(end+1,1) = xStorage; %
        Y(end+1,1) = 0; %
        GeometryOK(end+1,1) = pay.GeometryFeasible; %
    end
    for i = 1:nMain
        IDs(end+1,1) = "F"+string(i); %
        Roles(end+1,1) = "MainFuel"; %
        H2Cap(end+1,1) = main.H2PerTank_kg; %
        TankMass(end+1,1) = main.TankMassPerTank_kg; %
        Vol(end+1,1) = main.VolumePerTank_m3; %
        AR(end+1,1) = ARfuel; %
        D(end+1,1) = main.Diameter_m; %
        L(end+1,1) = main.Length_m; %
        X(end+1,1) = xStorage; %
        Y(end+1,1) = 0; %
        GeometryOK(end+1,1) = main.GeometryFeasible; 
    end
    for i = 1:nTrim
        IDs(end+1,1) = "T"+string(i); 
        Roles(end+1,1) = "TrimFuel"; 
        H2Cap(end+1,1) = trim.H2PerTank_kg;
        TankMass(end+1,1) = trim.TankMassPerTank_kg; 
        Vol(end+1,1) = trim.VolumePerTank_m3; 
        AR(end+1,1) = ARfuel; 
        D(end+1,1) = trim.Diameter_m; 
        L(end+1,1) = trim.Length_m; 
        if i <= nTrim/2
            X(end+1,1) = xTrimForward; 
        else
            X(end+1,1) = xTrimAft; 
        end
        Y(end+1,1) = 0;
        GeometryOK(end+1,1) = trim.GeometryFeasible;
    end

    TankLayout = table(IDs,Roles,H2Cap,TankMass,Vol,AR,D,L,X,Y,GeometryOK, ...
        'VariableNames',{'TankID','Role','H2Capacity_kg','TankHardwareMass_kg', ...
        'EnvelopeVolume_m3','AspectRatio','Diameter_m','Length_m','x_m','y_m', ...
        'IndividualGeometryFeasible'});
    TankLayout.x_over_C = TankLayout.x_m/C;

    TankGroups = table( ...
        ["Payload";"MainFuel";"TrimFuel"], ...
        [nPayload;nMain;nTrim], ...
        [pay.H2PerTank_kg;main.H2PerTank_kg;trim.H2PerTank_kg], ...
        [pay.TankMassPerTank_kg;main.TankMassPerTank_kg;trim.TankMassPerTank_kg], ...
        [pay.VolumePerTank_m3;main.VolumePerTank_m3;trim.VolumePerTank_m3], ...
        [pay.Diameter_m;main.Diameter_m;trim.Diameter_m], ...
        [pay.Length_m;main.Length_m;trim.Length_m], ...
        [pay.GeometryFeasible;main.GeometryFeasible;trim.GeometryFeasible], ...
        'VariableNames',{'Group','Count','H2PerTank_kg','TankMassPerTank_kg', ...
        'VolumePerTank_m3','Diameter_m','Length_m','GeometryFeasible'});

    % Mission-state fuel remaining. Payload is dropped only after arrival.
    fuel0 = fuelH2;
    fuelArrival = max(fuel0-Baseline.OutboundH2Burn_kg(1),0);
    fuelMidReturn = max(fuelArrival-0.5*Baseline.ReturnH2Burn_kg(1),0);
    fuelLanding = max(fuelArrival-Baseline.ReturnH2Burn_kg(1),0);

    state = ["Takeoff";"Arrival before delivery";"After payload delivery"; ...
        "Mid-return";"Landing with reserve"];
    payloadRemaining = [payloadH2;payloadH2;0;0;0];
    fuelRemaining = [fuel0;fuelArrival;fuelArrival;fuelMidReturn;fuelLanding];

    % Tank hardware always remains onboard. Its centroid is xStorage because
    % forward/aft trim tank hardware is symmetric.
    tankHardwareMass = pay.GroupTankMass_kg+main.GroupTankMass_kg+ ...
        trim.GroupTankMass_kg;
    tankHardwareMoment = ...
        (pay.GroupTankMass_kg+main.GroupTankMass_kg)*xStorage + ...
        0.5*trim.GroupTankMass_kg*xTrimForward + ...
        0.5*trim.GroupTankMass_kg*xTrimAft;

    Nstate = numel(state);
    CGx = zeros(Nstate,1); CGfrac = zeros(Nstate,1); CGshift = zeros(Nstate,1);
    MainFuel = zeros(Nstate,1); FwdTrim = zeros(Nstate,1); AftTrim = zeros(Nstate,1);
    StateMass = zeros(Nstate,1);

    mainCap = mainFuelH2;
    trimPairCap = 0.5*trimFuelH2;
    for k = 1:Nstate
        fixedMass = emptyMass+tankHardwareMass+payloadRemaining(k);
        fixedMoment = emptyMoment+tankHardwareMoment+payloadRemaining(k)*xStorage;
        [MainFuel(k),FwdTrim(k),AftTrim(k),CGx(k)] = allocateFuelForTargetCG( ...
            fuelRemaining(k),mainCap,trimPairCap,xStorage,xTrimForward,xTrimAft, ...
            fixedMass,fixedMoment,xTarget);
        StateMass(k) = fixedMass+fuelRemaining(k);
        CGfrac(k) = CGx(k)/C;
        CGshift(k) = 100*(CGfrac(k)-cgTargetFrac);
    end

    CGEnvelope = table(state,StateMass,payloadRemaining,fuelRemaining, ...
        MainFuel,FwdTrim,AftTrim,CGx,CGfrac,CGshift, ...
        'VariableNames',{'State','AircraftMass_kg','PayloadH2_kg', ...
        'MissionFuelRemaining_kg','MainFuelRemaining_kg', ...
        'ForwardTrimFuel_kg','AftTrimFuel_kg','CGx_m','CGx_over_C', ...
        'CGShift_pctChord'});

    % Add useful layout metadata as repeated columns in the group summary.
    TankGroups.MaxAllowedDiameter_m(:) = maxD;
    TankGroups.MaxAllowedLength_m(:) = maxL;
    TankGroups.CenterbodySpan_m(:) = centerbodySpan;
    TankGroups.StorageCentroid_x_m(:) = xStorage;
    TankGroups.StorageCentroid_x_over_C(:) = xStorage/C;
end

function group = detailedTankGroup(totalH2_kg,N,rhoLH2,fillFraction,AR, ...
    tankEff,ancillaryFrac,maxD,maxL)
    group.H2PerTank_kg = totalH2_kg/N;
    group.VolumePerTank_m3 = group.H2PerTank_kg/(rhoLH2*fillFraction);
    coeff = pi*(2*AR-2/3);
    r = (group.VolumePerTank_m3/coeff)^(1/3);
    group.Diameter_m = 2*r;
    group.Length_m = 2*r*AR;
    bareTankPerTank_kg = group.H2PerTank_kg*(1/tankEff-1);
    group.TankMassPerTank_kg = bareTankPerTank_kg*(1+ancillaryFrac);
    group.GroupTankMass_kg = N*group.TankMassPerTank_kg;
    group.GeometryFeasible = group.Diameter_m <= maxD && group.Length_m <= maxL;
end

function [mainFuel,forwardTrim,aftTrim,cg] = allocateFuelForTargetCG( ...
    totalFuel,mainCapacity,trimPairCapacity,xMain,xForward,xAft, ...
    fixedMass,fixedMoment,xTarget)

    if totalFuel <= 0
        mainFuel = 0; forwardTrim = 0; aftTrim = 0;
        cg = fixedMoment/fixedMass;
        return
    end

    % Search only one scalar (main-fuel quantity); the two trim quantities
    % then follow from total fuel and the desired longitudinal moment. This
    % avoids requiring Optimization Toolbox.
    mainMin = max(0,totalFuel-2*trimPairCapacity);
    mainMax = min(totalFuel,mainCapacity);
    mainGrid = linspace(mainMin,mainMax,1001);

    bestErr = Inf;
    mainFuel = mainMin; forwardTrim = 0; aftTrim = totalFuel-mainMin;
    cg = NaN;

    for j = 1:numel(mainGrid)
        fm = mainGrid(j);
        trimTotal = totalFuel-fm;

        % Required aft-minus-forward trim mass for the target moment.
        desiredFuelMoment = xTarget*(fixedMass+totalFuel)-fixedMoment;
        denom = xAft-xForward;
        if abs(denom) < eps
            fwd = 0.5*trimTotal;
        else
            % fuel moment = fm*xMain + fwd*xForward + aft*xAft
            % with aft = trimTotal-fwd
            fwdTarget = (fm*xMain+trimTotal*xAft-desiredFuelMoment)/denom;
            fwdMin = max(0,trimTotal-trimPairCapacity);
            fwdMax = min(trimPairCapacity,trimTotal);
            fwd = min(max(fwdTarget,fwdMin),fwdMax);
        end
        aft = trimTotal-fwd;

        moment = fixedMoment+fm*xMain+fwd*xForward+aft*xAft;
        cgTrial = moment/(fixedMass+totalFuel);
        err = abs(cgTrial-xTarget);
        if err < bestErr
            bestErr = err;
            mainFuel = fm;
            forwardTrim = fwd;
            aftTrim = aft;
            cg = cgTrial;
        end
    end
end

function design = initializeDesign()
    design.Converged = false;
    design.FailureReason = "";
    design.Iterations = 0;
    design.ConvergenceError = Inf;
    design.MTOW_kg = NaN;
    design.EmptyMass_kg = NaN;
    design.WingLoading_Nm2 = NaN;
    design.WingArea_m2 = NaN;
    design.Span_m = NaN;
    design.CenterbodyChord_m = NaN;
    design.OuterRootChord_m = NaN;
    design.TipChord_m = NaN;
    design.CenterbodySpan_m = NaN;
    design.MAC_m = NaN;
    design.CD0 = NaN;
    design.InducedDragK = NaN;
    design.GrossVolumeUpperBound_m3 = NaN;
    design.MassClosureFraction = NaN;
    design.ThrustToWeightCruise = NaN;
    design.ThrustToWeightClimb = NaN;
    design.ThrustToWeightTakeoffField = NaN;
    design.ThrustToWeightOEI = NaN;
    design.ThrustToWeightDesign = NaN;
    design.InstalledThrust_kN = NaN;
    design.ThrustPerFan_kN = NaN;
    design.InstalledPower_MW = NaN;
    design.PowerPerFan_MW = NaN;
    design.TakeoffFieldLength_m = NaN;
    design.OEISecondSegmentGradient = NaN;
    design.StallSpeed_kts = NaN;
    design.ApproachSpeed_kts = NaN;
    design.CruiseCL = NaN;
    design.LDcruise_Used = NaN;
    design.MissionLH2Loaded_kg = NaN;
    design.TotalLH2AtOrigin_kg = NaN;
    design.OutboundH2Burn_kg = NaN;
    design.ReturnH2Burn_kg = NaN;
    design.ContingencyH2_kg = NaN;
    design.LoiterReserveH2_kg = NaN;
    design.StructureMass_kg = NaN;
    design.LandingGearMass_kg = NaN;
    design.ControlsAvionicsMass_kg = NaN;
    design.OtherSystemsMass_kg = NaN;
    design.FuelCellMass_kg = NaN;
    design.MotorFanMass_kg = NaN;
    design.ElectricalSystemMass_kg = NaN;
    design.ThermalSystemMass_kg = NaN;
    design.FuelConditioningMass_kg = NaN;
    design.TotalTankSystemMass_kg = NaN;
    design.TotalTankVolume_m3 = NaN;
    design.TankPackagingFeasible = false;
end

%% V6.2 verification functions
function reason = nominalFailureReason(d,maxCL,maxApp,maxField,minOEI,enforceTank,massTolerance)
    if ~d.Converged
        reason = d.FailureReason;
        if strlength(reason)==0, reason="No mass convergence"; end
        return
    end
    causes = strings(0,1);
    if ~isfinite(d.MassClosureFraction) || d.MassClosureFraction>massTolerance
        causes(end+1)="Mass closure";
    end
    if ~(d.CruiseCL<=maxCL), causes(end+1)="Cruise CL"; end
    if ~(d.ApproachSpeed_kts<=maxApp), causes(end+1)="Approach speed"; end
    if ~(d.TakeoffFieldLength_m<=maxField), causes(end+1)="Takeoff field"; end
    if ~(d.OEISecondSegmentGradient+1e-10>=minOEI), causes(end+1)="OEI climb"; end
    if enforceTank && ~d.TankPackagingFeasible, causes(end+1)="Individual tank geometry"; end
    reason = strjoin(causes,"; ");
end

function T = screenCruise(B,M,Test,Req,etaFan)
    rows = struct([]); k=0;
    for i=1:height(M)
        W=M.AircraftMass_kg(i)*9.80665;
        for h=Test.CruiseAltitude_ft
            rho=isaDensity(h);
            temp=288.15-0.0065*h*0.3048; % troposphere in this envelope
            for v=Test.CruiseSpeed_kts
                k=k+1; V=v*0.514444; q=0.5*rho*V^2;
                CL=W/(q*B.WingArea_m2); CD=B.CD0+B.InducedDragK*CL^2;
                D=q*B.WingArea_m2*CD; P=D*V/etaFan;
                r.State=M.State(i); r.AircraftMass_kg=M.AircraftMass_kg(i);
                r.Altitude_ft=h; r.Speed_kts=v; r.Mach=V/sqrt(1.4*287.05287*temp);
                mu=1.716e-5*(temp/273.15)^1.5*(273.15+110.4)/(temp+110.4);
                r.Re_MAC=rho*V*B.MAC_m/mu;
                r.CL=CL; r.CD=CD; r.LD=CL/CD;
                r.ThrustRequired_kN=D/1000; r.ShaftPowerRequired_MW=P/1e6;
                r.ThrustNameplateMargin_kN=B.InstalledThrust_kN-D/1000;
                r.PowerNameplateMargin_MW=B.InstalledPower_MW-P/1e6;
                r.LiftScreenPass=CL<=Req.MaxCruiseCL;
                r.NameplateScreenPass=r.ThrustNameplateMargin_kN>=0 && r.PowerNameplateMargin_MW>=0;
                r.ScreenPass=r.LiftScreenPass && r.NameplateScreenPass;
                r.ActualThrustAvailable_kN=NaN; r.ActualPowerAvailable_MW=NaN;
                r.ActualFlightFeasibility="NOT EVALUATED";
                if isempty(rows)
                    rows = r;
                else
                    rows(k) = r;
                end
            end
        end
    end
    T=struct2table(rows);
end

function T = screenField(B,M,Test,Req,CLmaxTO,CDinc,eTO,mu,CLground, ...
    VLOFfactor,V2factor,hobs,fieldFactor,etaFan,CLmaxLanding)
    rows=struct([]); k=0;
    % Two departures using the same installed propulsion and wing geometry.
    stateNames=["Origin departure","Return departure"];
    masses=[B.MTOW_kg,M.AircraftMass_kg(3)];
    landingMasses=[M.AircraftMass_kg(2),M.AircraftMass_kg(end)];
    for i=1:2
        W=masses(i)*9.80665; WS=W/B.WingArea_m2;
        for h=Test.AirportElevation_ft
            for dT=Test.DeltaISA_C
                rho=takeoffDensity(h,dT);
                for f=Test.ThrustRatingFraction
                    k=k+1;
                    TW=f*B.InstalledThrust_kN*1000/W;
                    a=evaluateTakeoffAtTW(WS,B.AspectRatio,B.CD0,CLmaxTO,CDinc,eTO,mu, ...
                        CLground,VLOFfactor,V2factor,hobs,fieldFactor,h,dT,Req.FanCount,TW);
                    V2=V2factor*sqrt(2*WS/(rho*CLmaxTO));
                    % Check whether the assumed thrust would exceed nominal shaft power.
                    % No fan map; the field integration still assumes constant thrust.
                    P=f*B.InstalledThrust_kN*1000*V2/etaFan/1e6;
                    r.State=stateNames(i); r.DepartureMass_kg=masses(i);
                    r.AirportElevation_ft=h; r.DeltaISA_C=dT; r.Density_kgm3=rho;
                    r.ThrustRatingFraction=f; r.AssumedThrust_kN=f*B.InstalledThrust_kN;
                    r.AEOTakeoff_m=a.FieldLength_m; r.OEIGradient_pct=100*a.OEIGradient;
                    r.V2_TAS_kts=V2/0.514444; r.AssumedShaftPowerAtV2_MW=P;
                    r.TakeoffMargin_m=Req.MaxTakeoffField_m-a.FieldLength_m;
                    r.OEIGradientMargin_pct=100*(a.OEIGradient-Req.OEISecondSegmentGradient);
                    r.TakeoffScreenPass=isfinite(a.FieldLength_m)&&r.TakeoffMargin_m>=0;
                    r.OEIScreenPass=r.OEIGradientMargin_pct>=-1e-8;
                    r.NameplatePowerScreenPass=P<=B.InstalledPower_MW+1e-8;
                    r.ScreenPass=r.TakeoffScreenPass && r.OEIScreenPass && r.NameplatePowerScreenPass;
                    r.PairedLandingMass_kg=landingMasses(i);
                    r.PairedLandingApproachTAS_kts=1.3*sqrt(2*landingMasses(i)*9.80665/ ...
                        (rho*B.WingArea_m2*CLmaxLanding))/0.514444;
                    r.PairedLandingApproachEAS_kts=r.PairedLandingApproachTAS_kts*sqrt(rho/1.225);
                    r.ActualFieldCompliance="NOT EVALUATED";
                    if isempty(rows)
                        rows = r;
                    else
                        rows(k) = r;
                    end
                end
            end
        end
    end
    T=struct2table(rows);
end

function T = screenMission(B,Req,Test,eta,LHV,preHold)
    % One-at-a-time sensitivities plus one combined adverse case.
    % The same aircraft, tank capacity and rated MTOW are retained. Uses V5
    % equivalent-range and constant-L/D assumptions, not a segment solver.
    % Each row: payload t, headwind kt, drag multiplier, efficiency multiplier,
    % extra ground hold hr, fractional boiloff rate (% per day).
    base=[Req.Payload_t,0,1,1,0,0]; X=base; labels="Nominal";
    for v=Test.Payload_t
        if v~=base(1), x=base; x(1)=v; X(end+1,:)=x; labels(end+1,1)="Payload"; end
    end
    for v=Test.HeadwindEachLeg_kts
        if v~=0, x=base; x(2)=v; X(end+1,:)=x; labels(end+1,1)="Headwind both legs"; end
    end
    for v=Test.DragMultiplier
        if v~=1, x=base; x(3)=v; X(end+1,:)=x; labels(end+1,1)="Drag growth"; end
    end
    for v=Test.EfficiencyMultiplier
        if v~=1, x=base; x(4)=v; X(end+1,:)=x; labels(end+1,1)="Efficiency degradation"; end
    end
    for h=Test.GroundHold_hr
        for rate=Test.Boiloff_pct_day
            if rate>0
                x=base; x(5)=h; x(6)=rate; X(end+1,:)=x; labels(end+1,1)="Boiloff / additional hold";
            end
        end
    end
    X(end+1,:)=[Req.Payload_t,50,1.10,0.90,12,0.5]; labels(end+1,1)="Combined adverse";
    rows=struct([]);
    for i=1:size(X,1)
        x=X(i,:); payload=x(1)*1000; wind=x(2); ld=B.LDcruise/x(3); eff=eta*x(4);
        flightLeg_hr=Req.OneWayRange_nmi/(Req.CruiseSpeed_kts-wind);
        extraRange=Req.OneWayRange_nmi*(1+Req.NonCruiseRangeAllowance)* ...
            Req.CruiseSpeed_kts/(Req.CruiseSpeed_kts-wind);
        payloadLossFraction=1-exp(-x(6)/100*(preHold+flightLeg_hr+x(5))/24);
        fuelLossFraction=1-exp(-x(6)/100*(preHold+2*flightLeg_hr+x(5)+Req.ReserveLoiter_min/60)/24);
        payloadLoaded=payload/(1-payloadLossFraction);
        fuelCap=B.MissionLH2Loaded_kg;
        % Start from the reported baseline MTOW to keep nominal round-trip
        % fuel equations exactly comparable; closure error reported separately.
        W0=B.MTOW_kg-B.DeliveredPayload_t*1000+payloadLoaded;
        [out,afterOut]=cruiseRangeBurn(W0,extraRange,ld,eff,LHV);
        returnStart=afterOut-payloadLoaded;
        [ret,afterReturn]=cruiseRangeBurn(returnStart,extraRange,ld,eff,LHV);
        reserve=loiterTimeBurn(afterReturn,Req.ReserveLoiter_min,Req.LoiterSpeed_kts,ld,eff,LHV);
        required=(out+ret+Req.ContingencyFraction*(out+ret)+reserve)/(1-fuelLossFraction);
        r.Scenario=labels(i); r.DeliveredPayload_t=x(1); r.HeadwindEachLeg_kts=wind;
        r.DragMultiplier=x(3); r.EfficiencyMultiplier=x(4); r.AdditionalGroundHold_hr=x(5);
        r.Boiloff_pct_day=x(6); r.LoadedPayload_kg=payloadLoaded;
        r.AssumedDepartureMass_kg=W0; r.OutboundBurn_kg=out; r.ReturnBurn_kg=ret;
        r.ReserveBurn_kg=reserve; r.RequiredFuelLoaded_kg=required;
        r.FuelCapacity_kg=fuelCap; r.FuelMargin_kg=fuelCap-required;
        r.PayloadCapacityPass=payloadLoaded<=B.DeliveredPayload_t*1000+1e-6;
        r.MTOWScreenPass=W0<=B.MTOW_kg+1e-6;
        r.FuelScreenPass=r.FuelMargin_kg>=-1e-6;
        r.ScreenPass=r.PayloadCapacityPass && r.MTOWScreenPass && r.FuelScreenPass;
        if isempty(rows)
            rows = r;
        else
            rows(i) = r;
        end
    end
    T=struct2table(rows);
end

function T = verifyV6(B,Req,M,Tanks,Groups,Cruise,Field,Mission)
    % A PASS applies only to the explicitly described calculation, not to
    % certification or unimplemented physics. All future checks remain open.
    % Initialize from the first populated row, not a fieldless struct.
    rows=checkRow("MIS-01","Nominal unrefueled range and reserves","Current", ...
        double(Mission.ScreenPass(1)),1,"boolean",">=","Equivalent-range fuel budget; not segmented flight");
    rows(end+1)=checkRow("MIS-02","Delivered payload","Current",B.DeliveredPayload_t,Req.Payload_t,"t",">=","Nominal model");
    rows(end+1)=checkRow("MIS-03","Cruise speed lower bound","Current",Req.CruiseSpeed_kts,Req.CruiseSpeedRange_kts(1),"kt TAS",">=","Input consistency");
    rows(end+1)=checkRow("MIS-04","Cruise speed upper bound","Current",Req.CruiseSpeed_kts,Req.CruiseSpeedRange_kts(2),"kt TAS","<=","Input consistency");
    rows(end+1)=checkRow("MIS-05","Cruise altitude lower bound","Current",Req.CruiseAltitude_ft,Req.CruiseAltitudeRange_ft(1),"ft",">=","Input consistency");
    rows(end+1)=checkRow("MIS-06","Cruise altitude upper bound","Current",Req.CruiseAltitude_ft,Req.CruiseAltitudeRange_ft(2),"ft","<=","Input consistency");
    rows(end+1)=checkRow("WT-01","Mass closure residual","Current",B.MassClosureFraction,Req.MassClosureTolerance,"fraction","<=","Final component mass balance");
    rows(end+1)=checkRow("PER-01","Nominal AEO takeoff field","Current",B.TakeoffFieldLength_m,Req.MaxTakeoffField_m,"m","<=","Constant thrust, dry runway, conceptual");
    rows(end+1)=checkRow("PER-02","Nominal OEI second-segment gradient","Current",100*B.OEISecondSegmentGradient,100*Req.OEISecondSegmentGradient,"%",">=","No failed-fan drag or verified thrust map");
    rows(end+1)=checkRow("PER-03","Nominal conservative approach speed","Current",B.ApproachSpeed_kts,Req.MaxApproachSpeed_kts,"kt EAS","<=","Assumed CLmax at MTOW and sea level");
    rows(end+1)=checkRow("PER-04","Mission-state approach speed","Current",max(M.ApproachSpeed_kts),Req.MaxApproachSpeed_kts,"kt EAS","<=","Assumed landing CLmax");
    rows(end+1)=checkRow("PER-05","Nominal cruise CL","Current",B.CruiseCL,Req.MaxCruiseCL,"-","<=","Parabolic polar");
    rows(end+1)=checkRow("PER-06","Cruise/climb design thrust margin","Current",B.ThrustToWeightDesign, ...
        Req.ThrustMarginCruiseClimb*max(B.ThrustToWeightCruise,B.ThrustToWeightClimb),"T/W",">=","Required thrust vs rated thrust only");
    rows(end+1)=checkRow("VOL-01","Detailed individual tank dimensions","Current",double(all(Groups.GeometryFeasible)),1,"boolean",">=","Diameter and length only");
    rows(end+1)=checkRow("VOL-02","Tank volume vs gross geometric ceiling","Screen",B.TotalTankVolume_m3,B.GrossVolumeUpperBound_m3,"m^3","<=","Necessary condition only; no walls or packing");
    rows(end+1)=checkRow("VOL-03","Tank longitudinal reference-chord fit","Screen",double(all(Tanks.WithinReferenceChord)),1,"boolean",">=","Assumes tanks parallel to centerbody chord; CAD layout pending");
    rows(end+1)=checkRow("VOL-04","Number of tank size classes","Target",height(Groups),Req.MaxDistinctTankSizes,"classes","<=","Detailed conceptual arrangement");
    rows(end+1)=checkRow("ROB-01","Cruise grid screening coverage","Proposed",nnz(Cruise.ScreenPass),height(Cruise),"cases",">=","Rated thrust/power and CL only; grid not a required all-point envelope");
    rows(end+1)=checkRow("ROB-02","Field scenario screening coverage","Proposed",nnz(Field.ScreenPass),height(Field),"cases",">=","Assumed thrust fractions; dry AEO and simplified OEI");
    % Exclude payload cases from adverse-mission coverage: 25 t is a trade
    % candidate, not a mandatory capability of the 20 t selected design.
    idx=Mission.Scenario~="Payload";
    rows(end+1)=checkRow("ROB-03","Adverse mission fuel screening coverage","Proposed",nnz(Mission.ScreenPass(idx)),nnz(idx),"cases",">=","Fixed capacity; constant L/D; scenarios not yet mandatory");
    pending={ ...
        "CFG-01","Report propulsion architecture reconciliation","Current","GTF SWITCH vs fuel-cell electric"; ...
        "CFG-02","Report storage architecture reconciliation","Current","300 bar gaseous vs LH2"; ...
        "MIS-07","Segmented mission fuel and alternate diversion","Required","Actual fuel-flow deck and reserve basis"; ...
        "PER-07","Accelerate-stop and accelerate-go distance","Required","V1, braking, OEI takeoff path"; ...
        "PER-08","Landing field distance and go-around","Required","Landing configuration, thrust, brakes"; ...
        "PER-09","Additional OEI climb segments and drift-down","Required","Propulsion deck, configuration drag"; ...
        "PER-10","Actual thrust and power available","Required","Altitude, speed, temperature, failure maps"; ...
        "PER-11","Crosswind, wet runway and minimum control speed","Required","Runway and directional-control model"; ...
        "AER-01","Actual high-lift and trimmed aerodynamic polars","Required","Airfoil/CFD or wind-tunnel data"; ...
        "STAB-01","Static margin and validated CG limits","Required","Neutral point and MAC reference"; ...
        "STAB-02","Pitch, roll, yaw and OEI control authority","Required","Control-surface sizing and derivatives"; ...
        "STAB-03","Dynamic stability and handling","Required","6-DOF model"; ...
        "STR-01","Structural maneuver and gust sizing","Required","Load distribution and structural model"; ...
        "STR-02","Fatigue and aeroelasticity","Required","Structural model and design speeds"; ...
        "GEAR-01","Landing gear loads, geometry and brake energy","Required","Gear sizing, landing and rejected takeoff"; ...
        "VOL-05","Full 3D aircraft packaging","Required","Airfoil sections, tank/support clearance, equipment volumes"; ...
        "H2-01","Cryogenic tank integrity and thermal losses","Required","Pressure, insulation and thermal model"; ...
        "H2-02","Fuel-transfer and partial offload CG constraints","Required","Actual tank locations, flow and ground stability"; ...
        "SYS-01","Subsystem mass, power and volume budget","Required","Component data and reserve margin"; ...
        "SYS-02","Peak and degraded heat rejection","Required","Heat exchanger and thermal model"; ...
        "SAFE-01","Failure cases and system safety","Required","FHA/FMEA, independent buses and redundancy"; ...
        "APT-01","Airport pavement, clearance and runway compatibility","Required","Airport-specific infrastructure"};
    for j=1:size(pending,1)
        rows(end+1)=checkRow(pending{j,1},pending{j,2},pending{j,3},NaN,NaN,"-","-",pending{j,4});
    end
    T=struct2table(rows);
end

function r=checkRow(id,requirement,classification,actual,limit,units,op,note)
    r.ID=string(id); r.Requirement=string(requirement); r.Classification=string(classification);
    r.Actual=actual; r.Limit=limit; r.Units=string(units); r.Margin=NaN;
    r.Status="NOT EVALUATED"; r.Basis=string(note);
    if isnan(actual)||isnan(limit), return; end
    if op==">=", r.Margin=actual-limit;
    elseif op=="<=", r.Margin=limit-actual;
    else, return; end
    if r.Margin>=-1e-8, r.Status="PASS"; else, r.Status="FAIL"; end
end
