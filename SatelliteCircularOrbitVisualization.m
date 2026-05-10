%% ========================================================================
%  AST105 — Turkish Satellite Orbit Tracker & Educational Dashboard
%  University of Turkish Aeronautical Association
%  Basic Computing in Aerospace — AST105
%
%  Features:
%  - Unified Educational Keplerian Propagator
%  - Time-Based UTC Animation Engine
%  - Robust Satellite Database Schema (20+ Examples)
%  - TLE Fetching with TTL Caching & Retry Logic
%  - Fallback Keplerian Element Generation
% =========================================================================

function SatelliteCircularOrbitVisualization()

    %% 1. PHYSICAL CONSTANTS
    mu = 398600.4418;            % [km^3/s^2] Earth's Gravitational Parameter
    R_EARTH = 6378.137;          % WGS84 Equatorial Earth radius [km]
    EARTH_TILT_DEG = 23.44;
    EARTH_TILT_RAD = deg2rad(EARTH_TILT_DEG);

    %% 2. DATABASES
    turkishDB = buildTurkishSatelliteCatalog();
    globalDB  = buildGlobalSatelliteCatalog();
    allDB     = [turkishDB, globalDB];
    allDB     = normalizeSatelliteSchema(allDB);
    for i = 1:numel(allDB)
        allDB(i).objectClass = classifyEarthOrbitObject(allDB(i).displayName, allDB(i).sourceGroup, allDB(i).category);
    end
    allCategories = unique({allDB.category}, 'stable');
    solarRefDB = buildSolarSystemReferenceCatalog();
    solarCategories = unique({solarRefDB.category}, 'stable');

    %% 3. COLOUR PALETTE
    col.bg        = [0.06 0.07 0.10];
    col.panel     = [0.10 0.11 0.15];
    col.input     = [0.14 0.15 0.20];
    col.text      = [0.90 0.92 0.96];
    col.dim       = [0.50 0.55 0.62];
    col.accent    = [0.00 0.75 0.92];
    col.earth     = [0.10 0.38 0.82];
    col.earthEdge = [0.30 0.50 0.70];
    col.ice       = [0.82 0.88 0.95];
    col.sat       = [1.00 0.85 0.20]; 
    col.grid      = [0.22 0.24 0.28];
    col.eqPlane   = [0.35 0.45 0.55];
    col.alert     = [0.80 0.22 0.22];
    col.success   = [0.18 0.70 0.42];
    col.gt        = [1.00 0.40 0.40];
    col.orbitLEO  = [0.00 0.85 1.00];
    col.orbitMEO  = [0.40 0.90 0.50];
    col.orbitGEO  = [0.90 0.40 0.80];
    col.orbitHEO  = [1.00 0.55 0.20];

    %% 4. MAIN FIGURE
    fig = uifigure('Name', 'AST105 Aerospace Dashboard (Scientific Tracking)', ...
        'Color', col.bg, 'Position', [20 20 1500 900], 'WindowState', 'maximized');

    uilabel(fig, 'Text', '🇹🇷  SCIENTIFIC SATELLITE ORBIT TRACKER', ...
        'Position', [20 850 600 38], 'FontSize', 22, 'FontWeight', 'bold', 'FontColor', col.text);
    uilabel(fig, 'Text', 'AST105 — Unified Keplerian Propagation & Ground Tracks', ...
        'Position', [20 828 600 20], 'FontSize', 12, 'FontColor', col.dim);

    %% 5. SHARED STATE
    state.activeSats  = repmat(emptySatVis(), 0, 1);       
    state.tleCache    = containers.Map('KeyType', 'double', 'ValueType', 'any');
    state.fullCatalog = [];
    state.catalogLoaded = false;
    state.fullCatalogFetchedAt = NaT('TimeZone','UTC');
    state.fullCatalogGroupsLoaded = 0;
    
    state.unifiedCatalog = [];
    state.unifiedCatalogFetchedAt = NaT('TimeZone','UTC');
    state.catalogSearchStrings = {};
    
    state.heavensAboveCatalog = [];
    state.heavensAboveFetchedAt = NaT('TimeZone','UTC');
    
    state.customTelemetryCatalog = [];
    if exist('custom_telemetry.mat', 'file')
        try
            loadedData = load('custom_telemetry.mat');
            if isfield(loadedData, 'customTelemetryDB')
                state.customTelemetryCatalog = loadedData.customTelemetryDB;
            end
        catch
            % Silently fail and start fresh if corrupted
        end
    end
    
    state.catalogSource = 'Offline fallback';
    state.isAnimating = false;
    state.animationID = 0;        
    state.simTime     = ensureUTC(datetime('now', 'TimeZone', 'UTC'));
    state.timeStep    = 10;       
    state.speedMult   = 1;        
    fig.UserData = state;

    %% 6. UI LAYOUT (TABS & PANELS)
    tg = uitabgroup(fig, 'Position', [20 20 400 800]);
    
    tabSci    = uitab(tg, 'Title', 'Tracking');
    tabDB     = uitab(tg, 'Title', 'Catalog');
    tabCustom = uitab(tg, 'Title', 'Custom Orbit');
    tabTools  = uitab(tg, 'Title', 'Tools');

    % ---------------------------------------------------------------------
    % TAB 1: SCIENTIFIC TRACKING
    % ---------------------------------------------------------------------
    s_y = 740; step = 25;
    uilabel(tabSci, 'Text', 'SIMULATION ENGINE', 'Position', [10 s_y 200 20], 'FontWeight', 'bold', 'FontColor', col.accent);
    
    uilabel(tabSci, 'Text', 'Propagator:', 'Position', [10 s_y-1*step 100 20], 'FontColor', col.dim);
    uidropdown(tabSci, 'Items', {'Unified Keplerian (Two-Body)'}, 'Position', [120 s_y-1*step 260 22], 'BackgroundColor', col.input, 'FontColor', col.text);

    uilabel(tabSci, 'Text', 'Time Step (s):', 'Position', [10 s_y-2*step 100 20], 'FontColor', col.dim);
    efTimeStep = uieditfield(tabSci, 'numeric', 'Value', 10, 'Position', [120 s_y-2*step 100 22], 'BackgroundColor', col.input, 'FontColor', col.text);
    
    uilabel(tabSci, 'Text', 'Speed Mult:', 'Position', [230 s_y-2*step 80 20], 'FontColor', col.dim);
    efSpeed = uieditfield(tabSci, 'numeric', 'Value', 5, 'Position', [310 s_y-2*step 70 22], 'BackgroundColor', col.input, 'FontColor', col.text);

    cbShowRot = uicheckbox(tabSci, 'Text', 'Show Earth Rotation', 'Value', true, 'Position', [10 s_y-3*step 150 20], 'FontColor', col.text);
    cbShowGT  = uicheckbox(tabSci, 'Text', 'Show Ground Track Trail', 'Value', true, 'Position', [170 s_y-3*step 150 20], 'FontColor', col.text);
    
    cbAxialTilt = uicheckbox(tabSci, 'Text', 'Show Earth Axial Tilt (23.44°)', 'Value', false, 'Position', [10 s_y-4*step 200 20], 'FontColor', col.text);
    cbAxisLine  = uicheckbox(tabSci, 'Text', 'Show Rotation Axis', 'Value', false, 'Position', [220 s_y-4*step 150 20], 'FontColor', col.text);
    cbSunLight  = uicheckbox(tabSci, 'Text', 'Sunlight / Day-Night', 'Value', false, 'Position', [10 s_y-5*step 200 20], 'FontColor', col.text);
    cbEcliptic  = uicheckbox(tabSci, 'Text', 'Show Ecliptic Plane', 'Value', false, 'Position', [220 s_y-5*step 150 20], 'FontColor', col.text);

    cbShowLabels = uicheckbox(tabSci, 'Text', 'Show 3D Labels', 'Value', true, 'Position', [10 s_y-6*step 150 20], 'FontColor', col.text);
    uilabel(tabSci, 'Text', 'Target FPS:', 'Position', [220 s_y-6*step 80 20], 'FontColor', col.dim);
    efFPS = uieditfield(tabSci, 'numeric', 'Value', 30, 'Position', [300 s_y-6*step 80 22], 'BackgroundColor', col.input, 'FontColor', col.text);

    btnStart = uibutton(tabSci, 'push', 'Text', '▶ Start Tracking', 'Position', [10 s_y-8*step 370 35], 'FontSize', 14, 'FontWeight', 'bold', 'BackgroundColor', col.success, 'FontColor', [1 1 1]);

    pnlTel = uipanel(tabSci, 'Title', 'Live Telemetry', 'Position', [10 s_y-15*step 375 160], 'BackgroundColor', col.panel, 'ForegroundColor', col.text);
    lblSimTime = uilabel(pnlTel, 'Text', 'Time: --', 'Position', [10 110 350 20], 'FontColor', col.text, 'FontWeight', 'bold');
    lblEpoch = uilabel(pnlTel, 'Text', 'Epoch: --', 'Position', [10 90 350 20], 'FontColor', col.dim);
    lblLat = uilabel(pnlTel, 'Text', 'Lat: --', 'Position', [10 65 150 20], 'FontColor', col.accent);
    lblLon = uilabel(pnlTel, 'Text', 'Lon: --', 'Position', [180 65 150 20], 'FontColor', col.accent);
    lblAlt = uilabel(pnlTel, 'Text', 'Alt: --', 'Position', [10 40 150 20], 'FontColor', col.text);
    lblVel = uilabel(pnlTel, 'Text', 'Vel: --', 'Position', [180 40 150 20], 'FontColor', col.text);

    uilabel(tabSci, 'Text', 'MANUAL TLE INPUT', 'Position', [10 340 200 20], 'FontWeight', 'bold', 'FontColor', col.accent);
    efTleName = uieditfield(tabSci, 'text', 'Value', 'Custom ISS', 'Position', [10 315 375 22], 'BackgroundColor', col.input, 'FontColor', col.text);
    efTleL1 = uieditfield(tabSci, 'text', 'Value', '1 25544U 98067A   23284.14881075  .00015501  00000+0  28169-3 0  9997', 'Position', [10 285 375 22], 'BackgroundColor', col.input, 'FontColor', col.text);
    efTleL2 = uieditfield(tabSci, 'text', 'Value', '2 25544  51.6416  60.4039 0005088  18.6657 113.6706 15.50058866419890', 'Position', [10 255 375 22], 'BackgroundColor', col.input, 'FontColor', col.text);
    btnLoadMan = uibutton(tabSci, 'push', 'Text', 'Validate & Load Manual TLE', 'Position', [10 215 375 30], 'BackgroundColor', col.dim, 'FontColor', [1 1 1]);
    
    pnlEdu = uipanel(tabSci, 'Title', 'Educational Reference', 'Position', [10 115 375 90], 'BackgroundColor', col.panel, 'ForegroundColor', col.text);
    uilabel(pnlEdu, 'Text', 'Earth axial tilt: 23.44°', 'Position', [10 45 350 20], 'FontColor', col.dim, 'FontSize', 10);
    uilabel(pnlEdu, 'Text', 'Tilt causes seasonal change in sunlight distribution.', 'Position', [10 25 350 20], 'FontColor', col.dim, 'FontSize', 10);
    uilabel(pnlEdu, 'Text', 'Sun vector is approximate for educational visualization.', 'Position', [10 5 350 20], 'FontColor', col.dim, 'FontSize', 10);

    % ---------------------------------------------------------------------
    % TAB 4: TOOLS & SOLAR SYSTEM REFERENCE LIBRARY
    % ---------------------------------------------------------------------
    % Future extension:
    % Solar objects may later be visualized in a separate dedicated app/module.
    % Current implementation is reference-only to avoid mixing AU-scale solar
    % visualization with km-scale Earth satellite tracking.
    t_y = 740;
    uilabel(tabTools, 'Text', 'SOLAR SYSTEM OBJECT LIBRARY', 'Position', [10 t_y 350 20], 'FontWeight', 'bold', 'FontColor', col.accent);
    
    uilabel(tabTools, 'Text', 'Category', 'Position', [10 t_y-1*step 80 20], 'FontColor', col.dim);
    ddSolarCategory = uidropdown(tabTools, 'Items', ['All', solarCategories], 'Position', [90 t_y-1*step 290 22], 'BackgroundColor', col.input, 'FontColor', col.text);
    
    uilabel(tabTools, 'Text', 'Search', 'Position', [10 t_y-2*step 60 20], 'FontColor', col.dim);
    efSolarSearch = uieditfield(tabTools, 'text', 'Position', [90 t_y-2*step 210 22], 'BackgroundColor', col.input, 'FontColor', col.text);
    btnSolarSearch = uibutton(tabTools, 'push', 'Text', 'Search', 'Position', [305 t_y-2*step 75 22], 'BackgroundColor', col.accent, 'FontColor', [1 1 1]);
    
    uilabel(tabTools, 'Text', 'Objects', 'Position', [10 t_y-3*step 80 20], 'FontColor', col.text, 'FontWeight', 'bold');
    lbSolarObjects = uilistbox(tabTools, 'Items', {solarRefDB.displayName}, 'Position', [10 t_y-10*step 375 160], 'BackgroundColor', col.input, 'FontColor', col.text);
    
    uilabel(tabTools, 'Text', 'Object Details', 'Position', [10 t_y-11*step 200 20], 'FontColor', col.text, 'FontWeight', 'bold');
    taSolarInfo = uitextarea(tabTools, 'Position', [10 160 375 270], 'FontSize', 11, 'FontColor', col.text, 'BackgroundColor', col.panel, 'Editable', 'off', 'Value', {'Select a Solar System object to view its details.'});

    uilabel(tabTools, 'Text', 'Data Sources & External References', 'Position', [10 130 350 20], 'FontWeight', 'bold', 'FontColor', col.accent);
    taDataSources = uitextarea(tabTools, 'Position', [10 50 375 80], 'FontSize', 10, 'FontColor', col.text, 'BackgroundColor', col.panel, 'Editable', 'off', 'Value', { ...
        'Primary orbital catalog source: CelesTrak GP / TLE data' ...
        'Optional visibility reference: Heavens-Above' ...
        'Heavens-Above is useful for visible satellite passes, ISS, Starlink, brightness, timing and sky-track charts.' ...
        'URL: https://www.heavens-above.com' ...
    });
    uibutton(tabTools, 'push', 'Text', 'Open Heavens-Above (External Browser)', 'Position', [10 15 375 30], 'BackgroundColor', col.dim, 'FontColor', [1 1 1], 'ButtonPushedFcn', @(~,~) web('https://www.heavens-above.com', '-browser'));

    % ---------------------------------------------------------------------
    % TAB 2: SATELLITE DATABASE
    % ---------------------------------------------------------------------
    lblCatalogStatus = uilabel(tabDB, 'Text', 'Catalog: Offline fallback', 'Position', [10 765 375 20], 'FontColor', col.dim, 'FontSize', 11);
    lblCatalogStats = uilabel(tabDB, 'Text', 'Objects: 0 | Payload: 0 | Debris: 0 | Rocket Bodies: 0', 'Position', [10 750 375 20], 'FontColor', col.dim, 'FontSize', 10);
    ddCatalogMode = uidropdown(tabDB, 'Items', {'Offline Fallback', 'CelesTrak Active Only', 'CelesTrak Multi-Group Full Catalog', 'Observable Earth Orbit Catalog', 'Heavens-Above Observable Objects', 'Unified Master Catalog'}, 'Position', [10 725 180 26], 'BackgroundColor', col.input, 'FontColor', col.text);
    btnLoadFullCatalog = uibutton(tabDB, 'push', 'Text', 'Load/Update', 'Position', [195 725 90 26], 'BackgroundColor', col.accent, 'FontColor', [1 1 1]);
    btnRefreshCatalog = uibutton(tabDB, 'push', 'Text', 'Refresh', 'Position', [290 725 95 26], 'BackgroundColor', col.panel, 'FontColor', col.text);

    uilabel(tabDB, 'Text', 'Filter Preset', 'Position', [10 700 150 20], 'FontColor', col.dim);
    ddCatalog = uidropdown(tabDB, 'Items', {'All Catalogs', 'Turkish Satellites', 'Global Examples'}, 'Position', [10 675 375 26], 'BackgroundColor', col.input, 'FontColor', col.text);
    
    uilabel(tabDB, 'Text', 'Search (Name / NORAD)', 'Position', [10 650 150 20], 'FontColor', col.dim);
    efSearch = uieditfield(tabDB, 'text', 'Position', [10 625 240 26], 'BackgroundColor', col.input, 'FontColor', col.text);
    btnSearch = uibutton(tabDB, 'push', 'Text', 'Search', 'Position', [260 625 125 26], 'BackgroundColor', col.accent, 'FontColor', [1 1 1]);

    uilabel(tabDB, 'Text', 'Category Filter', 'Position', [10 600 150 20], 'FontColor', col.dim);
    ddFilter = uidropdown(tabDB, 'Items', ['All', allCategories], 'Position', [10 575 375 26], 'BackgroundColor', col.input, 'FontColor', col.text);

    uilabel(tabDB, 'Text', 'Object Class Filter', 'Position', [10 550 150 20], 'FontColor', col.dim);
    ddObjectClassFilter = uidropdown(tabDB, ...
        'Items', {'All', 'Payload', 'Rocket Body', 'Debris', 'Space Station', 'Mega-constellation', 'Navigation', 'Weather', 'Communication', 'Science', 'Unknown'}, ...
        'Value', 'All', ...
        'Position', [10 525 375 26], 'BackgroundColor', col.input, 'FontColor', col.text);

    uilabel(tabDB, 'Text', 'Select Satellite', 'Position', [10 500 150 20], 'FontColor', col.text, 'FontWeight', 'bold');
    ddSat = uidropdown(tabDB, 'Items', {'Loading...'}, 'Position', [10 475 375 26], 'BackgroundColor', col.input, 'FontColor', col.text);

    btnAddSat = uibutton(tabDB, 'push', 'Text', '▶ Add Satellite', 'Position', [10 430 375 40], 'FontSize', 14, 'FontWeight', 'bold', 'BackgroundColor', col.accent, 'FontColor', [1 1 1]);
    
    uilabel(tabDB, 'Text', 'Active Satellites', 'Position', [10 400 150 20], 'FontColor', col.dim);
    lbActiveSats = uilistbox(tabDB, 'Items', {'No active satellites'}, 'Position', [10 330 375 70], 'BackgroundColor', col.input, 'FontColor', col.text);
    btnRemoveSat = uibutton(tabDB, 'push', 'Text', 'Remove Selected', 'Position', [10 295 120 30], 'BackgroundColor', col.panel, 'FontColor', col.alert);
    btnClearTrails = uibutton(tabDB, 'push', 'Text', 'Clear Trails', 'Position', [135 295 100 30], 'BackgroundColor', col.panel, 'FontColor', col.dim);
    btnReset = uibutton(tabDB, 'push', 'Text', 'Reset All', 'Position', [265 295 120 30], 'BackgroundColor', col.alert, 'FontColor', [1 1 1]);

    taRes = uitextarea(tabDB, 'Position', [10 10 375 275], 'FontSize', 11, 'FontColor', col.text, 'BackgroundColor', col.panel, 'Editable', 'off', 'Value', {'Select a catalog and satellite to begin.'});

    % ---------------------------------------------------------------------
    % TAB 3: CUSTOM ORBIT CREATOR
    % ---------------------------------------------------------------------
    c_y = 740; step_c = 40;
    uilabel(tabCustom, 'Text', 'Custom Keplerian Orbit', 'Position', [10 c_y 350 20], 'FontWeight', 'bold', 'FontColor', col.accent);
    
    efC_Name = uieditfield(tabCustom, 'text', 'Value', 'CustomSat-1', 'Position', [120 c_y-step_c 260 26], 'BackgroundColor', col.input, 'FontColor', col.text);
    uilabel(tabCustom, 'Text', 'Name', 'Position', [10 c_y-step_c 100 20], 'FontColor', col.dim);
    
    efC_A = uieditfield(tabCustom, 'numeric', 'Value', 7000, 'Position', [120 c_y-2*step_c 260 26], 'BackgroundColor', col.input, 'FontColor', col.text);
    uilabel(tabCustom, 'Text', 'Semi-maj a(km)', 'Position', [10 c_y-2*step_c 100 20], 'FontColor', col.dim);
    
    efC_E = uieditfield(tabCustom, 'numeric', 'Value', 0, 'Position', [120 c_y-3*step_c 260 26], 'BackgroundColor', col.input, 'FontColor', col.text);
    uilabel(tabCustom, 'Text', 'Eccentricity e', 'Position', [10 c_y-3*step_c 100 20], 'FontColor', col.dim);
    
    efC_I = uieditfield(tabCustom, 'numeric', 'Value', 45, 'Position', [120 c_y-4*step_c 260 26], 'BackgroundColor', col.input, 'FontColor', col.text);
    uilabel(tabCustom, 'Text', 'Inclination i(°)', 'Position', [10 c_y-4*step_c 100 20], 'FontColor', col.dim);
    
    efC_R = uieditfield(tabCustom, 'numeric', 'Value', 0, 'Position', [120 c_y-5*step_c 260 26], 'BackgroundColor', col.input, 'FontColor', col.text);
    uilabel(tabCustom, 'Text', 'RAAN Ω(°)', 'Position', [10 c_y-5*step_c 100 20], 'FontColor', col.dim);
    
    efC_W = uieditfield(tabCustom, 'numeric', 'Value', 0, 'Position', [120 c_y-6*step_c 260 26], 'BackgroundColor', col.input, 'FontColor', col.text);
    uilabel(tabCustom, 'Text', 'Arg. Peri. ω(°)', 'Position', [10 c_y-6*step_c 100 20], 'FontColor', col.dim);
    
    efC_M = uieditfield(tabCustom, 'numeric', 'Value', 0, 'Position', [120 c_y-7*step_c 260 26], 'BackgroundColor', col.input, 'FontColor', col.text);
    uilabel(tabCustom, 'Text', 'Mean Anom. M(°)', 'Position', [10 c_y-7*step_c 100 20], 'FontColor', col.dim);

    btnC_Gen = uibutton(tabCustom, 'push', 'Text', '▶ Preview Custom Orbit', 'Position', [10 c_y-9*step_c 180 40], 'FontSize', 12, 'FontWeight', 'bold', 'BackgroundColor', col.panel, 'FontColor', col.text);
    btnC_Save = uibutton(tabCustom, 'push', 'Text', '💾 Save Custom Telemetry', 'Position', [200 c_y-9*step_c 185 40], 'FontSize', 12, 'FontWeight', 'bold', 'BackgroundColor', col.accent, 'FontColor', [1 1 1]);



    %% 7. 3D AXES SETUP
    
    % --- Earth View (KM) ---
    ax3D = uiaxes(fig, 'Position', [430 330 1040 540], 'BackgroundColor', col.bg);
    ax3D.XColor = col.dim; ax3D.YColor = col.dim; ax3D.ZColor = col.dim;
    ax3D.GridColor = col.grid; ax3D.GridAlpha = 0.5;
    ax3D.Title.String = '3D Inertial Coordinate System';
    ax3D.Title.FontSize = 14; ax3D.Title.Color = col.text;
    ax3D.XLabel.String = 'X (km)'; ax3D.YLabel.String = 'Y (km)'; ax3D.ZLabel.String = 'Z (km)';
    grid(ax3D, 'on'); axis(ax3D, 'equal'); hold(ax3D, 'on');
    view(ax3D, 35, 25);

    
    universeTform = hgtransform('Parent', ax3D);
    if cbAxialTilt.Value
        universeTform.Matrix = makehgtform('xrotate', EARTH_TILT_RAD);
    end
    
    earthTform = hgtransform('Parent', universeTform);
    drawProceduralEarth(ax3D, earthTform, R_EARTH, col);
    
    % Draw References
    axisLen = R_EARTH * 1.6;
    plot3(ax3D, [0 0], [0 0], [-axisLen axisLen], '-', 'Color', col.accent, 'LineWidth', 2, 'Tag', 'Ref_Axis', 'Parent', universeTform);
    
    t_ref = linspace(0, 2*pi, 300);
    plot3(ax3D, R_EARTH*1.05*cos(t_ref), R_EARTH*1.05*sin(t_ref), zeros(size(t_ref)), '--', 'Color', col.eqPlane, 'LineWidth', 1.5, 'Tag', 'Ref_Axis', 'Parent', universeTform);
    
    r_ecl = R_EARTH * 2.2;
    pts = [r_ecl*cos(t_ref); r_ecl*sin(t_ref); zeros(size(t_ref))];
    Rtilt_ecl = rotxRad(-EARTH_TILT_RAD);
    pts = Rtilt_ecl * pts;
    plot3(ax3D, pts(1,:), pts(2,:), pts(3,:), ':', 'Color', [1.0 0.85 0.25], 'LineWidth', 1.2, 'Tag', 'Ref_Ecliptic', 'Parent', universeTform);
    
    sunVec0 = approximateSunVectorECI(state.simTime);
    scale = R_EARTH * 3.0;
    quiver3(ax3D, 0, 0, 0, scale*sunVec0(1), scale*sunVec0(2), scale*sunVec0(3), 'Color', [1.0 0.85 0.15], 'LineWidth', 2, 'MaxHeadSize', 0.6, 'Tag', 'Ref_Sun', 'Parent', universeTform);
    
    hLight = light(ax3D, 'Style', 'infinite', 'Tag', 'SunLight');
    
    % --- 2D Ground Track View ---
    updateSunLightPos(sunVec0);

    ax2D = uiaxes(fig, 'Position', [430 20 1040 300], 'BackgroundColor', col.bg);
    ax2D.XColor = col.dim; ax2D.YColor = col.dim;
    ax2D.GridColor = col.grid; ax2D.GridAlpha = 0.3;
    ax2D.Title.String = '2D WGS-84 Ground Track';
    ax2D.Title.Color = col.text;
    ax2D.XLabel.String = 'Longitude (°)'; ax2D.YLabel.String = 'Latitude (°)';
    xlim(ax2D, [-180 180]); ylim(ax2D, [-90 90]);
    xticks(ax2D, -180:30:180); yticks(ax2D, -90:30:90);
    grid(ax2D, 'on'); hold(ax2D, 'on');
    
    plot(ax2D, [-180 180], [0 0], '--', 'Color', [0.4 0.4 0.4]);
    plot(ax2D, [-180 180], [23.43 23.43], ':', 'Color', [0.3 0.3 0.3]);
    plot(ax2D, [-180 180], [-23.43 -23.43], ':', 'Color', [0.3 0.3 0.3]);

    %% 8. CALLBACKS & UI LOGIC

    function satVis = emptySatVis()
        satVis = struct( ...
            'name', '', ...
            'noradID', NaN, ...
            'satrec', [], ...
            'hOrbit3D', gobjects(1), ...
            'hM3D', gobjects(1), ...
            'hT3D', gobjects(1), ...
            'hM2D', gobjects(1), ...
            'hTrail2D', gobjects(1), ...
            'gt_lat', [], ...
            'gt_lon', [] ...
        );
    end

    function nid = normalizeNoradValue(v)
        if iscell(v)
            v = v{1};
        end
        if isstring(v)
            v = char(v);
        end
        if ischar(v)
            nid = str2double(v);
        else
            nid = v;
        end
        if isempty(nid) || ~isnumeric(nid) || isnan(nid)
            nid = NaN;
        end
    end

    function updateSunLightPos(sunVec)
        if cbAxialTilt.Value
            pos = rotxRad(EARTH_TILT_RAD) * sunVec;
        else
            pos = sunVec;
        end
        hLight.Position = 1e5 * pos';
    end

    function tfStr = tf2onoff(val)
        if val, tfStr = 'on'; else, tfStr = 'off'; end
    end

    function syncReferencesVisibility()
        if cbAxialTilt.Value
            universeTform.Matrix = makehgtform('xrotate', EARTH_TILT_RAD);
        else
            universeTform.Matrix = eye(4);
        end
        
        set(findall(ax3D, 'Tag', 'Ref_Axis'), 'Visible', tf2onoff(cbAxisLine.Value));
        set(findall(ax3D, 'Tag', 'Ref_Ecliptic'), 'Visible', tf2onoff(cbEcliptic.Value));
        set(findall(ax3D, 'Tag', 'Ref_Sun'), 'Visible', tf2onoff(cbSunLight.Value));
        hLight.Visible = tf2onoff(cbSunLight.Value);
        
        sVec = approximateSunVectorECI(fig.UserData.simTime);
        updateSunLightPos(sVec);
    end

    cbAxialTilt.ValueChangedFcn = @(~,~) syncReferencesVisibility();
    cbSunLight.ValueChangedFcn = @(~,~) syncReferencesVisibility();
    cbAxisLine.ValueChangedFcn = @(~,~) syncReferencesVisibility();
    cbEcliptic.ValueChangedFcn  = @(~,~) syncReferencesVisibility();

    % --- Solar System Reference Library Callbacks ---
    function updateSolarLibrary()
        catSel = ddSolarCategory.Value;
        searchTerm = lower(strtrim(efSolarSearch.Value));
        db = solarRefDB;
        
        % Filter by category
        if ~strcmp(catSel, 'All')
            db = db(strcmp({db.category}, catSel));
        end
        
        % Filter by search term
        if ~isempty(searchTerm) && strlength(searchTerm) >= 2
            mask = contains(lower({db.displayName}), searchTerm) | ...
                   contains(lower({db.name}), searchTerm) | ...
                   contains(lower({db.centralBody}), searchTerm);
            db = db(mask);
        end
        
        if isempty(db)
            lbSolarObjects.Items = {'No objects found.'};
        else
            lbSolarObjects.Items = {db.displayName};
        end
    end
    
    function displaySolarObjectInfo()
        sel = lbSolarObjects.Value;
        if isempty(sel) || strcmp(sel, 'No objects found.')
            taSolarInfo.Value = {'Select a Solar System object to view its details.'};
            return;
        end
        idx = find(strcmp({solarRefDB.displayName}, sel), 1);
        if isempty(idx)
            taSolarInfo.Value = {'Object not found in reference catalog.'};
            return;
        end
        obj = solarRefDB(idx);
        
        info = {};
        info{end+1} = sprintf('Name: %s', obj.displayName);
        info{end+1} = sprintf('Category: %s', obj.category);
        info{end+1} = sprintf('Type: %s', obj.objectType);
        info{end+1} = sprintf('Central Body: %s', obj.centralBody);
        info{end+1} = '';
        if obj.semiMajorAxis > 0
            if strcmp(obj.centralBody, 'Sun')
                info{end+1} = sprintf('Semi-major Axis: %.4f AU', obj.semiMajorAxis);
            else
                info{end+1} = sprintf('Semi-major Axis: %.0f km', obj.semiMajorAxis);
            end
        end
        if obj.eccentricity >= 0
            info{end+1} = sprintf('Eccentricity: %.6f', obj.eccentricity);
        end
        if obj.inclinationDeg >= 0
            info{end+1} = sprintf('Inclination: %.2f deg', obj.inclinationDeg);
        end
        if obj.orbitalPeriod > 0
            if obj.orbitalPeriod > 365
                info{end+1} = sprintf('Orbital Period: %.1f years (%.0f days)', obj.orbitalPeriod/365.25, obj.orbitalPeriod);
            else
                info{end+1} = sprintf('Orbital Period: %.2f days', obj.orbitalPeriod);
            end
        end
        if obj.meanRadius > 0
            info{end+1} = sprintf('Mean Radius: %.1f km', obj.meanRadius);
        end
        info{end+1} = '';
        info{end+1} = sprintf('Source: %s', obj.sourceNote);
        info{end+1} = '';
        info{end+1} = 'Description:';
        info{end+1} = obj.description;
        
        taSolarInfo.Value = info;
    end
    
    ddSolarCategory.ValueChangedFcn = @(~,~) updateSolarLibrary();
    btnSolarSearch.ButtonPushedFcn = @(~,~) updateSolarLibrary();
    lbSolarObjects.ValueChangedFcn = @(~,~) displaySolarObjectInfo();

    function db = getActiveCatalog()
        s = fig.UserData;
        mode = ddCatalogMode.Value;
        if (strcmp(mode, 'CelesTrak Active Only') || strcmp(mode, 'CelesTrak Multi-Group Full Catalog')) && s.catalogLoaded
            db = s.fullCatalog;
        else
            db = allDB;
        end
    end

    function updateCatalogStatus()
        s = fig.UserData;
        mode = ddCatalogMode.Value;
        if strcmp(mode, 'CelesTrak Active Only') || strcmp(mode, 'CelesTrak Multi-Group Full Catalog') || strcmp(mode, 'Observable Earth Orbit Catalog')
            if s.catalogLoaded
                lblCatalogStatus.Text = sprintf('Catalog: %s (%d sats)', mode, numel(s.fullCatalog));
            else
                lblCatalogStatus.Text = sprintf('Catalog: %s (Not Loaded)', mode);
            end
        else
            lblCatalogStatus.Text = sprintf('Catalog: Offline Fallback (%d sats)', numel(allDB));
        end
    end

    function updateDropdowns()
        mode = ddCatalog.Value;
        filt = ddFilter.Value;
        catMode = ddCatalogMode.Value;
        
        activeDB = getActiveCatalog();
        
        % Decide base DB
        if strcmp(catMode, 'Offline Fallback') || isempty(activeDB)
            if strcmp(mode, 'Turkish Satellites'), currDB = turkishDB;
            elseif strcmp(mode, 'Global Examples'), currDB = globalDB;
            else, currDB = allDB; end
        else
            currDB = activeDB;
            if strcmp(mode, 'Turkish Satellites')
                idx = contains({currDB.displayName}, 'TURKSAT', 'IgnoreCase', true) | ...
                      contains({currDB.displayName}, 'GOKTURK', 'IgnoreCase', true) | ...
                      contains({currDB.displayName}, 'IMECE', 'IgnoreCase', true) | ...
                      contains({currDB.displayName}, 'BILSAT', 'IgnoreCase', true) | ...
                      contains({currDB.displayName}, 'RASAT', 'IgnoreCase', true);
                currDB = currDB(idx);
            end
        end
        
        % Filter by Category
        if ~strcmp(filt, 'All')
            idx = contains({currDB.category}, filt, 'IgnoreCase', true);
            currDB = currDB(idx);
        end
        
        % Filter by Object Class
        classFilt = ddObjectClassFilter.Value;
        if ~strcmp(classFilt, 'All')
            if isfield(currDB, 'objectClass')
                idx = arrayfun(@(x) strcmpi(x.objectClass, classFilt), currDB);
                currDB = currDB(idx);
            end
        end
        
        % Search Logic
        term = lower(strtrim(efSearch.Value));
        minSearchChars = 2;
        isLargeCatalog = numel(currDB) > 1000;
        
        if isLargeCatalog && ~isempty(term) && length(term) < minSearchChars
            ddSat.Items = {['Type at least ' num2str(minSearchChars) ' characters to search full catalog...']};
            ddSat.ItemsData = {NaN};
            ddSat.Value = NaN;
            return;
        end
        
        if ~isempty(term)
            s = fig.UserData;
            if isfield(s, 'catalogSearchStrings') && numel(s.catalogSearchStrings) == numel(s.fullCatalog)
                % Map currDB to full catalog index if possible, but simplest is to just use string array if it matches
                % Because currDB might be filtered, we do a direct search on currDB fields as a fallback
                % Or rebuild index for currDB on the fly? String joins are fast enough for filtered lists.
                idx = contains(lower({currDB.displayName}), term) | ...
                      contains(lower({currDB.name}), term) | ...
                      contains(lower({currDB.objectClass}), term) | ...
                      contains(lower({currDB.category}), term) | ...
                      contains(lower({currDB.sourceGroup}), term) | ...
                      contains(lower({currDB.internationalDesignator}), term) | ...
                      contains(lower({currDB.visibilitySource}), term) | ...
                      contains(lower({currDB.orbitType}), term);
                      
                idMatch = false(size(currDB));
                for j = 1:length(currDB)
                    if contains(num2str(currDB(j).noradID), term), idMatch(j) = true; end
                end
                
                currDB = currDB(idx | idMatch);
            else
                % Legacy search
                nameMatch = contains(lower({currDB.displayName}), term) | contains(lower({currDB.name}), term);
                idMatch = false(size(currDB));
                for j = 1:length(currDB)
                    if contains(num2str(currDB(j).noradID), term), idMatch(j) = true; end
                end
                srcMatch = contains(lower({currDB.sourceGroup}), term);
                classMatch = contains(lower({currDB.objectClass}), term);
                desMatch = contains(lower({currDB.internationalDesignator}), term);
                visMatch = contains(lower({currDB.visibilitySource}), term);
                
                currDB = currDB(nameMatch | idMatch | srcMatch | classMatch | desMatch | visMatch);
            end
        elseif isLargeCatalog
            % If search is empty in full catalog, show some popular defaults or first 100
            popular = {'ISS', 'TIANGONG', 'TURKSAT', 'GOKTURK', 'STARLINK', 'GPS', 'GALILEO', 'HUBBLE', 'NOAA'};
            popIdx = false(size(currDB));
            for p = 1:numel(popular)
                popIdx = popIdx | contains(upper({currDB.displayName}), popular{p});
            end
            if any(popIdx)
                currDB = [currDB(popIdx), currDB(~popIdx)]; % Put popular first
            end
        end
        
        maxDropdownItems = 500;
        shownDB = currDB(1:min(maxDropdownItems, numel(currDB)));
        
        if isempty(shownDB)
            if isempty(term) && isLargeCatalog
                ddSat.Items = {'Search to explore the catalog...'};
            else
                ddSat.Items = {'No satellites found'}; 
            end
            ddSat.ItemsData = {NaN};
        else
            ddSat.Items = {shownDB.displayName}; ddSat.ItemsData = num2cell([shownDB.noradID]);
        end
        
        s = fig.UserData;
        activeSource = 'Offline';
        if ~isempty(currDB) && isfield(currDB, 'visibilitySource')
            activeSource = currDB(1).visibilitySource;
        end
        lblCatalogStatus.Text = sprintf('Source: %s | Match: %d | Filter: %s', activeSource, numel(currDB), ddObjectClassFilter.Value);
    end

    ddCatalog.ValueChangedFcn = @(~,~) updateDropdowns();
    ddFilter.ValueChangedFcn  = @(~,~) updateDropdowns();
    ddObjectClassFilter.ValueChangedFcn = @(~,~) updateDropdowns();
    btnSearch.ButtonPushedFcn = @(~,~) updateDropdowns();
    efSearch.ValueChangingFcn = @(src, event) handleSearchTyping(event.Value);
    function handleSearchTyping(val)
        efSearch.Value = val; updateDropdowns();
    end
    
    function orbitType = classifyOrbitType(a_km, i_deg)
        alt = a_km - 6378.137;
        if alt < 2000
            orbitType = 'LEO';
        elseif abs(a_km - 42164) < 1500
            orbitType = 'GEO';
        elseif alt >= 2000 && alt < 35786
            orbitType = 'MEO';
        else
            orbitType = 'HEO';
        end
    end

    function category = inferCategoryFromName(name, orbitType)
        nameU = upper(name);
        if contains(nameU, 'STARLINK') || contains(nameU, 'ONEWEB')
            category = 'Mega-constellation';
        elseif contains(nameU, 'GPS') || contains(nameU, 'NAVSTAR') || contains(nameU, 'GALILEO') || contains(nameU, 'GLONASS') || contains(nameU, 'BEIDOU')
            category = 'Navigation';
        elseif contains(nameU, 'NOAA') || contains(nameU, 'METEOR') || contains(nameU, 'GOES') || contains(nameU, 'METEOSAT')
            category = 'Weather';
        elseif contains(nameU, 'ISS') || contains(nameU, 'CSS') || contains(nameU, 'TIANGONG')
            category = 'Space Station';
        elseif contains(nameU, 'TURKSAT')
            category = 'Communication';
        elseif contains(nameU, 'GOKTURK') || contains(nameU, 'SENTINEL') || contains(nameU, 'LANDSAT') || contains(nameU, 'IMECE')
            category = 'Earth Observation';
        else
            category = orbitType;
        end
    end

    function sat = celestrakRecordToSat(record, groupName)
        sat = emptySatelliteRecord();
        sat.name = getFieldSafe(record, 'OBJECT_NAME', 'Unknown');
        sat.displayName = sat.name;
        sat.noradID = getFieldSafe(record, 'NORAD_CAT_ID', NaN);
        sat.tleSearchName = sat.name;
        sat.missionDescription = sprintf('CelesTrak %s', groupName);
        sat.sourceGroup = groupName;
        sat.internationalDesignator = getFieldSafe(record, 'INTLDES', getFieldSafe(record, 'OBJECT_ID', 'Unknown'));
        
        sat.e = getFieldSafe(record, 'ECCENTRICITY', 0);
        sat.i_deg = getFieldSafe(record, 'INCLINATION', 0);
        sat.raan_deg = getFieldSafe(record, 'RA_OF_ASC_NODE', 0);
        sat.argp_deg = getFieldSafe(record, 'ARG_OF_PERICENTER', 0);
        sat.M_deg = getFieldSafe(record, 'MEAN_ANOMALY', 0);
        
        meanMotion_rev_day = getFieldSafe(record, 'MEAN_MOTION', 1);
        n_rad_s = meanMotion_rev_day * 2*pi / 86400;
        mu = 398600.4418;
        sat.a_km = (mu / n_rad_s^2)^(1/3);
        sat.period_min = 1440 / meanMotion_rev_day;
        
        sat.orbitType = classifyOrbitType(sat.a_km, sat.i_deg);
        sat.category = inferCategoryFromName(sat.name, sat.orbitType);
        sat.objectClass = classifyEarthOrbitObject(sat.name, groupName, sat.category);
        
        sat.operator = 'Unknown';
        sat.country = 'Unknown';
        sat.dataConfidence = 100;
        sat.sourceNote = sprintf('CelesTrak %s GP API', groupName);
    end

    function db = normalizeCelesTrakJSON(raw, groupName)
        nSats = numel(raw);
        if nSats == 0, db = []; return; end
        db = repmat(allDB(1), nSats, 1);
        for i = 1:nSats
            db(i) = celestrakRecordToSat(raw(i), groupName);
        end
    end

    function db = normalizeCelesTrakCSV(rawText, groupName)
        % Very basic CSV parser for GP data
        db = [];
        lines = splitlines(strtrim(rawText));
        if numel(lines) < 2, return; end
        
        header = split(lines{1}, ',');
        dataLines = lines(2:end);
        
        for i = 1:numel(dataLines)
            try
                vals = split(dataLines{i}, ',');
                if numel(vals) < numel(header), continue; end
                
                % Build a record struct to pass to celestrakRecordToSat
                rec = struct();
                for h = 1:numel(header)
                    fieldName = strtrim(header{h});
                    val = strtrim(vals{h});
                    % Convert numeric fields
                    numVal = str2double(val);
                    if ~isnan(numVal)
                        rec.(fieldName) = numVal;
                    else
                        rec.(fieldName) = val;
                    end
                end
                
                if isfield(rec, 'NORAD_CAT_ID')
                    sat = celestrakRecordToSat(rec, groupName);
                    db = [db; sat];
                end
            catch
                continue;
            end
        end
    end

    function catalog = deduplicateCatalogByNorad(catalog)
        if isempty(catalog), return; end
        ids = [catalog.noradID];
        validIdx = ~isnan(ids);
        catalog = catalog(validIdx);
        ids = ids(validIdx);
        
        [~, ia] = unique(ids, 'stable');
        catalog = catalog(ia);
    end

    function catalog = loadCelesTrakGroup(groupName)
        catalog = [];
        opts = weboptions('Timeout', 20, 'UserAgent', 'MATLAB Satellite Dashboard');
        
        % Try JSON
        try
            urlJson = sprintf('https://celestrak.org/NORAD/elements/gp.php?GROUP=%s&FORMAT=json', groupName);
            raw = webread(urlJson, opts);
            catalog = normalizeCelesTrakJSON(raw, groupName);
        catch
            % Try CSV fallback
            try
                urlCsv = sprintf('https://celestrak.org/NORAD/elements/gp.php?GROUP=%s&FORMAT=csv', groupName);
                rawText = webread(urlCsv, opts);
                catalog = normalizeCelesTrakCSV(rawText, groupName);
            catch
                % Failed both
            end
        end
    end

    function loadFullCelesTrakCatalog(forceRefresh)
        if nargin < 1, forceRefresh = false; end
        s = fig.UserData;
        mode = ddCatalogMode.Value;
        
        % Check Caches
        if ~forceRefresh
            nowUTC = ensureUTC(datetime('now','TimeZone','UTC'));
            if strcmp(mode, 'Heavens-Above Observable Objects') && ~isempty(s.heavensAboveCatalog)
                ageHrs = hours(nowUTC - s.heavensAboveFetchedAt);
                if ageHrs < 12
                    s.fullCatalog = s.heavensAboveCatalog;
                    s.catalogLoaded = true;
                    fig.UserData = s;
                    taRes.Value = [taRes.Value; {'[INFO] Using cached Heavens-Above catalog.'}];
                    updateCatalogStatus(); updateDropdowns(); return;
                end
            elseif s.catalogLoaded
                ageHrs = hours(nowUTC - s.catalogFetchedAt);
                if ageHrs < 6
                    taRes.Value = [taRes.Value; {'[INFO] Using cached CelesTrak catalog.'}];
                    updateCatalogStatus(); updateDropdowns(); return;
                end
            end
        end
        
        if strcmp(mode, 'Heavens-Above Observable Objects')
            try
                taRes.Value = [taRes.Value; {'Fetching Heavens-Above observable objects...'}]; drawnow;
                haDB = loadHeavensAboveObservableCatalog();
                if isempty(haDB), error('Heavens-Above load failed'); end
                
                s = fig.UserData;
                s.heavensAboveCatalog = haDB;
                s.heavensAboveFetchedAt = ensureUTC(datetime('now','TimeZone','UTC'));
                fig.UserData = s;
                
                finalizeCatalogLoading(haDB, 8, {}); % 8 curated groups
            catch
                taRes.Value = [taRes.Value; {'[WARNING] Heavens-Above fetch failed. Falling back to CelesTrak Observable...'}];
                loadObservableEarthOrbitCatalog();
            end
        elseif strcmp(mode, 'Unified Master Catalog')
            % Offline Cache check for Unified Master Catalog
            nowUTC = ensureUTC(datetime('now','TimeZone','UTC'));
            s = fig.UserData;
            if ~forceRefresh && ~isempty(s.unifiedCatalog)
                ageHrs = hours(nowUTC - s.unifiedCatalogFetchedAt);
                if ageHrs < 24 % 24 hour TTL for mega catalog
                    s.fullCatalog = s.unifiedCatalog;
                    s.catalogLoaded = true;
                    fig.UserData = s;
                    taRes.Value = [taRes.Value; {'[INFO] Using cached Unified Master Catalog.'}];
                    updateCatalogStatus(); updateDropdowns(); return;
                end
            end
            
            taRes.Value = [taRes.Value; {'Building Unified Master Catalog... This may take a while.'}];
            drawnow;
            
            db = buildUnifiedOrbitCatalog();
            
            s = fig.UserData;
            s.unifiedCatalog = db;
            s.unifiedCatalogFetchedAt = ensureUTC(datetime('now','TimeZone','UTC'));
            fig.UserData = s;
            
            finalizeCatalogLoading(db, 50, {}); % Approx 50 groups
        elseif strcmp(mode, 'Observable Earth Orbit Catalog')
            loadObservableEarthOrbitCatalog();
        else
            groups = {'active'};
            if strcmp(mode, 'CelesTrak Multi-Group Full Catalog')
                groups = {
                    'active', 'stations', 'visual', 'weather', 'noaa', 'goes', ...
                    'resource', 'sarsat', 'dmc', 'tdrss', 'argos', 'planet', ...
                    'spire', 'geo', 'intelsat', 'ses', 'iridium', 'iridium-NEXT', ...
                    'starlink', 'oneweb', 'orbcomm', 'globalstar', 'swarm', ...
                    'amateur', 'x-comm', 'other-comm', 'satnogs', 'gorizont', ...
                    'raduga', 'molniya', 'gnss', 'gps-ops', 'glo-ops', 'galileo', ...
                    'beidou', 'sbas', 'nnss', 'musson', 'science', 'geodetic', ...
                    'engineering', 'education'
                };
            end
            
            taRes.Value = [taRes.Value; {sprintf('Starting %s catalog fetch...', mode)}];
            drawnow;
            
            [fullCatalog, loadedCount, failedGroups] = loadCelesTrakGroupList(groups);
            
            if isempty(fullCatalog)
                taRes.Value = [taRes.Value; {'[ERROR] All catalog groups failed to load.'}];
                return;
            end
            
            finalizeCatalogLoading(fullCatalog, loadedCount, failedGroups);
        end
    end

    function loadObservableEarthOrbitCatalog()
        observableGroups = {
            'active', 'stations', 'visual', 'weather', 'noaa', 'goes', ...
            'resource', 'sarsat', 'dmc', 'tdrss', 'argos', 'planet', 'spire', ...
            'geo', 'intelsat', 'ses', 'iridium', 'iridium-NEXT', 'starlink', 'oneweb', ...
            'orbcomm', 'globalstar', 'swarm', 'amateur', 'x-comm', 'other-comm', ...
            'satnogs', 'gorizont', 'raduga', 'molniya', 'gnss', 'gps-ops', 'glo-ops', ...
            'galileo', 'beidou', 'sbas', 'nnss', 'musson', 'science', 'geodetic', ...
            'engineering', 'education', 'last-30-days', '1982-092', ...
            'cosmos-2251-debris', 'iridium-33-debris'
        };
        
        taRes.Value = [taRes.Value; {'Starting Observable Earth Orbit Catalog fetch...'}];
        drawnow;
        
        [fullCatalog, loadedCount, failedGroups] = loadCelesTrakGroupList(observableGroups);
        
        % Inject Moon (Natural Observable Object)
        moon = emptySatelliteRecord();
        moon.name = 'MOON'; moon.displayName = 'MOON (Earth Natural Satellite)';
        moon.category = 'Natural Satellite'; moon.operator = 'Nature';
        moon.noradID = 99999; % Pseudo ID
        moon.a_km = 384400; moon.e = 0.0549; moon.i_deg = 5.14;
        moon.raan_deg = 0; moon.argp_deg = 0; moon.M_deg = 0;
        moon.period_min = 39343; % ~27.32 days
        moon.objectClass = 'Natural Satellite';
        moon.sourceGroup = 'Solar System';
        
        fullCatalog = [fullCatalog; moon];
        
        if isempty(fullCatalog)
            taRes.Value = [taRes.Value; {'[ERROR] Observable catalog failed to load.'}];
            return;
        end
        
        finalizeCatalogLoading(fullCatalog, loadedCount, failedGroups);
    end

    function [db, loadedCount, failedGroups] = loadCelesTrakGroupList(groups)
        db = [];
        loadedCount = 0;
        failedGroups = {};
        for i = 1:numel(groups)
            gName = groups{i};
            lblCatalogStatus.Text = sprintf('Loading group %d/%d: %s', i, numel(groups), gName);
            drawnow limitrate;
            
            groupData = loadCelesTrakGroup(gName);
            if ~isempty(groupData)
                db = [db; groupData];
                loadedCount = loadedCount + 1;
            else
                failedGroups{end+1} = gName;
            end
        end
    end

    function db = buildUnifiedOrbitCatalog()
        % Expanded mega-list of CelesTrak groups
        expandedGroups = {
            'active', 'stations', 'visual', 'weather', 'noaa', 'goes', ...
            'resource', 'sarsat', 'dmc', 'tdrss', 'argos', 'planet', ...
            'spire', 'geo', 'intelsat', 'ses', 'iridium', 'iridium-NEXT', ...
            'starlink', 'oneweb', 'orbcomm', 'globalstar', 'swarm', ...
            'amateur', 'x-comm', 'other-comm', 'satnogs', 'gorizont', ...
            'raduga', 'molniya', 'gnss', 'gps-ops', 'glo-ops', 'galileo', ...
            'beidou', 'sbas', 'nnss', 'musson', 'science', 'geodetic', ...
            'engineering', 'education', 'military', 'radar', 'cubesat', ...
            'last-30-days', 'tle-new', 'analyst', 'cosmos-2251-debris', ...
            'iridium-33-debris'
        };
        
        [celesDB, ~, ~] = loadCelesTrakGroupList(expandedGroups);
        haDB = loadHeavensAboveObservableCatalog();
        
        db = mergeCatalogs(celesDB, haDB);
        
        s = fig.UserData;
        if isfield(s, 'customTelemetryCatalog') && ~isempty(s.customTelemetryCatalog)
            taRes.Value = [taRes.Value; {'Merging Local Custom Telemetry Catalog...'}]; drawnow;
            db = mergeCatalogs(db, s.customTelemetryCatalog);
        end
    end


    function db = mergeCatalogs(dbA, dbB)
        if isempty(dbA), db = dbB; return; end
        if isempty(dbB), db = dbA; return; end
        dbA = normalizeSatelliteSchema(dbA);
        dbB = normalizeSatelliteSchema(dbB);
        db = [dbA; dbB];
    end

    function index = buildCatalogSearchIndex(db)
        index = cell(numel(db), 1);
        for i = 1:numel(db)
            index{i} = upper(strjoin({ ...
                db(i).displayName, db(i).name, db(i).objectClass, ...
                db(i).category, db(i).sourceGroup, num2str(db(i).noradID), ...
                db(i).visibilitySource, db(i).orbitType, db(i).internationalDesignator ...
            }, ' '));
        end
    end

    function updateCatalogStats(db)
        totalCount = numel(db);
        payloadCount = sum(arrayfun(@(x) strcmpi(x.objectClass, 'Payload') || strcmpi(x.objectClass, 'Mega-constellation'), db));
        debrisCount = sum(arrayfun(@(x) strcmpi(x.objectClass, 'Debris'), db));
        rocketCount = sum(arrayfun(@(x) strcmpi(x.objectClass, 'Rocket Body'), db));
        lblCatalogStats.Text = sprintf('Objects: %d | Payload: %d | Debris: %d | Rocket Bodies: %d', totalCount, payloadCount, debrisCount, rocketCount);
    end

    function finalizeCatalogLoading(fullCatalog, loadedCount, failedGroups)
        s = fig.UserData;
        mode = ddCatalogMode.Value;
        
        % Deduplicate
        lblCatalogStatus.Text = 'Deduplicating catalog...'; drawnow;
        fullCatalog = deduplicateCatalogByNorad(fullCatalog);
        fullCatalog = normalizeSatelliteSchema(fullCatalog);
        
        % Bulk classify
        lblCatalogStatus.Text = 'Classifying objects...'; drawnow;
        for i = 1:numel(fullCatalog)
            fullCatalog(i).objectClass = classifyEarthOrbitObject( ...
                fullCatalog(i).displayName, ...
                fullCatalog(i).sourceGroup, ...
                fullCatalog(i).category);
        end
        
        s.fullCatalog = fullCatalog;
        s.catalogLoaded = true;
        s.catalogFetchedAt = ensureUTC(datetime('now','TimeZone','UTC'));
        s.fullCatalogGroupsLoaded = loadedCount;
        
        lblCatalogStatus.Text = 'Building search index...'; drawnow;
        s.catalogSearchStrings = buildCatalogSearchIndex(fullCatalog);
        
        fig.UserData = s;
        
        updateCatalogStats(fullCatalog);
        updateCatalogStatus();
        updateDropdowns();
        
        msg = sprintf('[SUCCESS] Loaded %d unique objects from %d groups.', numel(fullCatalog), loadedCount);
        if ~isempty(failedGroups)
            msg = [msg ' Failed: ' strjoin(failedGroups, ', ')];
        end
        taRes.Value = [taRes.Value; {msg}];
        
        if strcmp(mode, 'Observable Earth Orbit Catalog')
            lblCatalogStatus.Text = sprintf('Observable catalog loaded: %d unique Earth-orbit objects', numel(fullCatalog));
        end
    end
    
    btnLoadFullCatalog.ButtonPushedFcn = @(~,~) loadFullCelesTrakCatalog(false);
    btnRefreshCatalog.ButtonPushedFcn = @(~,~) loadFullCelesTrakCatalog(true);
    ddCatalogMode.ValueChangedFcn = @(~,~) updateDropdowns();

    updateCatalogStatus();
    updateDropdowns();
    syncReferencesVisibility();

    function safeDeleteHandle(h)
        if ~isempty(h) && isvalid(h)
            delete(h);
        end
    end

    function updateActiveSatList()
        s = fig.UserData;
        if isempty(s.activeSats)
            lbActiveSats.Items = {'No active satellites'};
            lbActiveSats.Value = 'No active satellites';
            return;
        end
        names = {s.activeSats.name};
        lbActiveSats.Items = names;
        if isempty(lbActiveSats.Value) || strcmp(lbActiveSats.Value, 'No active satellites') || ~any(strcmp(lbActiveSats.Value, names))
            lbActiveSats.Value = names{end};
        end
    end

    function toggleTracking()
        s = fig.UserData;
        if s.isAnimating
            pauseTracking();
        else
            startTracking();
        end
    end

    function pauseTracking()
        if ~isvalid(fig), return; end
        s = fig.UserData;
        s.isAnimating = false;
        s.animationID = s.animationID + 1;
        fig.UserData = s;
        if isvalid(btnStart)
            btnStart.Text = '▶ Start Tracking';
            btnStart.BackgroundColor = col.success;
        end
    end

    function resetAll()
        pauseTracking();
        s = fig.UserData;
        for j = 1:length(s.activeSats)
            sat = s.activeSats(j);
            safeDeleteHandle(sat.hOrbit3D);
            safeDeleteHandle(sat.hM3D);
            safeDeleteHandle(sat.hT3D);
            safeDeleteHandle(sat.hM2D);
            safeDeleteHandle(sat.hTrail2D);
        end
        s.activeSats = repmat(emptySatVis(), 0, 1);
        fig.UserData = s;
        delete(findall(ax3D, 'Tag', 'SatData'));
        delete(findall(ax2D, 'Tag', 'SatData'));
        updateActiveSatList();
        taRes.Value = {'All satellites and orbits cleared.'};
        lblEpoch.Text = 'Epoch: --';
    end
    btnReset.ButtonPushedFcn = @(~,~) resetAll();

    function clearTrails()
        s = fig.UserData;
        for k = 1:numel(s.activeSats)
            s.activeSats(k).gt_lat = [];
            s.activeSats(k).gt_lon = [];
            if isvalid(s.activeSats(k).hTrail2D)
                set(s.activeSats(k).hTrail2D, 'XData', NaN, 'YData', NaN);
            end
        end
        fig.UserData = s;
        taRes.Value = [taRes.Value; {'[INFO] Ground track trails cleared.'}];
    end
    btnClearTrails.ButtonPushedFcn = @(~,~) clearTrails();

    function removeSelectedSatellite()
        s = fig.UserData;
        if isempty(s.activeSats), return; end
        selName = lbActiveSats.Value;
        if isempty(selName) || strcmp(selName, 'No active satellites'), return; end
        
        idx = find(strcmp({s.activeSats.name}, selName), 1);
        if isempty(idx), return; end
        
        sat = s.activeSats(idx);
        safeDeleteHandle(sat.hOrbit3D);
        safeDeleteHandle(sat.hM3D);
        safeDeleteHandle(sat.hT3D);
        safeDeleteHandle(sat.hM2D);
        safeDeleteHandle(sat.hTrail2D);
        
        s.activeSats(idx) = [];
        fig.UserData = s;
        
        updateActiveSatList();
        taRes.Value = [taRes.Value; {['Removed: ' selName]}];
    end
    btnRemoveSat.ButtonPushedFcn = @(~,~) removeSelectedSatellite();

    function addSelectedSatellite()
        try
            s = fig.UserData;
            if ~isstruct(s) || ~isfield(s, 'activeSats') || ~isstruct(s.activeSats)
                s.activeSats = repmat(emptySatVis(), 0, 1);
                fig.UserData = s;
            end
            
            nid = normalizeNoradValue(ddSat.Value);
            if isnan(nid) || nid == 0
                taRes.Value = {'No valid satellite selected.'}; return; 
            end
            
            activeDB = getActiveCatalog();
            if ~isstruct(activeDB) || ~isfield(activeDB, 'noradID')
                taRes.Value = {'[ERROR] Satellite database is not a valid struct array.'}; return;
            end
            
            satIdx = find([activeDB.noradID] == nid, 1);
            if isempty(satIdx)
                taRes.Value = {sprintf('[ERROR] NORAD ID %.0f not found in database.', nid)}; return; 
            end
            satDef = activeDB(satIdx);
            
            if ~isempty(s.activeSats) && isstruct(s.activeSats) && isfield(s.activeSats, 'noradID')
                if any([s.activeSats.noradID] == nid)
                    taRes.Value = [taRes.Value; {['[INFO] ' satDef.displayName ' is already active.']}];
                    return;
                end
            end
            
            taRes.Value = [taRes.Value; {['Loading ' satDef.displayName '...']}]; drawnow;
            
            [tle1, tle2, src] = fetchTLEString(satDef);
            [isValidTLE, msg] = validateTLELines(tle1, tle2, satDef.noradID);
            
            if isValidTLE
                satrec = parseTLE_full(tle1, tle2);
                satrec.source = src;
            else
                satrec = buildSatrecFromPreset(satDef);
                src = 'Preset Keplerian Fallback';
                taRes.Value = [taRes.Value; {['[INFO] Live TLE unavailable (' msg '). Using preset educational fallback.']}];
            end
            
            validateSatrec(satrec, R_EARTH);
            
            cOrbit = col.orbitLEO;
            if satrec.a > 40000, cOrbit = col.orbitGEO;
            elseif satrec.a > 15000, cOrbit = col.orbitMEO; end
            
            satVis = createSatVisObj(satDef.displayName, satDef.noradID, satrec, cOrbit, true);
            
            if ~isstruct(satVis) || ~isfield(satVis, 'noradID')
                taRes.Value = {'[ERROR] createSatVisObj did not return a valid satVis struct.'};
                return;
            end
            
            s = fig.UserData;
            s.activeSats(end+1) = satVis;
            fig.UserData = s;
            
            updateActiveSatList();
            
            taRes.Value = [taRes.Value; {
                sprintf('--- %s ---', satDef.displayName);
                sprintf('Data Source : %s', src);
                sprintf('Orbit Type  : %s', satDef.orbitType);
                sprintf('Semi-major  : %.1f km', satrec.a);
                sprintf('Eccentricity: %.5f', satrec.ecco);
                sprintf('Inclination : %.2f deg', rad2deg(satrec.inclo));
                sprintf('Epoch       : %s UTC', datestr(satrec.epoch, 'yyyy-mm-dd HH:MM:SS'));
                '';
                'Ready to track.'
            }];
            lblEpoch.Text = sprintf('Epoch: %s', datestr(satrec.epoch, 'yyyy-mm-dd HH:MM:SS'));
            
        catch ME
            taRes.Value = {'[CALLBACK ERROR]'; ME.message; 'Stack trace:'};
            for k = 1:numel(ME.stack), taRes.Value{end+1} = sprintf('%s - line %d', ME.stack(k).name, ME.stack(k).line); end
        end
    end
    btnAddSat.ButtonPushedFcn = @(~,~) addSelectedSatellite();

    function loadManualTLE()
        nm = efTleName.Value; l1 = efTleL1.Value; l2 = efTleL2.Value;
        try
            [isValid, msg] = validateTLELines(l1, l2, 0);
            if ~isValid, error(msg); end
            satrec = parseTLE_full(l1, l2);
            validateSatrec(satrec, R_EARTH);
            
            satVis = createSatVisObj(nm, 0, satrec, col.orbitLEO, true);
            s = fig.UserData;
            s.activeSats(end+1) = satVis;
            fig.UserData = s;
            updateActiveSatList();
            
            lblEpoch.Text = sprintf('Epoch: %s', datestr(satrec.epoch, 'yyyy-mm-dd HH:MM:SS'));
            taRes.Value = [taRes.Value; {'Manual TLE loaded successfully.'}];
        catch ME
            taRes.Value = [taRes.Value; {['[ERROR] TLE Parse Failed: ' ME.message]}];
        end
    end
    btnLoadMan.ButtonPushedFcn = @(~,~) loadManualTLE();

    function genCustomOrbit()
        satrec.a = efC_A.Value; satrec.ecco = efC_E.Value;
        satrec.inclo = efC_I.Value * pi/180; satrec.nodeo = efC_R.Value * pi/180;
        satrec.argpo = efC_W.Value * pi/180; satrec.mo = efC_M.Value * pi/180;
        satrec.n_rad_s = sqrt(mu / satrec.a^3);
        satrec.epoch = ensureUTC(datetime('now', 'TimeZone', 'UTC'));
        
        validateSatrec(satrec, R_EARTH);
        satVis = createSatVisObj(efC_Name.Value, 0, satrec, col.orbitHEO, true);
        
        s = fig.UserData;
        s.activeSats(end+1) = satVis;
        fig.UserData = s;
        updateActiveSatList();
        
        taRes.Value = [taRes.Value; {'Custom Keplerian orbit loaded.'}];
        lblEpoch.Text = 'Epoch: Custom (Now)';
        tg.SelectedTab = tabSci;
    end
    btnC_Gen.ButtonPushedFcn = @(~,~) genCustomOrbit();



    % --- Unified Object Creation ---
    function satVis = createSatVisObj(name, noradID, satrec, drawCol, showLabel)
        sState = fig.UserData;
        satVis = emptySatVis();
        satVis.name = name;
        satVis.noradID = noradID;
        satVis.satrec = satrec;
        
        periodSec = 2*pi / satrec.n_rad_s;
        sampleTimes = satrec.epoch + seconds(linspace(0, periodSec, 300));
        x = zeros(size(sampleTimes)); y = zeros(size(sampleTimes)); z = zeros(size(sampleTimes));
        
        for k = 1:numel(sampleTimes)
            [r_eci, ~] = propagateKeplerUTC(satrec, sampleTimes(k));
            x(k) = r_eci(1); y(k) = r_eci(2); z(k) = r_eci(3);
        end
        
        satVis.hOrbit3D = plot3(ax3D, x, y, z, '--', 'Color', [drawCol 0.5], 'Tag', 'SatData', 'Parent', universeTform);
        
        [r_eci_start, ~] = propagateKeplerUTC(satrec, sState.simTime);
        mSize = 8; mCol = col.sat;
        if noradID == 99999 % Moon
            mSize = 12; mCol = [0.8 0.8 0.8];
        end
        satVis.hM3D = plot3(ax3D, r_eci_start(1), r_eci_start(2), r_eci_start(3), 'o', 'MarkerSize', mSize, 'MarkerFaceColor', mCol, 'MarkerEdgeColor', [0 0 0], 'Tag', 'SatData', 'Parent', universeTform);
            
        satVis.hT3D = text(ax3D, r_eci_start(1), r_eci_start(2), r_eci_start(3), ['  ' name], 'Color', col.text, 'FontSize', 9, 'Interpreter', 'none', 'Tag', 'SatData', 'Parent', universeTform);
        if ~showLabel, satVis.hT3D.Visible = 'off'; end
        
        satVis.hM2D = plot(ax2D, 0, 0, 'o', 'MarkerSize', 6, 'MarkerFaceColor', mCol, 'MarkerEdgeColor', [1 1 1], 'Tag', 'SatData');
        satVis.hTrail2D = plot(ax2D, NaN, NaN, '-', 'Color', drawCol, 'LineWidth', 1.2, 'Tag', 'SatData');
        
        maxR = satrec.a * (1 + satrec.ecco) * 1.2; maxR = max(maxR, R_EARTH*1.5);
        xlim(ax3D, [-maxR maxR]); ylim(ax3D, [-maxR maxR]); zlim(ax3D, [-maxR maxR]);
    end

    % --- Main Animation Loop ---
    function startTracking()
        s = fig.UserData;
        if isempty(s.activeSats)
            taRes.Value = [taRes.Value; {'[WARNING] No active satellites to track.'}];
            return;
        end
        
        s.isAnimating = true;
        s.animationID = s.animationID + 1;
        myID = s.animationID;
        
        if ~isfield(s, 'simTime') || isnat(s.simTime)
            s.simTime = ensureUTC(datetime('now', 'TimeZone', 'UTC'));
        end
        
        fig.UserData = s;
        btnStart.Text = '⏸ Pause Tracking';
        btnStart.BackgroundColor = col.alert;
        
        frameCounter = 0;
        
        try
            while true
                if ~isvalid(fig) || ~isvalid(ax3D), return; end
                s = fig.UserData;
                if ~s.isAnimating || s.animationID ~= myID, break; end
                
                frameCounter = frameCounter + 1;
                
                s.timeStep = efTimeStep.Value;
                s.speedMult = efSpeed.Value;
                targetFPS = max(1, efFPS.Value);
                dt = s.timeStep * s.speedMult;
                s.simTime = s.simTime + seconds(dt);
                fig.UserData = s; % Save advanced time so updateEarthAnimation sees it
                
                updateEarthAnimation(frameCounter);
                
                s = fig.UserData; % Re-fetch updated state from animation function
                drawnow limitrate;
                pause(1/targetFPS);
            end
        catch ME
            if isvalid(fig)
                taRes.Value = [taRes.Value; {['[ERROR] Anim crash: ' ME.message]}];
                pauseTracking();
            end
        end
    end

    function updateEarthAnimation(frameCounter)
        s = fig.UserData;
        jd = getJulianDate(s.simTime);
        gmst = calcGMST(jd);
        
        if cbShowRot.Value, earthTform.Matrix = makehgtform('zrotate', gmst);
        else, earthTform.Matrix = eye(4); end
        
        if mod(frameCounter, 10) == 0
            sunVec = approximateSunVectorECI(s.simTime);
            hSunArrow = findall(ax3D, 'Tag', 'Ref_Sun');
            if ~isempty(hSunArrow)
                scS = R_EARTH * 3.0;
                hSunArrow.UData = scS*sunVec(1); hSunArrow.VData = scS*sunVec(2); hSunArrow.WData = scS*sunVec(3);
            end
            if cbSunLight.Value, updateSunLightPos(sunVec); end
        end
        
        numActive = length(s.activeSats);
        showLabels = cbShowLabels.Value;
        for k = 1:numActive
            sat = s.activeSats(k);
            if ~isvalid(sat.hM3D), continue; end
            [r_eci, v_eci] = propagateKeplerUTC(sat.satrec, s.simTime);
            [r_ecef, v_ecef] = teme2ecef(r_eci, v_eci, gmst);
            [lat, lon, alt] = ecef2lla(r_ecef);
            set(sat.hM3D, 'XData', r_eci(1), 'YData', r_eci(2), 'ZData', r_eci(3));
            if isvalid(sat.hT3D)
                if showLabels, set(sat.hT3D, 'Position', r_eci', 'Visible', 'on');
                else, set(sat.hT3D, 'Visible', 'off'); end
            end
            if cbShowGT.Value
                if isvalid(sat.hM2D), set(sat.hM2D, 'XData', lon, 'YData', lat, 'Visible', 'on'); end
                
                if mod(frameCounter, 3) == 0
                    % Update trail with NaN injection for longitude wrapping
                    if ~isempty(sat.gt_lon)
                        if abs(lon - sat.gt_lon(end)) > 180
                            sat.gt_lon(end+1) = NaN;
                            sat.gt_lat(end+1) = NaN;
                        end
                    end
                    sat.gt_lon(end+1) = lon;
                    sat.gt_lat(end+1) = lat;
                    
                    % Limit trail length
                    if length(sat.gt_lon) > 1000
                        sat.gt_lon = sat.gt_lon(end-999:end);
                        sat.gt_lat = sat.gt_lat(end-999:end);
                    end
                    
                    if isvalid(sat.hTrail2D)
                        set(sat.hTrail2D, 'XData', sat.gt_lon, 'YData', sat.gt_lat, 'Visible', 'on');
                    end
                end
            else
                if isvalid(sat.hM2D), set(sat.hM2D, 'Visible', 'off'); end
                if isvalid(sat.hTrail2D), set(sat.hTrail2D, 'Visible', 'off'); end
            end
            s.activeSats(k) = sat;
        end
        if numActive == 1
            lblSimTime.Text = sprintf('Time: %s UTC', datestr(s.simTime, 'yyyy-mm-dd HH:MM:SS'));
            lblLat.Text = sprintf('Lat: %.2f°', lat); lblLon.Text = sprintf('Lon: %.2f°', lon);
            lblAlt.Text = sprintf('Alt: %.0f km', alt); lblVel.Text = sprintf('Vel: %.2f km/s', norm(v_ecef));
        end
        fig.UserData = s;
    end
    btnStart.ButtonPushedFcn = @(~,~) toggleTracking();

    % --- TLE Fetch & Cache ---
    function [line1, line2, src] = fetchTLEString(satDef)
        sState = fig.UserData;
        line1 = ''; line2 = ''; src = '';
        
        if isempty(satDef.noradID) || satDef.noradID <= 0 || isnan(satDef.noradID)
            src = 'No valid NORAD ID'; return;
        end
        
        % Cache check (TTL 6 hours)
        if isKey(sState.tleCache, satDef.noradID)
            cacheItem = sState.tleCache(satDef.noradID);
            ageHrs = hours(ensureUTC(datetime('now', 'TimeZone', 'UTC')) - cacheItem.fetchedAt);
            if ageHrs < 6
                line1 = cacheItem.line1; line2 = cacheItem.line2; 
                src = 'Session Cache'; return;
            end
        end
        
        % Live Fetch with Retries
        maxRetries = 2;
        opts = weboptions('Timeout', 5, 'UserAgent', 'Mozilla/5.0');
        url = sprintf('https://celestrak.org/NORAD/elements/gp.php?CATNR=%d&FORMAT=tle', satDef.noradID);
        
        for attempt = 1:maxRetries
            try
                tleStr = webread(url, opts);
                lines = splitlines(strtrim(tleStr));
                if length(lines) >= 3
                    line1 = lines{2}; line2 = lines{3}; 
                    src = 'Live CelesTrak';
                    
                    % Cache successful fetch
                    cacheItem.line1 = line1;
                    cacheItem.line2 = line2;
                    cacheItem.fetchedAt = ensureUTC(datetime('now', 'TimeZone', 'UTC'));
                    cacheItem.source = src;
                    sState.tleCache(satDef.noradID) = cacheItem;
                    fig.UserData = sState;
                    return;
                end
            catch ME
                pause(0.3);
            end
        end
        src = 'Preset Keplerian Fallback';
    end

end

%% ========================================================================
%  UNIFIED KEPLERIAN PROPAGATOR (SINGLE SOURCE OF TRUTH)
% =========================================================================

function [r_eci, v_eci] = propagateKeplerUTC(satrec, tUTC)
    mu = 398600.4418;
    tUTC = ensureUTC(tUTC);
    epochUTC = ensureUTC(satrec.epoch);
    dt = seconds(tUTC - epochUTC);

    M = satrec.mo + satrec.n_rad_s * dt;
    M = mod(M, 2*pi);

    E = solveKepler(M, satrec.ecco);
    nu = 2 * atan2(sqrt(1 + satrec.ecco) * sin(E/2), sqrt(1 - satrec.ecco) * cos(E/2));

    rmag = satrec.a * (1 - satrec.ecco * cos(E));
    p = satrec.a * (1 - satrec.ecco^2);

    r_pf = [rmag*cos(nu); rmag*sin(nu); 0];
    v_pf = sqrt(mu/p) * [-sin(nu); satrec.ecco + cos(nu); 0];

    R3_W = rotzRad(satrec.nodeo);
    R1_i = rotxRad(satrec.inclo);
    R3_w = rotzRad(satrec.argpo);

    Q = R3_W * R1_i * R3_w;

    r_eci = Q * r_pf;
    v_eci = Q * v_pf;
end

function E = solveKepler(M, e)
    E = M;
    if e > 0.8, E = pi; end
    for iter = 1:30
        f = E - e*sin(E) - M;
        fp = 1 - e*cos(E);
        dE = -f/fp;
        E = E + dE;
        if abs(dE) < 1e-10, break; end
    end
end

function R = rotzRad(a)
    c = cos(a); s = sin(a);
    R = [c -s 0; s c 0; 0 0 1];
end

function R = rotxRad(a)
    c = cos(a); s = sin(a);
    R = [1 0 0; 0 c -s; 0 s c];
end

%% ========================================================================
%  TIME, VALIDATION & FRAME HELPERS
% =========================================================================

function sunVec = approximateSunVectorECI(tUTC)
    tUTC = ensureUTC(tUTC);
    dayOfYear = day(tUTC, 'dayofyear');
    lambda = 2*pi * (dayOfYear - 80) / 365.25; 
    eps = deg2rad(23.44);
    sunVec = [cos(lambda); cos(eps)*sin(lambda); sin(eps)*sin(lambda)];
    sunVec = sunVec / norm(sunVec);
end

function dt = ensureUTC(dt)
    if isa(dt, 'datetime') && isempty(dt.TimeZone)
        dt.TimeZone = 'UTC';
    elseif isa(dt, 'datetime') && ~strcmp(dt.TimeZone, 'UTC')
        dt.TimeZone = 'UTC';
    end
end

function [isValid, msg] = validateTLELines(line1, line2, expectedNorad)
    isValid = false; msg = '';
    if isempty(line1) || isempty(line2)
        msg = 'Empty TLE lines.'; return;
    end
    if length(line1) < 68 || length(line2) < 68
        msg = 'TLE lines are shorter than expected.'; return;
    end
    if line1(1) ~= '1' || line2(1) ~= '2'
        msg = 'Invalid TLE line prefixes.'; return;
    end
    id1 = str2double(strtrim(line1(3:7)));
    id2 = str2double(strtrim(line2(3:7)));
    if isnan(id1) || isnan(id2) || id1 ~= id2
        msg = 'TLE NORAD IDs do not match.'; return;
    end
    if expectedNorad > 0 && id1 ~= expectedNorad
        msg = sprintf('TLE NORAD ID mismatch. Expected %d, got %d.', expectedNorad, id1); return;
    end
    isValid = true; msg = 'Valid TLE.';
end

function validateSatrec(satrec, R_EARTH)
    if ~isfield(satrec, 'a') || satrec.a < R_EARTH
        error('Invalid satrec.a: semi-major axis below Earth radius (%.2f km).', satrec.a);
    end
    if satrec.ecco < 0 || satrec.ecco >= 1
        error('Invalid eccentricity.');
    end
    if satrec.n_rad_s <= 0
        error('Invalid mean motion.');
    end
    if isempty(satrec.epoch.TimeZone)
        error('satrec.epoch must be timezone-aware UTC datetime.');
    end
end

function satrec = parseTLE_full(line1, line2)
    satrec.satnum = str2double(line1(3:7));
    epoch_yr = str2double(line1(19:20));
    epoch_days = str2double(line1(21:32));
    if epoch_yr < 57, epoch_yr = epoch_yr + 2000; else, epoch_yr = epoch_yr + 1900; end
    satrec.epoch = ensureUTC(datetime(epoch_yr, 1, 1, 0, 0, 0, 'TimeZone', 'UTC') + days(epoch_days - 1));
    
    satrec.inclo = str2double(line2(9:16)) * pi/180;
    satrec.nodeo = str2double(line2(18:25)) * pi/180;
    satrec.ecco  = str2double(['0.' line2(27:33)]);
    satrec.argpo = str2double(line2(35:42)) * pi/180;
    satrec.mo    = str2double(line2(44:51)) * pi/180;
    
    meanMotion_rev_day = str2double(line2(53:63));
    satrec.no_kozai = meanMotion_rev_day * 2*pi / 1440; % rad/min
    satrec.n_rad_s = satrec.no_kozai / 60;              % rad/s
    satrec.a = (398600.4418 / satrec.n_rad_s^2)^(1/3);
end

function satrec = buildSatrecFromPreset(sat)
    mu = 398600.4418;
    satrec.satnum = sat.noradID;
    satrec.epoch = ensureUTC(datetime('now', 'TimeZone', 'UTC'));
    satrec.a = sat.a_km;
    satrec.ecco = sat.e;
    satrec.inclo = deg2rad(sat.i_deg);
    satrec.nodeo = deg2rad(sat.raan_deg);
    satrec.argpo = deg2rad(sat.argp_deg);
    satrec.mo = deg2rad(sat.M_deg);
    satrec.n_rad_s = sqrt(mu / satrec.a^3);
    satrec.no_kozai = satrec.n_rad_s * 60;
    satrec.source = 'Preset fallback';
end

function [plon, plat] = wrapGroundTrack(lon, lat)
    plon = lon; plat = lat;
    if isempty(lon), return; end
    dlon = diff(lon);
    idx = find(abs(dlon) > 180);
    if isempty(idx), return; end
    N = length(lon) + length(idx);
    plon = NaN(1, N); plat = NaN(1, N);
    old_idx = 1; new_idx = 1;
    for i = 1:length(idx)
        n_copy = idx(i) - old_idx + 1;
        plon(new_idx : new_idx+n_copy-1) = lon(old_idx : idx(i));
        plat(new_idx : new_idx+n_copy-1) = lat(old_idx : idx(i));
        new_idx = new_idx + n_copy + 1; old_idx = idx(i) + 1;
    end
    plon(new_idx:end) = lon(old_idx:end); plat(new_idx:end) = lat(old_idx:end);
end

function jd = getJulianDate(dt)
    y = dt.Year; m = dt.Month; d = dt.Day;
    h = dt.Hour; mn = dt.Minute; s = dt.Second;
    if m <= 2, y = y - 1; m = m + 12; end
    A = floor(y/100); B = 2 - A + floor(A/4);
    jd = floor(365.25*(y + 4716)) + floor(30.6001*(m+1)) + d + B - 1524.5;
    jd = jd + (h + mn/60 + s/3600)/24;
end

function gmst = calcGMST(jd)
    T = (jd - 2451545.0) / 36525.0;
    gmst_sec = 67310.54841 + (876600*3600 + 8640184.812866)*T + 0.093104*T^2 - 6.2e-6*T^3;
    gmst = mod(gmst_sec, 86400) / 240 * pi / 180; 
end

function [r_ecef, v_ecef] = teme2ecef(r_eci, v_eci, gmst)
    cg = cos(gmst); sg = sin(gmst);
    R = [cg, sg, 0; -sg, cg, 0; 0, 0, 1];
    r_ecef = R * r_eci;
    omega_earth = [0; 0; 7.292115e-5]; 
    v_ecef = R * v_eci - cross(omega_earth, r_ecef);
end

function [lat, lon, alt] = ecef2lla(r_ecef)
    a = 6378.137; e2 = 0.00669437999014;
    x = r_ecef(1); y = r_ecef(2); z = r_ecef(3);
    p = sqrt(x^2 + y^2);
    lon = atan2(y, x);
    lat = atan2(z, p*(1-e2));
    for i=1:5
        N = a / sqrt(1 - e2*sin(lat)^2);
        alt = p/cos(lat) - N;
        lat = atan2(z, p*(1 - e2*N/(N+alt)));
    end
    lat = lat * 180/pi; lon = lon * 180/pi;
end

function drawProceduralEarth(ax, tform, r, col)
    [xS, yS, zS] = sphere(40);
    earthRGB = zeros(size(zS,1), size(zS,2), 3);
    for row = 1:size(zS,1)
        latF = abs(zS(row,1));
        if latF > 0.85, rgb = col.ice;
        elseif latF > 0.40, rgb = [0.15 0.42 0.75];
        else, rgb = col.earth; end
        earthRGB(row,:,1) = rgb(1); earthRGB(row,:,2) = rgb(2); earthRGB(row,:,3) = rgb(3);
    end
    surf(ax, r*xS, r*yS, r*zS, earthRGB, 'EdgeColor', col.earthEdge, 'EdgeAlpha', 0.2, 'FaceLighting', 'gouraud', 'Parent', tform);
    light(ax, 'Position', [1 0 0], 'Style', 'infinite');
end

%% ========================================================================
%  DATABASE CONSTRUCTION WITH KEPLERIAN FALLBACKS
% =========================================================================

function s = createSat(name, disp, cat, op, cou, orb, nid, ts, miss, a_km, e, i_deg, raan_deg, argp_deg, M_deg, period_min, conf, note)
    s = emptySatelliteRecord();
    s.name = name; s.displayName = disp; s.category = cat; s.operator = op;
    s.country = cou; s.orbitType = orb; s.noradID = nid; s.tleSearchName = ts;
    s.missionDescription = miss; s.a_km = a_km; s.e = e; s.i_deg = i_deg;
    s.raan_deg = raan_deg; s.argp_deg = argp_deg; s.M_deg = M_deg;
    s.period_min = period_min; s.dataConfidence = conf; s.sourceNote = note;
    s.objectClass = classifyEarthOrbitObject(s.displayName, s.sourceGroup, s.category);
end

function db = buildTurkishSatelliteCatalog()
    d{1} = createSat('TURKSAT 3A', 'TÜRKSAT 3A', 'Communication (GEO)', 'Turksat A.S.', 'Türkiye', 'GEO', 33055, 'TURKSAT 3A', 'Geostationary comms', 42164, 0.0001, 0, 0, 0, 0, 1436, 'High', 'Live TLE available');
    d{2} = createSat('TURKSAT 4A', 'TÜRKSAT 4A', 'Communication (GEO)', 'Turksat A.S.', 'Türkiye', 'GEO', 39524, 'TURKSAT 4A', 'Geostationary comms', 42164, 0.0001, 0, 0, 0, 0, 1436, 'High', 'Live TLE available');
    d{3} = createSat('TURKSAT 4B', 'TÜRKSAT 4B', 'Communication (GEO)', 'Turksat A.S.', 'Türkiye', 'GEO', 40967, 'TURKSAT 4B', 'Geostationary comms', 42164, 0.0001, 0, 0, 0, 0, 1436, 'High', 'Live TLE available');
    d{4} = createSat('TURKSAT 5A', 'TÜRKSAT 5A', 'Communication (GEO)', 'Turksat A.S.', 'Türkiye', 'GEO', 47306, 'TURKSAT 5A', 'Geostationary comms', 42164, 0.0001, 0, 0, 0, 0, 1436, 'High', 'Live TLE available');
    d{5} = createSat('TURKSAT 5B', 'TÜRKSAT 5B', 'Communication (GEO)', 'Turksat A.S.', 'Türkiye', 'GEO', 50212, 'TURKSAT 5B', 'Geostationary comms', 42164, 0.0001, 0, 0, 0, 0, 1436, 'High', 'Live TLE available');
    d{6} = createSat('TURKSAT 6A', 'TÜRKSAT 6A', 'Communication (GEO)', 'Turksat A.S.', 'Türkiye', 'GEO', 60232, 'TURKSAT 6A', 'Geostationary comms', 42164, 0.0001, 0, 0, 0, 0, 1436, 'High', 'Live TLE available');
    d{7} = createSat('GOKTURK-1A', 'GÖKTÜRK-1', 'Earth Obs (LEO)', 'Turkish MoD', 'Türkiye', 'LEO', 41875, 'GOKTURK-1A', 'High res Earth obs', 7078, 0.001, 98.2, 0, 0, 0, 98, 'High', 'Live TLE available');
    d{8} = createSat('GOKTURK-2', 'GÖKTÜRK-2', 'Earth Obs (LEO)', 'Turkish MoD', 'Türkiye', 'LEO', 39030, 'GOKTURK-2', 'High res Earth obs', 7068, 0.001, 98.2, 0, 0, 0, 98, 'High', 'Live TLE available');
    d{9} = createSat('IMECE', 'İMECE', 'Earth Obs (LEO)', 'Tubitak Space', 'Türkiye', 'LEO', 56214, 'IMECE', 'High res Earth obs', 7058, 0.001, 97.9, 0, 0, 0, 98, 'High', 'Live TLE available');
    d{10} = createSat('RASAT', 'RASAT', 'Earth Obs (LEO)', 'Tubitak Space', 'Türkiye', 'LEO', 37789, 'RASAT', 'Earth obs', 7068, 0.001, 98.2, 0, 0, 0, 98, 'Medium', 'Historical/Live');
    d{11} = createSat('BILSAT 1', 'BİLSAT-1', 'Earth Obs (LEO)', 'Tubitak Space', 'Türkiye', 'LEO', 27939, 'BILSAT 1', 'First Turkish earth obs', 7068, 0.001, 98.2, 0, 0, 0, 98, 'Low', 'Historical');
    d{12} = createSat('ModelSat', 'Türksat ModelSat', 'Education', 'AST105', 'Türkiye', 'LEO', -1, '', 'Educational Demo', 6700, 0, 45, 0, 0, 0, 90, 'Simulated', 'Preset Keplerian');
    db = [d{:}];
end

function db = buildGlobalSatelliteCatalog()
    t{1} = createSat('ISS', 'ISS (ZARYA)', 'Space Stations', 'Multinational', 'Multinational', 'LEO', 25544, 'ISS (ZARYA)', 'International Space Station', 6798, 0.0005, 51.6, 0, 0, 0, 92, 'High', 'Live TLE available');
    t{2} = createSat('HST', 'HUBBLE TELESCOPE', 'Science', 'NASA', 'USA', 'LEO', 20580, 'HST', 'Space Telescope', 6918, 0.0003, 28.5, 0, 0, 0, 95, 'High', 'Live TLE available');
    t{3} = createSat('TERRA', 'TERRA', 'Weather', 'NASA', 'USA', 'LEO', 25994, 'TERRA', 'Earth observing', 7088, 0.0001, 98.2, 0, 0, 0, 99, 'High', 'Live TLE available');
    t{4} = createSat('AQUA', 'AQUA', 'Weather', 'NASA', 'USA', 'LEO', 27424, 'AQUA', 'Earth observing', 7088, 0.0001, 98.2, 0, 0, 0, 99, 'High', 'Live TLE available');
    t{5} = createSat('NOAA 15', 'NOAA 15', 'Weather', 'NOAA', 'USA', 'LEO', 25338, 'NOAA 15', 'Weather', 7185, 0.001, 98.7, 0, 0, 0, 101, 'High', 'Live TLE available');
    t{6} = createSat('NOAA 18', 'NOAA 18', 'Weather', 'NOAA', 'USA', 'LEO', 28654, 'NOAA 18', 'Weather', 7230, 0.001, 99.0, 0, 0, 0, 102, 'High', 'Live TLE available');
    t{7} = createSat('SENTINEL-1A', 'SENTINEL-1A', 'Earth Obs', 'ESA', 'Europe', 'LEO', 39634, 'SENTINEL-1A', 'Radar obs', 7071, 0.0001, 98.2, 0, 0, 0, 98, 'High', 'Live TLE available');
    t{8} = createSat('SENTINEL-2A', 'SENTINEL-2A', 'Earth Obs', 'ESA', 'Europe', 'LEO', 40697, 'SENTINEL-2A', 'Optical obs', 7164, 0.0001, 98.6, 0, 0, 0, 100, 'High', 'Live TLE available');
    t{9} = createSat('LANDSAT 8', 'LANDSAT 8', 'Earth Obs', 'NASA/USGS', 'USA', 'LEO', 39084, 'LANDSAT 8', 'Optical obs', 7083, 0.0001, 98.2, 0, 0, 0, 98, 'High', 'Live TLE available');
    t{10} = createSat('GPS BIIF-1', 'GPS BIIF-1', 'Nav (MEO)', 'USSF', 'USA', 'MEO', 36585, 'GPS BIIF-1', 'Navigation', 26560, 0.01, 55.0, 0, 0, 0, 718, 'High', 'Live TLE available');
    t{11} = createSat('GALILEO 1', 'GALILEO 1', 'Nav (MEO)', 'ESA', 'Europe', 'MEO', 37800, 'GALILEO 1', 'Navigation', 29600, 0.0002, 56.0, 0, 0, 0, 840, 'High', 'Live TLE available');
    t{12} = createSat('STARLINK', 'STARLINK (Sample)', 'Constellation', 'SpaceX', 'USA', 'LEO', 44235, 'STARLINK', 'Comms', 6928, 0.0001, 53.0, 0, 0, 0, 95, 'High', 'Live TLE available');
    t{13} = createSat('ONEWEB', 'ONEWEB (Sample)', 'Constellation', 'OneWeb', 'UK', 'LEO', 44057, 'ONEWEB', 'Comms', 7578, 0.0001, 87.9, 0, 0, 0, 109, 'High', 'Live TLE available');
    t{14} = createSat('GOES 16', 'GOES 16', 'Weather (GEO)', 'NOAA', 'USA', 'GEO', 41866, 'GOES 16', 'Weather', 42164, 0.0001, 0, 0, 0, 0, 1436, 'High', 'Live TLE available');
    t{15} = createSat('METEOSAT 11', 'METEOSAT 11', 'Weather (GEO)', 'EUMETSAT', 'Europe', 'GEO', 40732, 'METEOSAT 11', 'Weather', 42164, 0.0001, 0, 0, 0, 0, 1436, 'High', 'Live TLE available');
    db = [t{:}];
end

%% ========================================================================
%  SOLAR SYSTEM REFERENCE CATALOG (Information Only — No Visualization)
% =========================================================================

function s = createSolarRefObj(name, disp, cat, objType, central, orbitType, sma, ecc, inc, period, radius, src, desc)
    s.name = name; s.displayName = disp; s.category = cat;
    s.objectType = objType; s.centralBody = central; s.orbitType = orbitType;
    s.semiMajorAxis = sma; s.eccentricity = ecc; s.inclinationDeg = inc;
    s.orbitalPeriod = period; s.meanRadius = radius;
    s.sourceNote = src; s.description = desc;
end

function db = buildSolarSystemReferenceCatalog()
    C = @createSolarRefObj;
    n = 0;

    % --- Planets ---
    n=n+1; d{n} = C('Mercury','Mercury','Planets','Planet','Sun','Heliocentric',0.3871,0.2056,7.00,87.97,2439.7,'JPL/J2000','Closest planet to the Sun. Heavily cratered, no atmosphere.');
    n=n+1; d{n} = C('Venus','Venus','Planets','Planet','Sun','Heliocentric',0.7233,0.0068,3.39,224.7,6051.8,'JPL/J2000','Second planet. Dense CO2 atmosphere, extreme greenhouse effect.');
    n=n+1; d{n} = C('Earth','Earth','Planets','Planet','Sun','Heliocentric',1.0000,0.0167,0.00,365.25,6371.0,'JPL/J2000','Our home planet. Only known body with liquid water and life.');
    n=n+1; d{n} = C('Mars','Mars','Planets','Planet','Sun','Heliocentric',1.5237,0.0934,1.85,687.0,3389.5,'JPL/J2000','The Red Planet. Thin CO2 atmosphere, Olympus Mons.');
    n=n+1; d{n} = C('Jupiter','Jupiter','Planets','Planet','Sun','Heliocentric',5.2034,0.0484,1.30,4332.0,69911,'JPL/J2000','Largest planet. Gas giant with Great Red Spot.');
    n=n+1; d{n} = C('Saturn','Saturn','Planets','Planet','Sun','Heliocentric',9.5371,0.0542,2.48,10759.0,58232,'JPL/J2000','Ringed gas giant. Lowest density of all planets.');
    n=n+1; d{n} = C('Uranus','Uranus','Planets','Planet','Sun','Heliocentric',19.191,0.0472,0.77,30687.0,25362,'JPL/J2000','Ice giant tilted 98 degrees on its axis.');
    n=n+1; d{n} = C('Neptune','Neptune','Planets','Planet','Sun','Heliocentric',30.069,0.0086,1.77,60190.0,24622,'JPL/J2000','Farthest planet. Strongest winds in the solar system.');

    % --- Dwarf Planets ---
    n=n+1; d{n} = C('Pluto','Pluto','Dwarf Planets','Dwarf Planet','Sun','Heliocentric',39.482,0.2488,17.14,90560,1188.3,'JPL','Largest known Kuiper Belt object. Has 5 moons.');
    n=n+1; d{n} = C('Ceres','Ceres','Dwarf Planets','Dwarf Planet','Sun','Heliocentric',2.767,0.0758,10.59,1681,473,'JPL/SBDB','Largest object in the asteroid belt. Visited by Dawn.');
    n=n+1; d{n} = C('Eris','Eris','Dwarf Planets','Dwarf Planet','Sun','Heliocentric',67.781,0.4407,44.04,204199,1163,'JPL','Most massive known dwarf planet. Scattered disc object.');
    n=n+1; d{n} = C('Haumea','Haumea','Dwarf Planets','Dwarf Planet','Sun','Heliocentric',43.218,0.1912,28.19,103774,816,'JPL','Elongated shape, has rings and two moons.');
    n=n+1; d{n} = C('Makemake','Makemake','Dwarf Planets','Dwarf Planet','Sun','Heliocentric',45.430,0.1559,28.98,112897,715,'JPL','Classical Kuiper Belt object. One known moon.');

    % --- Natural Satellites ---
    n=n+1; d{n} = C('Moon','Moon','Natural Satellites','Moon','Earth','Planetocentric',384400,0.0549,5.15,27.32,1737.4,'JPL','Earths only natural satellite. Tidally locked.');
    n=n+1; d{n} = C('Phobos','Phobos','Natural Satellites','Moon','Mars','Planetocentric',9376,0.0151,1.08,0.319,11.1,'JPL','Larger moon of Mars. Heavily cratered, irregular shape.');
    n=n+1; d{n} = C('Deimos','Deimos','Natural Satellites','Moon','Mars','Planetocentric',23458,0.0002,1.79,1.263,6.2,'JPL','Smaller moon of Mars. Smooth surface.');
    n=n+1; d{n} = C('Io','Io','Natural Satellites','Moon','Jupiter','Planetocentric',421800,0.0041,0.04,1.769,1821.6,'JPL','Most volcanically active body in the solar system.');
    n=n+1; d{n} = C('Europa','Europa','Natural Satellites','Moon','Jupiter','Planetocentric',671100,0.0094,0.47,3.551,1560.8,'JPL','Ice-covered ocean world. Prime target for astrobiology.');
    n=n+1; d{n} = C('Ganymede','Ganymede','Natural Satellites','Moon','Jupiter','Planetocentric',1070400,0.0013,0.18,7.155,2634.1,'JPL','Largest moon in the solar system. Has a magnetic field.');
    n=n+1; d{n} = C('Callisto','Callisto','Natural Satellites','Moon','Jupiter','Planetocentric',1882700,0.0074,0.19,16.69,2410.3,'JPL','Most heavily cratered object in the solar system.');
    n=n+1; d{n} = C('Titan','Titan','Natural Satellites','Moon','Saturn','Planetocentric',1221870,0.0288,0.35,15.95,2574.7,'JPL','Only moon with a dense atmosphere. Methane lakes.');
    n=n+1; d{n} = C('Enceladus','Enceladus','Natural Satellites','Moon','Saturn','Planetocentric',238042,0.0047,0.02,1.370,252.1,'JPL','Icy moon with subsurface ocean and water geysers.');
    n=n+1; d{n} = C('Rhea','Rhea','Natural Satellites','Moon','Saturn','Planetocentric',527068,0.0013,0.33,4.518,763.8,'JPL','Second-largest moon of Saturn. Icy surface.');
    n=n+1; d{n} = C('Iapetus','Iapetus','Natural Satellites','Moon','Saturn','Planetocentric',3560820,0.0283,15.47,79.33,734.5,'JPL','Two-tone coloring and equatorial ridge.');
    n=n+1; d{n} = C('Triton','Triton','Natural Satellites','Moon','Neptune','Planetocentric',354759,0.0000,156.86,5.877,1353.4,'JPL','Largest moon of Neptune. Retrograde orbit, likely captured KBO.');
    n=n+1; d{n} = C('Charon','Charon','Natural Satellites','Moon','Pluto','Planetocentric',19591,0.0002,0.08,6.387,606,'JPL','Largest moon of Pluto. Mutually tidally locked.');

    % --- Asteroids ---
    n=n+1; d{n} = C('Vesta','Vesta','Asteroids','Asteroid','Sun','Heliocentric',2.3615,0.0887,7.14,1325,262.7,'JPL/SBDB','Second-largest asteroid. Visited by Dawn spacecraft.');
    n=n+1; d{n} = C('Pallas','Pallas','Asteroids','Asteroid','Sun','Heliocentric',2.7724,0.2313,34.83,1686,256,'JPL/SBDB','Third-largest asteroid. High orbital inclination.');
    n=n+1; d{n} = C('Hygiea','Hygiea','Asteroids','Asteroid','Sun','Heliocentric',3.1421,0.1146,3.83,2033,217,'JPL/SBDB','Fourth-largest asteroid. Nearly spherical shape.');
    n=n+1; d{n} = C('Eros','Eros','Asteroids','Asteroid','Sun','Heliocentric',1.4583,0.2229,10.83,643,8.42,'JPL/SBDB','First asteroid orbited and landed on (NEAR Shoemaker).');
    n=n+1; d{n} = C('Bennu','Bennu','Asteroids','Asteroid','Sun','Heliocentric',1.1264,0.2037,6.03,436,0.245,'JPL/NEO','Near-Earth asteroid. OSIRIS-REx sample return target.');
    n=n+1; d{n} = C('Ryugu','Ryugu','Asteroids','Asteroid','Sun','Heliocentric',1.1896,0.1903,5.88,474,0.45,'JPL/NEO','Near-Earth asteroid. Hayabusa2 sample return target.');
    n=n+1; d{n} = C('Apophis','Apophis','Asteroids','Asteroid','Sun','Heliocentric',0.9224,0.1911,3.33,323,0.17,'JPL/PHA','Potentially Hazardous Asteroid. Close approach 2029.');
    n=n+1; d{n} = C('Psyche','Psyche','Asteroids','Asteroid','Sun','Heliocentric',2.9227,0.1339,3.10,1828,113,'JPL/SBDB','Metal-rich asteroid. NASA Psyche mission target.');
    n=n+1; d{n} = C('Itokawa','Itokawa','Asteroids','Asteroid','Sun','Heliocentric',1.3241,0.2802,1.62,556,0.165,'JPL/SBDB','Near-Earth asteroid. First Hayabusa sample return.');

    % --- Comets ---
    n=n+1; d{n} = C('Halley','1P/Halley','Comets','Comet','Sun','Heliocentric',17.834,0.9671,162.26,27740,5.5,'JPL','Most famous periodic comet. Next perihelion ~2061.');
    n=n+1; d{n} = C('Encke','2P/Encke','Comets','Comet','Sun','Heliocentric',2.2151,0.8483,11.78,1204,2.4,'JPL','Shortest known orbital period of any comet (~3.3 years).');
    n=n+1; d{n} = C('67P','67P/Churyumov-Gerasimenko','Comets','Comet','Sun','Heliocentric',3.4630,0.6410,7.04,2354,2.0,'JPL/ESA','Rosetta mission target. Duck-shaped nucleus.');
    n=n+1; d{n} = C('Hale-Bopp','Hale-Bopp','Comets','Comet','Sun','Heliocentric',186.0,0.9951,89.43,912500,30,'JPL','Great Comet of 1997. Exceptionally bright.');
    n=n+1; d{n} = C('Tempel 1','9P/Tempel 1','Comets','Comet','Sun','Heliocentric',3.1244,0.5175,10.47,2014,3.0,'JPL','Deep Impact mission target. Stardust-NExT flyby.');
    n=n+1; d{n} = C('Wild 2','81P/Wild 2','Comets','Comet','Sun','Heliocentric',3.4413,0.5384,3.24,2330,2.0,'JPL','Stardust mission collected samples from its coma.');

    % --- Spacecraft ---
    n=n+1; d{n} = C('Voyager 1','Voyager 1','Spacecraft','Spacecraft','Sun','Heliocentric',-1,-1,-1,-1,-1,'NASA/JPL','Launched 1977. Farthest human-made object. Now in interstellar space (~160 AU).');
    n=n+1; d{n} = C('Voyager 2','Voyager 2','Spacecraft','Spacecraft','Sun','Heliocentric',-1,-1,-1,-1,-1,'NASA/JPL','Launched 1977. Only spacecraft to visit Uranus and Neptune.');
    n=n+1; d{n} = C('Pioneer 10','Pioneer 10','Spacecraft','Spacecraft','Sun','Heliocentric',-1,-1,-1,-1,-1,'NASA/JPL','Launched 1972. First spacecraft to cross the asteroid belt and fly by Jupiter.');
    n=n+1; d{n} = C('Pioneer 11','Pioneer 11','Spacecraft','Spacecraft','Sun','Heliocentric',-1,-1,-1,-1,-1,'NASA/JPL','Launched 1973. First spacecraft to fly by Saturn.');
    n=n+1; d{n} = C('New Horizons','New Horizons','Spacecraft','Spacecraft','Sun','Heliocentric',-1,-1,-1,-1,-1,'NASA/JPL','Launched 2006. First Pluto flyby (2015). Flew by Arrokoth (2019).');
    n=n+1; d{n} = C('Parker Solar Probe','Parker Solar Probe','Spacecraft','Spacecraft','Sun','Heliocentric',0.17,0.86,3.4,88,-1,'NASA/JPL','Closest spacecraft to the Sun. Studying solar corona.');
    n=n+1; d{n} = C('Solar Orbiter','Solar Orbiter','Spacecraft','Spacecraft','Sun','Heliocentric',0.56,0.37,24.0,168,-1,'ESA/NASA','High-inclination solar observation mission.');
    n=n+1; d{n} = C('Juno','Juno','Spacecraft','Spacecraft','Jupiter','Planetocentric',4200000,0.98,90,53.5,-1,'NASA/JPL','Jupiter polar orbiter. Studying atmosphere and magnetosphere.');
    n=n+1; d{n} = C('Cassini','Cassini','Spacecraft','Spacecraft','Saturn','Planetocentric',-1,-1,-1,-1,-1,'NASA/ESA','Saturn orbiter (2004-2017). Discovered Enceladus geysers. Deorbited into Saturn.');
    n=n+1; d{n} = C('Galileo','Galileo Spacecraft','Spacecraft','Spacecraft','Jupiter','Planetocentric',-1,-1,-1,-1,-1,'NASA/JPL','Jupiter orbiter (1995-2003). Discovered subsurface oceans on Europa.');
    n=n+1; d{n} = C('OSIRIS-REx','OSIRIS-REx','Spacecraft','Spacecraft','Sun','Heliocentric',-1,-1,-1,-1,-1,'NASA/JPL','Asteroid Bennu sample return mission. Sample delivered Sept 2023.');
    n=n+1; d{n} = C('Hayabusa2','Hayabusa2','Spacecraft','Spacecraft','Sun','Heliocentric',-1,-1,-1,-1,-1,'JAXA','Asteroid Ryugu sample return. Samples returned Dec 2020.');

    db = [d{:}];
end

function s = emptySatelliteRecord()
    s = struct( ...
        'name', '', ...
        'displayName', '', ...
        'category', '', ...
        'operator', '', ...
        'country', '', ...
        'orbitType', '', ...
        'noradID', NaN, ...
        'tleSearchName', '', ...
        'missionDescription', '', ...
        'a_km', NaN, ...
        'e', NaN, ...
        'i_deg', NaN, ...
        'raan_deg', NaN, ...
        'argp_deg', NaN, ...
        'M_deg', NaN, ...
        'period_min', NaN, ...
        'dataConfidence', '', ...
        'sourceNote', '', ...
        'sourceGroup', '', ...
        'internationalDesignator', '', ...
        'objectClass', 'Unknown', ...
        'visibilitySource', 'CelesTrak' ...
    );
end

function db = normalizeSatelliteSchema(db)
    template = emptySatelliteRecord();
    if isempty(db)
        db = repmat(template, 0, 1);
        return;
    end
    fields = fieldnames(template);
    normalized = repmat(template, numel(db), 1);
    for i = 1:numel(db)
        for f = 1:numel(fields)
            fn = fields{f};
            if isfield(db(i), fn)
                normalized(i).(fn) = db(i).(fn);
            else
                normalized(i).(fn) = template.(fn);
            end
        end
    end
    db = normalized;
end

function cls = classifyEarthOrbitObject(name, sourceGroup, category)
    n = upper(string(name));
    g = upper(string(sourceGroup));
    c = upper(string(category));

    if contains(n, "DEB") || contains(n, "DEBRIS") || contains(g, "DEBRIS")
        cls = 'Debris';
    elseif contains(n, "R/B") || contains(n, "ROCKET BODY") || contains(n, "AKM") || contains(n, "SL-") || contains(n, "CZ-") || contains(n, "FALCON 9 R/B")
        cls = 'Rocket Body';
    elseif contains(n, "ISS") || contains(n, "TIANGONG") || contains(n, "CSS") || contains(g, "STATIONS")
        cls = 'Space Station';
    elseif contains(n, "STARLINK") || contains(n, "ONEWEB") || contains(n, "IRIDIUM") || contains(n, "GLOBALSTAR") || contains(n, "ORBCOMM") || contains(g, "STARLINK") || contains(g, "ONEWEB")
        cls = 'Mega-constellation';
    elseif contains(n, "GPS") || contains(n, "NAVSTAR") || contains(n, "GLONASS") || contains(n, "GALILEO") || contains(n, "BEIDOU") || contains(n, "QZSS") || contains(n, "NAVIC") || contains(g, "GNSS") || contains(g, "GPS") || contains(g, "GALILEO") || contains(g, "BEIDOU")
        cls = 'Navigation';
    elseif contains(n, "NOAA") || contains(n, "GOES") || contains(n, "METEOSAT") || contains(n, "METEOR") || contains(n, "HIMAWARI") || contains(n, "FENGYUN") || contains(n, "FY-") || contains(g, "WEATHER") || contains(g, "NOAA") || contains(g, "GOES")
        cls = 'Weather';
    elseif contains(n, "TURKSAT") || contains(n, "INTELSAT") || contains(n, "SES") || contains(n, "EUTELSAT") || contains(n, "INMARSAT") || contains(n, "YAMAL") || contains(n, "ABS-") || contains(g, "COMM") || contains(g, "INTELSAT") || contains(g, "SES")
        cls = 'Communication';
    elseif contains(n, "HUBBLE") || contains(n, "TESS") || contains(n, "SWIFT") || contains(n, "CHANDRA") || contains(n, "XMM") || contains(n, "JWST") || contains(n, "AQUA") || contains(n, "TERRA") || contains(g, "SCIENCE")
        cls = 'Science';
    elseif contains(c, "PAYLOAD") || contains(c, "SATELLITE") || contains(g, "ACTIVE")
        cls = 'Payload';
    else
        cls = 'Unknown';
    end
end

function sat = inferObjectClass(sat)
    if ~isfield(sat, 'objectClass'), sat.objectClass = 'Unknown'; end
    if ~isfield(sat, 'sourceGroup'), sat.sourceGroup = ''; end
    sat.objectClass = classifyEarthOrbitObject(sat.displayName, sat.sourceGroup, sat.category);
end

function db = loadHeavensAboveObservableCatalog()
    % Heavens-Above curated set via CelesTrak visual/brightest groups
    haGroups = {'visual', 'stations', 'starlink', 'brightest', 'iridium-NEXT', 'noaa', 'goes', 'amateur'};
    [db, loadedCount, failedGroups] = loadCelesTrakGroupList(haGroups);
    
    if ~isempty(db)
        % Tag as Heavens-Above visibility source
        for i = 1:numel(db)
            db(i).visibilitySource = 'Heavens-Above';
            db(i).sourceNote = [db(i).sourceNote ' | Visibility cross-check available on Heavens-Above.com'];
        end
    end
end

function sat = heavensAboveRecordToSat(record)
    % Map HA record to standard schema (wrapper for consistency)
    sat = celestrakRecordToSat(record, 'Heavens-Above Curated');
    sat.visibilitySource = 'Heavens-Above';
end

function db = normalizeHeavensAboveSchema(db)
    db = normalizeSatelliteSchema(db);
end

function val = getFieldSafe(s, field, defaultVal)
    if isfield(s, field) && ~isempty(s.(field))
        val = s.(field);
    else
        val = defaultVal;
    end
end

%% === END OF FILE ========================================================

