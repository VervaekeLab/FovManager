function buildBrainGlobeDorsalMap(options)
%buildBrainGlobeDorsalMap Build a dorsal cortical-surface map from BrainGlobe.
%
%   Downloads a BrainGlobe atlas, projects its cortex to a dorsal (top-down)
%   surface parcellation, and writes the region polyshapes used by a
%   BrainGlobeDorsalAtlas to
%   resources/brain_atlas/<LocalName>/dorsal_map_polyshapes.mat.
%
%   This is a developer tool: the resulting .mat is committed to the
%   repository, so it only needs to be re-run when the atlas source, the
%   bregma anchor, or the projection method changes.
%
%   Name-Value options:
%
%       BrainGlobeAtlas : BrainGlobe atlas id, e.g. "allen_mouse_25um".
%       Version         : Atlas version string, e.g. "1.2".
%       LocalName       : Resource sub-folder name, e.g. "allen".
%       CortexRootId    : Structure id whose descendants form the cortex
%                         (Allen Isocortex = 315; Waxholm "Cx" = 1015).
%       BregmaVoxel     : [AP, DV, ML] bregma location in 0-based voxels.
%       AxisLimits      : [xMin xMax yMin yMax] map frame in bregma-relative
%                         mm.
%       CollapseToArea  : Collapse each surface leaf to its cortical parent.
%                         Use true when the atlas annotates cortex by layer
%                         (Allen); false when leaves are already areas (WHS).
%       CacheDir        : Folder for downloaded/extracted atlas data.
%
%   Only atlases stored in BrainGlobe "asr" orientation are supported.

    arguments
        options.BrainGlobeAtlas (1,1) string
        options.Version (1,1) string
        options.LocalName (1,1) string
        options.CortexRootId (1,1) double
        options.BregmaVoxel (1,3) double
        options.AxisLimits (1,4) double
        options.CollapseToArea (1,1) logical
        options.CacheDir (1,1) string = fullfile(tempdir, "fovmanager_brainglobe")
    end

    if ~isfolder(options.CacheDir)
        mkdir(options.CacheDir)
    end

    atlasDir = downloadBrainGlobeAtlas(options.CacheDir, ...
        options.BrainGlobeAtlas, options.Version);

    meta = jsondecode(fileread(fullfile(atlasDir, "metadata.json")));
    if ~strcmpi(meta.orientation, "asr")
        error("fovmanager:atlas:UnsupportedOrientation", ...
            "Only 'asr' atlases are supported; '%s' is '%s'.", ...
            options.BrainGlobeAtlas, meta.orientation)
    end
    resolutionMm = meta.resolution(1) / 1000;

    % Hierarchy (structures.csv) and colors (structures.json).
    structures = readtable(fullfile(atlasDir, "structures.csv"), ...
        "TextType", "string");
    colorMap = readStructureColors(fullfile(atlasDir, "structures.json"));

    annotationVolume = int32(tiffreadVolume(fullfile(atlasDir, "annotation.tiff")));

    [areaId, id2acronym] = projectDorsalSurface(annotationVolume, structures, ...
        options.CortexRootId, options.CollapseToArea);

    [mapRegions, mapBoundary] = buildRegionPolyshapes(areaId, id2acronym, ...
        colorMap, options.BregmaVoxel, resolutionMm);

    axisLimits = options.AxisLimits;
    sourceInfo = struct( ...
        "atlas", char(options.BrainGlobeAtlas), ...
        "source", "BrainGlobe atlas API", ...
        "citation", meta.citation, ...
        "version", char(options.Version), ...
        "resolutionMm", resolutionMm, ...
        "cortexRootId", options.CortexRootId, ...
        "bregmaVoxel0Based", struct("AP", options.BregmaVoxel(1), ...
            "DV", options.BregmaVoxel(2), "ML", options.BregmaVoxel(3)), ...
        "orientation", "asr", ...
        "note", ['Dorsal cortical-surface projection: most-dorsal cortex ', ...
                 'voxel per (AP,ML) column. Coordinates are ', ...
                 'bregma-relative mm.']);

    savePath = fullfile(fovmanager.localpath("brain_atlas"), ...
        options.LocalName, "dorsal_map_polyshapes.mat");
    if ~isfolder(fileparts(savePath))
        mkdir(fileparts(savePath))
    end
    save(savePath, "mapRegions", "mapBoundary", "axisLimits", "sourceInfo")

    fprintf("Wrote %s (%d regions).\n", savePath, numel(mapRegions));
end

function atlasDir = downloadBrainGlobeAtlas(cacheDir, atlasName, atlasVersion)
%downloadBrainGlobeAtlas Fetch and extract a BrainGlobe atlas from GIN.

    package = atlasName + "_v" + atlasVersion;
    atlasDir = fullfile(cacheDir, package);
    if isfolder(atlasDir) && isfile(fullfile(atlasDir, "annotation.tiff"))
        return
    end

    tarPath = fullfile(cacheDir, package + ".tar.gz");
    if ~isfile(tarPath)
        url = "https://gin.g-node.org/BrainGlobe/atlases/raw/master/" + ...
            package + ".tar.gz";
        websave(tarPath, url, weboptions("Timeout", 600));
    end

    unzipped = gunzip(tarPath, cacheDir);
    untar(unzipped{1}, cacheDir);

    if ~isfile(fullfile(atlasDir, "annotation.tiff"))
        error("fovmanager:atlas:AtlasExtractionFailed", ...
            "Expected annotation.tiff in %s after extraction.", atlasDir)
    end
