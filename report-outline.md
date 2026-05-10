# Academic Report — Professional Turkish Satellite Orbit Tracker

> **Course:** AST105 — Basic Computing in Aerospace
> **University:** University of Turkish Aeronautical Association
> **Student:** Ersan Yüksekkaya — 240222032
> **Semester:** Spring 2025–2026

---

## 1. Abstract

This report details the development of a comprehensive MATLAB application designed for the high-fidelity tracking and visualization of Earth-orbiting satellites. Moving beyond simple circular approximations, the system implements a **Unified Keplerian Propagation Engine** that supports eccentric orbits, TLE (Two-Line Element) integration, and 2D ground track projection. A specific focus is placed on the **Turkish Space Ecosystem**, providing pre-configured tracking for national assets such as the Türksat series and İMECE.

---

## 2. Mathematical & Physical Foundation

### 2.1 Gravitational Constants (WGS84)
The application utilizes the standard Earth gravitational parameter $\mu$:
$$\mu = G \cdot M_{Earth} = 398600.4418 \text{ km}^3/\text{s}^2$$
$$R_{Earth} = 6378.137 \text{ km}$$

### 2.2 Keplerian Orbital State Vectors
The state of a satellite is defined by six classical orbital elements:
1. **Semi-major axis ($a$):** Defines the size of the orbit.
2. **Eccentricity ($e$):** Defines the shape (0 for circular, $0 < e < 1$ for elliptical).
3. **Inclination ($i$):** Angle between the orbital plane and the equatorial plane.
4. **RAAN ($\Omega$):** Orientation of the orbital plane in ECI space.
5. **Argument of Perigee ($\omega$):** Orientation of the ellipse in the orbital plane.
6. **Mean Anomaly ($M$):** Position of the satellite relative to perigee passage.

### 2.3 Coordinate Transformations
The transformation from the Perifocal Frame ($PQW$) to the Earth-Centered Inertial ($ECI$) frame is performed using a sequence of rotations:
$$r_{ECI} = R_z(-\Omega) \cdot R_x(-i) \cdot R_z(-\omega) \cdot r_{PQW}$$

---

## 3. System Architecture

### 3.1 Data Aggregation (Unified Master Catalog)
The application features a multi-source data pipeline:
- **CelesTrak:** Live GP data for active and historical satellites.
- **Heavens-Above:** Reference data for observable/visible objects.
- **Local Database:** Persistent `.mat` storage for user-defined custom telemetry.

### 3.2 Visualization Engine
- **3D Render:** A high-resolution Earth sphere with Gouraud lighting, axial tilt (23.44°), and dynamic day/night shading.
- **2D Ground Track:** An equirectangular projection mapping the satellite's sub-point (Latitude/Longitude) onto a 2D map, handling the $\pm 180^\circ$ wrap with discontinuity logic.

---

## 4. Turkish Mission Analysis

A core objective of this project is to visualize the operational status of Turkish satellites:
- **Communication (GEO):** Türksat 3A, 4A, 4B, 5A, 5B, and the newly launched 6A.
- **Earth Observation (LEO):** İMECE (Sub-meter resolution), Göktürk-1/2.
- **Educational/Scientific:** Cubesat missions from national universities.

---

## 5. Software Implementation

The application is written as a **single-file MATLAB application** to ensure portability and ease of distribution. Key modules include:
- **`propagateKeplerUTC`**: The core numerical engine.
- **`buildUnifiedOrbitCatalog`**: The deduplication and search indexing logic.
- **`updateEarthAnimation`**: The 30+ FPS visualization loop.

---

## 6. Conclusion

The "Turkish Satellite Orbit Tracker" serves as both a high-fidelity visualization tool and an educational platform for orbital mechanics. By integrating real-world TLE data with a robust numerical propagator, the project achieves professional-grade accuracy suitable for introductory aerospace computing.

---

## 7. References

1. Vallado, D. A., *Fundamentals of Astrodynamics and Applications*, 4th Ed., 2013.
2. CelesTrak, "Orbit Determination and TLEs," 2024.
3. Turkish Space Agency (TUA), "National Space Program," 2023.
