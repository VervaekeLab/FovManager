function buildAllenDorsalMap(options)
%buildAllenDorsalMap Build the Allen CCF dorsal cortical-surface map.
%
%   fovmanager.utility.atlas.buildAllenDorsalMap() downloads the BrainGlobe
%   allen_mouse_25um atlas, projects the isocortex to a dorsal (top-down)
%   surface parcellation, and writes the region polyshapes used by the
%   AllenCcfAtlas to
%   resources/brain_atlas/allen/dorsal_map_polyshapes.mat.
%
%   This is a developer tool: the resulting .mat is committed to the
%   repository, so it only needs to be re-run when the atlas source, the
%   bregma anchor, or the projection method changes.
%
%   fovmanager.utility.atlas.buildAllenDorsalMap(Name=Value) sets options:
%
%       CacheDir      : Folder for downloaded/extracted atlas data.
%                       Default: a temporary folder.
%       BregmaVoxel   : [AP, DV, ML] bregma location in 0-based 25 um CCF
%                       voxels. Default: [216, 0, 228] (AP 5400 um, ML
%                       midline 5700 um; Chon et al. 2019 / cortex-lab).
%       AxisLimits    : [xMin xMax yMin yMax] map frame in bregma-relative
%                       mm. Default: [-6 6 -6 5].
%
%   The bregma anchor only translates the whole map within the
%   bregma-relative frame; it does not affect the region shapes.

    arguments
        options.CacheDir (1,1) string = fullfile(tempdir, "fovmanager_allen_ccf")
        options.BregmaVoxel (1,3) double = [216, 0, 228]
        options.AxisLimits (1,4) double = [-6 6 -6 5]
    end

    resolutionMm = 0.025;
    atlasVersion = "1.2";

    cacheDir = options.CacheDir;
    if ~isfolder(cacheDir)
        mkdir(cacheDir)
    end

    % Download and extract the BrainGlobe atlas package if needed.
    atlasDir = downloadBrainGlobeAtlas(cacheDir, atlasVersion);

    % Download the Allen structure tree (hierarchy + colors).
    treePath = fullfile(cacheDir, "structure_tree_safe_2017.csv");
    if ~isfile(treePath)
        treeUrl = "https://raw.githubusercontent.com/cortex-lab/allenCCF/" + ...
            "master/structure_tree_safe_2017.csv";
        websave(treePath, treeUrl, weboptions("Timeout", 60));
    end
    tree = readtable(treePath, "Delimiter", ",", "TextType", "string");

    % Load the annotation volume, oriented (DV x ML x AP).
    annotationVolume = int32(tiffreadVolume(fullfile(atlasDir, "annotation.tiff")));

    % Project the isocortex to a dorsal surface parcellation.
    [areaId, id2acronym, id2color] = projectDorsalSurface(annotationVolume, tree);

    % Convert the labelled projection into region polyshapes (mm).
    [mapRegions, mapBoundary] = buildRegionPolyshapes( ...
        areaId, id2acronym, id2color, options.BregmaVoxel, resolutionMm);

    axisLimits = options.AxisLimits;
    sourceInfo = struct( ...
        "atlas", "allen_mouse_25um", ...
        "source", "BrainGlobe atlas API (Wang et al 2020 CCFv3)", ...
        "version", char(atlasVersion), ...
        "resolutionMm", resolutionMm, ...
        "bregmaVoxel0Based", struct("AP", options.BregmaVoxel(1), ...
            "DV", options.BregmaVoxel(2), "ML", options.BregmaVoxel(3)), ...
        "orientation", "asr", ...
        "note", ['Dorsal cortical-surface projection: most-dorsal isocortex ', ...
                 'voxel per (AP,ML) column, collapsed to area-level parent. ', ...
                 'Coordinates are bregma-relative mm.']);

    savePath = fullfile(fovmanager.localpath("brain_atlas"), "allen", ...
        "dorsal_map_polyshapes.mat");
    if ~isfolder(fileparts(savePath))
        mkdir(fileparts(savePath))
    end
    save(savePath, "mapRegions", "mapBoundary", "axisLimits", "sourceInfo")

    fprintf("Wrote %s (%d regions).\n", savePath, numel(mapRegions));
end

function atlasDir = downloadBrainGlobeAtlas(cacheDir, atlasVersion)
%downloadBrainGlobeAtlas Fetch and extract allen_mouse_25um from GIN.

    atlasName = "allen_mouse_25um_v" + atlasVersion;
    atlasDir = fullfile(cacheDir, atlasName);
    if isfolder(atlasDir) && isfile(fullfile(atlasDir, "annotation.tiff"))
        return
    end

    tarPath = fullfile(cacheDir, atlasName + ".tar.gz");
    if ~isfile(tarPath)
        url = "https://gin.g-node.org/BrainGlobe/atlases/raw/master/" + ...
            atlasName + ".tar.gz";
        websave(tarPath, url, weboptions("Timeout", 600));
    end

    unzipped = gunzip(tarPath, cacheDir);
    untar(unzipped{1}, cacheDir);

    if ~isfile(fullfile(atlasDir, "annotation.tiff"))
        error("fovmanager:atlas:AtlasExtractionFailed", ...
            "Expected annotation.tiff in %s after extraction.", atlasDir)
    end
end

function [areaId, id2acronym, id2color] = projectDorsalSurface(annotationVolume, tree)
%projectDorsalSurface Top-down cortical-surface labels collapsed to areas.
%
%   Returns areaId, an (AP x ML) matrix of area-level Allen structure ids,
%   with 0 where no isocortex is present at the surface.

    isocortexId = 315;

    id2parent = containers.Map(tree.id, tree.parent_structure_id);
    id2acronym = containers.Map(tree.id, tree.acronym);
    id2color = containers.Map(tree.id, tree.color_hex_triplet);

    isCortical = contains(tree.structure_id_path, "/" + isocortexId + "/");
    corticalIds = tree.id(isCortical);

    % Most-dorsal cortical voxel per (ML, AP) column. The volume is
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

    % Collapse each surface leaf (layer) to its area-level parent. Cortical
    % leaves are layers whose parent is the area (e.g. VISp1 -> VISp).
    uniqueLeaves = unique(surfaceLeafId(surfaceLeafId > 0));
    areaOfLeaf = zeros(size(surfaceLeafId));
    for i = 1:numel(uniqueLeaves)
        leafId = uniqueLeaves(i);
        parentId = id2parent(leafId);
        if isKey(id2acronym, parentId) && ismember(parentId, corticalIds)
            areaId = parentId;
        else
            areaId = leafId;
        end
        areaOfLeaf(surfaceLeafId == leafId) = areaId;
    end

    % Orient as an image: rows = AP (anterior first), cols = ML.
    areaId = permute(areaOfLeaf, [2 1]);
end

function [mapRegions, mapBoundary] = buildRegionPolyshapes( ...
        areaId, id2acronym, id2color, bregmaVoxel, resolutionMm)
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
        hexColor = char(id2color(uniqueAreas(i)));
        faceColor = [hex2dec(hexColor(1:2)), hex2dec(hexColor(3:4)), ...
            hex2dec(hexColor(5:6))] / 255;
        mapRegions(end+1) = struct("Shape", shape, "FaceColor", faceColor, ...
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
