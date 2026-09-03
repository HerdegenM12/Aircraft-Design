# Aircraft-Design
from pathlib import Path

readme = r"""# Long-Range Hydrogen Transport UAV

## AEE 468 Aircraft Design Project

This repository contains the conceptual design and MATLAB sizing tools for a **large unmanned hydrogen transport aircraft** intended to move hydrogen over long distances while minimizing transportation cost per delivered ton-mile.

The current concept is a **blended-wing-body (BWB) UAV** using:

- **Cryogenic liquid hydrogen (LH₂) as the delivered payload**
- **Cryogenic LH₂ as the onboard propulsion-energy source**
- **PEM fuel-cell electric propulsion**
- **Electric ducted-fan propulsors**
- **Multiple cryogenic tank banks arranged to minimize center-of-gravity movement**
- A mission consisting of a **3,500 nmi outbound delivery flight and an unrefueled 3,500 nmi return flight**, plus reserves

The project is currently in the **conceptual aircraft sizing and architecture trade-study phase**. The MATLAB models are intended to evaluate aircraft-level feasibility and identify promising combinations of payload, dry mass, tank performance, wing geometry, propulsion power, and operating cost.

---

# Table of Contents

- [Project Objective](#project-objective)
- [Mission Requirements](#mission-requirements)
- [Current Aircraft Concept](#current-aircraft-concept)
- [Current Preliminary Baseline](#current-preliminary-baseline)
- [System Architecture](#system-architecture)
- [Hydrogen Storage Strategy](#hydrogen-storage-strategy)
- [Center-of-Gravity Strategy](#center-of-gravity-strategy)
- [Aircraft Sizing Methodology](#aircraft-sizing-methodology)
- [Mission Energy Model](#mission-energy-model)
- [Cryogenic Tank Model](#cryogenic-tank-model)
- [Propulsion Model](#propulsion-model)
- [Aerodynamic Sizing](#aerodynamic-sizing)
- [Cost Model](#cost-model)
- [MATLAB Model](#matlab-model)
- [Repository Structure](#repository-structure)
- [How to Run](#how-to-run)
- [Important Inputs](#important-inputs)
- [Generated Outputs](#generated-outputs)
- [Interpreting the Results](#interpreting-the-results)
- [Design Assumptions](#design-assumptions)
- [Known Limitations](#known-limitations)
- [Planned Improvements](#planned-improvements)
- [Engineering Questions Still Open](#engineering-questions-still-open)
- [Project Status](#project-status)

---

# Project Objective

The primary objective is to design an unmanned aircraft capable of economically transporting hydrogen from a production location to a distant demand center.

The primary figure of merit is:

\[
\boxed{
C_{\mathrm{ton-mile}}
=
\frac{C_{\mathrm{round-trip}}}
{m_{\mathrm{payload,tons}}R_{\mathrm{delivery}}}
}
\]

where:

- \(C_{\mathrm{round-trip}}\) = total operating cost of the outbound and return mission
- \(m_{\mathrm{payload,tons}}\) = hydrogen delivered at the destination
- \(R_{\mathrm{delivery}}\) = one-way delivery distance

The aircraft must carry enough onboard hydrogen to:

1. Fly to the destination
2. Deliver the required hydrogen payload
3. Return to the point of origin without refueling
4. Retain sufficient emergency and contingency reserves

Unlike a conventional cargo aircraft, hydrogen is both the transported commodity and the aircraft's energy source. This makes aircraft mass, hydrogen consumption, tank mass, payload fraction, and transport cost strongly coupled.

---

# Mission Requirements

The current design study uses the following mission requirements.

| Requirement | Value |
|---|---:|
| Aircraft type | Unmanned UAV |
| One-way range | 3,500 nmi |
| Nominal round-trip range | 7,000 nmi |
| Cruise speed range | 200–300 kt TAS |
| Current design cruise speed | 250 kt TAS |
| Cruise altitude range | 18,000–30,000 ft |
| Current design altitude | 24,000 ft |
| Delivered hydrogen payload study | 10–25 metric tonnes |
| Current baseline payload | 15 metric tonnes |
| Return refueling | Not permitted |
| Propulsion energy source | Hydrogen |
| Primary objective | Minimum cost per delivered ton-mile |

The aircraft must also remain physically manufacturable, maintain acceptable center-of-gravity behavior, and be capable of operating from conventional commercial-airport infrastructure appropriate to the mission.

---

# Current Aircraft Concept

The current concept is a:

> **Large blended-wing-body hydrogen transport UAV using cryogenic LH₂ tanks and PEM fuel-cell electric ducted-fan propulsion.**

The BWB configuration is being investigated because it provides:

- High internal volume
- A wide centerbody for cryogenic tank integration
- Potentially high aerodynamic efficiency
- Large lifting area
- Flexible tank positioning around the aircraft center of gravity
- Good compatibility with distributed electric propulsion
- Reduced need for a long cylindrical fuselage

The aircraft is unmanned, allowing internal volume that would normally be allocated to passenger systems, a cockpit, cabin furnishings, and crew accommodations to instead be used for:

- Hydrogen tanks
- Fuel-cell systems
- Thermal-management equipment
- Electric power distribution
- Flight-control systems
- Structural tank supports

---

# Current Preliminary Baseline

The current working baseline is **not a frozen final design**. It is the best-balanced configuration identified from the current conceptual trade study.

| Parameter | Preliminary Baseline |
|---|---:|
| Configuration | Blended-wing-body UAV |
| Propulsion | PEM fuel-cell electric |
| Propulsors | Electric ducted fans |
| Hydrogen storage | All onboard H₂ stored as LH₂ |
| Delivered payload | 15 t LH₂ |
| Dry aircraft mass | 60,000 kg |
| Payload-tank gravimetric efficiency | 24% assumed |
| Propulsion-tank gravimetric efficiency | 22% assumed |
| Cruise speed | 250 kt |
| Cruise altitude | 24,000 ft |
| Preliminary \(L/D\) | 24 |
| Wing loading | 450 kg/m² |
| Aspect ratio | 6 |
| MTOW | ~256,000 kg |
| Wing area | ~569 m² |
| Wingspan | ~58.4 m |
| Installed propulsion power | ~31 MW |
| Total LH₂ loaded at origin | ~44.4 t |
| Total cryogenic tank volume | ~659 m³ |
| Preliminary operating cost | ~$3.77 / delivered ton-nmi |

These values are outputs of the current simplified aircraft model and are expected to change as the aerodynamic, structural, tank, propulsion, and airport-performance models become more detailed.

---

# System Architecture

The propulsion-energy path is:

```text
        CRYOGENIC LH2 STORAGE
                 |
                 v
        Fuel Conditioning /
            Vaporization
                 |
                 v
           Gaseous H2
                 |
                 v
        PEM Fuel-Cell Stack
                 |
                 v
          High-Voltage DC
                 |
                 v
             Inverter
                 |
                 v
         Electric Motor
                 |
                 v
        Electric Ducted Fan
                 |
                 v
              THRUST