end

function colorMap = readStructureColors(jsonPath)
%readStructureColors Map structure id -> [r g b] in the range 0-1.

    entries = jsondecode(fileread(jsonPath));
    ids = arrayfun(@(s) s.id, entries);
    rgb = arrayfun(@(s) s.rgb_triplet(:)', entries, "UniformOutput", false);
    rgb = vertcat(rgb{:});
    if max(rgb(:)) > 1
        rgb = rgb / 255;
    end
    colorMap = containers.Map(num2cell(ids), num2cell(rgb, 2));
end

function [areaId, id2acronym] = projectDorsalSurface(annotationVolume, ...
        structures, cortexRootId, collapseToArea)
%projectDorsalSurface Top-down cortical-surface labels as (AP x ML) ids.

    id2parent = containers.Map(structures.id, structures.parent_structure_id);
    id2acronym = containers.Map(structures.id, structures.acronym);

    isCortical = contains(structures.structure_id_path, "/" + cortexRootId + "/");
    corticalIds = structures.id(isCortical);

    % Most-dorsal cortical voxel per (ML, AP) column. In "asr" the volume is
    % (DV x ML x AP), so the dorsal surface is the first hit along dim 1.
    corticalMask = ismember(annotationVolume, corticalIds);
    [hasCortex, firstDvIndex] = max(corticalMask, [], 1);
    firstDvIndex = squeeze(firstDvIndex);
    hasCortex = squeeze(hasCortex);

    [numDv, numMl, numAp] = size(annotationVolume);
    [mlGrid, apGrid] = ndgrid(1:numMl, 1:numAp);
    linearIndex = sub2ind([numDv, numMl, numAp], ...
        firstDvIndex(:), mlGrid(:), apGrid(:));
    surfaceLeafId = reshape(annotationVolume(linearIndex), numMl, numAp);
    surfaceLeafId(~hasCortex) = 0;

    if collapseToArea
        % Collapse each surface leaf (layer) to its area-level parent, e.g.
        % Allen VISp1 -> VISp. Leaves whose parent is not cortical are kept.
        uniqueLeaves = unique(surfaceLeafId(surfaceLeafId > 0));
        collapsed = surfaceLeafId;
        for i = 1:numel(uniqueLeaves)
            leafId = uniqueLeaves(i);
            parentId = id2parent(leafId);
            if isKey(id2acronym, parentId) && ismember(parentId, corticalIds)
                collapsed(surfaceLeafId == leafId) = parentId;
            end
        end
        surfaceLeafId = collapsed;
    end

    % Orient as an image: rows = AP (anterior first), cols = ML.
    areaId = permute(surfaceLeafId, [2 1]);
end

function [mapRegions, mapBoundary] = buildRegionPolyshapes( ...
        areaId, id2acronym, colorMap, bregmaVoxel, resolutionMm)
%buildRegionPolyshapes Convert the labelled projection to mm polyshapes.

    bregmaApVoxel = bregmaVoxel(1);
    midlineMlVoxel = bregmaVoxel(3);

    % Pixel (row=AP, col=ML) to bregma-relative mm. Anterior is +y, so AP mm
    % increases toward the anterior (smaller row index).
    pixelToMm = @(row, col) deal( ...
        ((col - 1) - midlineMlVoxel) * resolutionMm, ...
        (bregmaApVoxel - (row - 1)) * resolutionMm);

    uniqueAreas = unique(areaId(areaId > 0));
    mapRegions = struct("Shape", {}, "FaceColor", {}, "Tag", {});
    for i = 1:numel(uniqueAreas)
        areaMask = areaId == uniqueAreas(i);
        shape = maskToPolyshape(areaMask, pixelToMm, 0.002);
        mapRegions(end+1) = struct("Shape", shape, ...
            "FaceColor", colorMap(uniqueAreas(i)), ...
            "Tag", char(id2acronym(uniqueAreas(i)))); %#ok<AGROW>
    end

    boundaryShape = maskToPolyshape(areaId > 0, pixelToMm, 0.004);
    mapBoundary = struct("Shape", boundaryShape, ...
        "FaceColor", [1 1 1] * 0.2, "Tag", "CortexBoundary");
end

function shape = maskToPolyshape(mask, pixelToMm, reduceTolerance)
%maskToPolyshape Outer boundaries of a binary mask as a single polyshape.

    boundaries = bwboundaries(mask, "noholes");
    xData = [];
    yData = [];
    for k = 1:numel(boundaries)
        loop = reducepoly(boundaries{k}, reduceTolerance);
        [xMm, yMm] = pixelToMm(loop(:, 1), loop(:, 2));
        xData = [xData; xMm; NaN]; %#ok<AGROW>
        yData = [yData; yMm; NaN]; %#ok<AGROW>
    end
    xData(end) = [];
    yData(end) = [];

    warningState = warning("off", "MATLAB:polyshape:repairedBySimplify");
    cleanup = onCleanup(@() warning(warningState));
    shape = polyshape(xData, yData, "Simplify", true, ...
        "KeepCollinearPoints", false);
end
