# <p align="center">🛰️ TR-SAT: Turkish Satellite Tracker</p>

<p align="center">
  <img src="https://img.shields.io/badge/MISSION-ACTIVE-success?style=for-the-badge&logo=spacex&logoColor=white" />
  <img src="https://img.shields.io/badge/PROPAGATOR-KEPLERIAN-blue?style=for-the-badge" />
  <img src="https://img.shields.io/badge/MATLAB-R2024-orange?style=for-the-badge&logo=mathworks" />
</p>

<p align="center">
  <b>The ultimate aerospace dashboard for real-time satellite intelligence and orbital visualization.</b>
  <br />
  <i>Engineering-grade orbital mechanics meets high-fidelity 3D visualization.</i>
</p>

---

## 🌌 Overview

**TR-SAT** is a state-of-the-art orbital tracking platform developed for the **AST105** course at the **University of Turkish Aeronautical Association**. It provides a unified interface to track national assets and thousands of global satellites using high-precision Keplerian propagation.

### 🚀 Core Intelligence
- 🛰️ **Unified Master Catalog:** Access 20,000+ objects from CelesTrak & Heavens-Above.
- 🇹🇷 **National Mission Focus:** Real-time tracking for Türksat 5A/5B/6A, İMECE, and Göktürk series.
- 🌍 **Precision Visualization:** WGS84 ellipsoid with axial tilt, rotational logic, and day/night shading.
- 📈 **Ground Track Engine:** Dynamic 2D sub-point mapping with historical trail projection.
- 💾 **Custom Telemetry:** Securely save and track user-defined satellite missions persistently.

---

## 🛠️ Tech Stack

- **Engine:** Unified Keplerian Propagation (SGP4/Two-Body Logic)
- **Visualization:** MATLAB 3D Graphics Engine with Gouraud Lighting
- **Data Pipeline:** TLE (Two-Line Element) parsing with TTL Caching
- **UI:** Full-screen (Maximized) High-Resolution Aerospace Dashboard

---

## 🛰️ National Mission Intelligence (TUA)

| Mission | Type | Status | Orbit |
|:---:|:---:|:---:|:---:|
| **Türksat 6A** | Communication | 🟢 Operational | GEO |
| **İMECE** | Earth Observation | 🟢 Operational | LEO |
| **Türksat 5B** | High-Throughput | 🟢 Operational | GEO |
| **Göktürk-1** | Intelligence/Military | 🟢 Operational | LEO |

---

## ⚡ Quick Start

### Deployment
1. Ensure **MATLAB R2024a+** is installed.
2. Clone this repository.
3. Launch the main module:

```matlab
% In the MATLAB Command Window:
SatelliteCircularOrbitVisualization
```

### Mission Control
- **Catalog Tab:** Search by Name or NORAD ID.
- **Tracking Tab:** Control simulation speed and visualization layers (Axial tilt, Sunlight, etc.).
- **Custom Orbit Tab:** Define and save your own telemetry to the local catalog.

---

## 🏗️ Architecture

```mermaid
graph LR
    A[CelesTrak API] --> D[Unified Catalog]
    B[Heavens-Above] --> D
    C[Local .mat] --> D
    D --> E[Search Indexer]
    E --> F[Dashboard UI]
    F --> G[Keplerian Engine]
    G --> H[3D Orbit Render]
    G --> I[2D Ground Track]
```

---

## 📄 License & Credits

Developed by **Ersan Yüksekkaya** under the **MIT License**.
*University of Turkish Aeronautical Association · 2025–2026*

---

<p align="center">
  <i>"İstikbaliniz göklerin de ötesinde olsun. / Your freedom be above the sky"</i>
</p>

