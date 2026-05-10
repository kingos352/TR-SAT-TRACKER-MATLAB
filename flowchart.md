# Flowchart — Turkish Satellite Tracker Logic

## 🛰 Propagation & Visualization Workflow

```mermaid
flowchart TD
    A([Start App]) --> B[Initialize Shared State]
    B --> C[Load Local Custom Telemetry .mat]
    C --> D[Initialize Dashboard - Maximized Window]
    
    D --> E{User Interaction}

    E -->|Select Catalog Mode| F[Fetch TLE/GP from CelesTrak/Heavens-Above]
    F --> G[Deduplicate & Build Unified Search Index]
    G --> H[Update UI Dropdowns & Stats]
    H --> E

    E -->|Add Satellite| I{Check Source}
    I -->|TLE Source| J[Fetch TLE String & Parse SGP4/Keplerian]
    I -->|Manual/Custom| K[Parse Keplerian Elements]
    J --> L[Initialize 3D SatVis Object]
    K --> L
    L --> M[Add to Active List & Start Trail Tracking]
    M --> E

    E -->|Start Tracking| N[Enter Animation Loop - 30 FPS]
    N --> O[Update UTC SimTime]
    O --> P[Propagate activeSats to SimTime]
    P --> Q[Update 3D Marker XYZ & 2D Ground Track Trail]
    Q --> R[Calculate Visibility/Eclipse States]
    R --> S[Refresh UI Telemetry Panel]
    S --> N
    
    E -->|Save Custom| T[Validate Keplerian Geometry]
    T --> U[Save to custom_telemetry.mat]
    U --> V[Rebuild Master Catalog]
    V --> E

    E -->|Reset All| W[Clear activeSats & Restore Default Scene]
    W --> E

    E -->|Close Window| X([End Session])
```

## 🔄 Algorithm Highlights

### 1. Propagation
The core loop uses a **Unified Keplerian Propagator**. For each active satellite:
1.  Calculate current time offset $\Delta t$ from Epoch.
2.  Solve for Mean Anomaly $M = M_0 + n \Delta t$.
3.  Apply coordinate transformations (Rotation Matrices) for $\Omega, i, \omega$.
4.  Update Cartesian ECI state $(x, y, z)$.

### 2. Ground Track Projection
1.  Convert ECI $(x, y, z)$ to Earth-Fixed $(Lat, Lon)$ by accounting for Earth rotation $(\theta_{GST})$.
2.  Apply equirectangular projection for 2D map.
3.  Detect longitude jumps ($\pm 180^\circ$) and insert `NaN` to prevent line-streaking.
