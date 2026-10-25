function dorsalMap = buildDorsalMap(atlasFolder, options)
%BUILDDORSALMAP Project a downloaded BrainGlobe atlas to a dorsal surface map
%
%   dorsalMap = fovmanager.brainglobe.buildDorsalMap(atlasFolder) reads the
%   unpacked BrainGlobe atlas in atlasFolder and returns its dorsal surface
%   as seen from above: for each anteroposterior and mediolateral position,
%   the structure of the most dorsal voxel inside the brain. The result is
%   a struct with the fields
%
%       mapRegions  - Struct array with the fields Shape (polyshape in mm),
%                     FaceColor (RGB in [0 1]) and Tag (structure acronym).
%       mapBoundary - Outline of the whole surface, with an empty Tag.
%       axisLimits  - [xMin xMax yMin yMax] in mm around the surface.
%       sourceInfo  - Atlas name, version, citation, resolution, bregma
%                     and how the map was built.
%
%   Map coordinates are millimetres relative to bregma, x mediolateral and
%   y anteroposterior (anterior positive), when bregma is known for the
%   atlas (fovmanager.brainglobe.getBregmaAnchor). Otherwise they are
%   relative to the centre of the atlas volume, and sourceInfo.bregmaIsKnown
%   is false.
%
%   Name-value arguments:
%       TargetResolutionUm - Read the volume with a stride so that a voxel
%                            is at least this large, to bound the memory
%                            used for fine atlases. Default 25.
%
%   A layer is merged into the structure it belongs to, so that the map
%   shows areas rather than layers. A layer is recognised by its acronym:
%   the acronym of its parent followed by a layer suffix, a number such as
%   "1", "2/3" or "6a", or one of the cerebellar layers "mo", "pu" and
%   "gr". "VISp1" is merged into "VISp", while "VISp" stays apart from its
%   parent "VIS".
%
%   Only atlases in BrainGlobe's "asr" orientation are supported.
%
%   See also fovmanager.brainglobe.buildDepthVolume,
%            fovmanager.brainglobe.prepareAtlas

    arguments
        atlasFolder (1,1) string {mustBeFolder}
        options.TargetResolutionUm (1,1) double {mustBePositive} = 25
    end

    [volume, frame] = readAtlasVolume(atlasFolder, options.TargetResolutionUm);
    structures = fovmanager.brainglobe.readStructureTable(atlasFolder);
    colorMap = readStructureColors(fullfile(atlasFolder, "structures.json"));

    surfaceIds = projectDorsalSurface(volume, structures);

    [mapRegions, mapBoundary] = buildRegionPolyshapes(surfaceIds, structures, ...
        colorMap, frame.bregmaVoxel, frame.resolutionMm);

    dorsalMap = struct( ...
        "mapRegions", mapRegions, ...
        "mapBoundary", mapBoundary, ...
        "axisLimits", computeAxisLimits(mapBoundary.Shape), ...
        "sourceInfo", frame.sourceInfo);
end

function [volume, frame] = readAtlasVolume(atlasFolder, targetResolutionUm)
% readAtlasVolume - The annotation volume read with a stride, and its frame
    metadata = jsondecode(fileread(fullfile(atlasFolder, "metadata.json")));
    if ~strcmpi(metadata.orientation, "asr")
        error("fovmanager:brainglobe:UnsupportedOrientation", ...
            "The atlas in ""%s"" is in ""%s"" orientation. Only ""asr"" atlases " + ...
            "can be shown as a dorsal map.", atlasFolder, metadata.orientation)
    end

    resolutionUm = metadata.resolution(1);
    step = max(1, floor(targetResolutionUm / resolutionUm));
    volume = tiffreadVolume(fullfile(atlasFolder, "annotation.tiff"), ...
        "PixelRegion", {[1, step, inf], [1, step, inf], [1, step, inf]});

    % The volume is (DV x ML x AP); metadata.shape is [AP, DV, ML].
    shapeUm = reshape(metadata.shape, 1, 3) * resolutionUm;
    atlasName = string(metadata.name) + "_" + num2str(resolutionUm) + "um";
    [bregmaUm, bregmaSource] = fovmanager.brainglobe.getBregmaAnchor(atlasName);
    bregmaIsKnown = ~isempty(bregmaUm);
    if ~bregmaIsKnown
        bregmaUm = [shapeUm(1) / 2, 0, shapeUm(3) / 2];
        bregmaSource = "Centre of the atlas volume; bregma is not known for this atlas";
    end

    resolutionMm = resolutionUm * step / 1000;
    frame.resolutionMm = resolutionMm;
    frame.bregmaVoxel = bregmaUm / 1000 / resolutionMm;
    frame.sourceInfo = struct( ...
        "atlas", char(atlasName), ...
        "source", "BrainGlobe atlas API", ...
        "citation", string(metadata.citation), ...
        "version", string(metadata.version), ...
        "resolutionMm", resolutionMm, ...
        "volumeShape", [size(volume, 3), size(volume, 1), size(volume, 2)], ...
        "bregmaUm", bregmaUm, ...
        "bregmaIsKnown", bregmaIsKnown, ...
        "bregmaSource", bregmaSource, ...
        "bregmaVoxel0Based", struct("AP", frame.bregmaVoxel(1), ...
            "DV", frame.bregmaVoxel(2), "ML", frame.bregmaVoxel(3)), ...
        "orientation", "asr", ...
        "note", "Dorsal surface: the most dorsal in-brain voxel per (AP, ML) column.");
end

function surfaceIds = projectDorsalSurface(volume, structures)
% projectDorsalSurface - The structure seen from above, as an (AP x ML) image
    [isInBrain, firstDvIndex] = max(volume ~= 0, [], 1);
    [numDv, numMl, numAp] = size(volume);
    [mlGrid, apGrid] = ndgrid(1:numMl, 1:numAp);
    linearIndex = sub2ind([numDv, numMl, numAp], ...
        reshape(firstDvIndex, [], 1), mlGrid(:), apGrid(:));
    surfaceIds = reshape(double(volume(linearIndex)), numMl, numAp);
    surfaceIds(~squeeze(isInBrain)) = 0;

    % Merge each layer into its parent. Repeat, since a layer may be split
    % further.
    id2parent = containers.Map(num2cell(structures.id), num2cell(structures.parent_structure_id));
    id2acronym = containers.Map(num2cell(structures.id), cellstr(structures.acronym));
    hasChanged = true;
    while hasChanged
        hasChanged = false;
        for leafId = reshape(unique(surfaceIds(surfaceIds > 0)), 1, [])
            if ~isKey(id2parent, leafId) || isnan(id2parent(leafId)) || ~isKey(id2acronym, id2parent(leafId))
                continue
            end
            parentId = id2parent(leafId);
            if isLayerOf(string(id2acronym(leafId)), string(id2acronym(parentId)))
                surfaceIds(surfaceIds == leafId) = parentId;
                hasChanged = true;
            end
        end
    end

    % As an image: rows are AP (anterior first), columns are ML.
    surfaceIds = surfaceIds';
end

function tf = isLayerOf(acronym, parentAcronym)
% isLayerOf - Whether an acronym names a layer of the structure of another
    tf = false;
    if strlength(acronym) <= strlength(parentAcronym) || ~startsWith(acronym, parentAcronym)
        return
    end
    suffix = extractAfter(acronym, strlength(parentAcronym));
    tf = ~isempty(regexp(suffix, "^(\d[\w/]*|mo|pu|gr)$", "once"));
end

function [mapRegions, mapBoundary] = buildRegionPolyshapes(surfaceIds, structures, ...
        colorMap, bregmaVoxel, resolutionMm)
% buildRegionPolyshapes - The labelled surface as polyshapes in bregma-relative mm
    % Pixel (row = AP, column = ML) to mm; anterior is positive y.
    pixelToMm = @(row, column) deal( ...
        ((column - 1) - bregmaVoxel(3)) * resolutionMm, ...
        (bregmaVoxel(1) - (row - 1)) * resolutionMm);

    id2acronym = containers.Map(num2cell(structures.id), cellstr(structures.acronym));

    % Voxels annotated with the root structure, or with an id the structure
    % table does not list, are in the brain but in no named structure, so
    % they belong to the outline and to no region.
    rootIds = structures.id(isnan(structures.parent_structure_id));
    namedIds = setdiff(structures.id, rootIds);
    areaIds = reshape(intersect(unique(surfaceIds(surfaceIds > 0)), namedIds), 1, []);
    mapRegions = struct("Shape", cell(1, 0), "FaceColor", cell(1, 0), "Tag", cell(1, 0));
    for i = 1:numel(areaIds)
        areaId = areaIds(i);
        color = [0.7, 0.7, 0.7];
        if isKey(colorMap, areaId)
            color = colorMap(areaId);
        end
        mapRegions(i) = struct("Shape", maskToPolyshape(surfaceIds == areaId, pixelToMm, 0.002), ...
            "FaceColor", color, "Tag", id2acronym(areaId));
    end

    mapBoundary = struct("Shape", maskToPolyshape(surfaceIds > 0, pixelToMm, 0.004), ...
        "FaceColor", [1, 1, 1] * 0.2, "Tag", '');
end

function colorMap = readStructureColors(jsonPath)
% readStructureColors - Map from structure id to an RGB color in [0 1]
    entries = jsondecode(fileread(jsonPath));
    if isstruct(entries)
        entries = num2cell(entries);
    end
    ids = cellfun(@(entry) double(entry.id), entries);
    colors = cellfun(@(entry) reshape(double(entry.rgb_triplet), 1, 3) / 255, ...
        entries, "UniformOutput", false);
    colorMap = containers.Map(num2cell(ids), reshape(colors, 1, []));
end

function shape = maskToPolyshape(mask, pixelToMm, reduceTolerance)
% maskToPolyshape - The outer boundaries of a binary mask as one polyshape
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

    % Small specks of a region give boundaries the polyshape repairs or
    % drops, which is the intended simplification.
    warningState = [warning("off", "MATLAB:polyshape:repairedBySimplify"), ...
        warning("off", "MATLAB:polyshape:boundary3Points")];
    cleanup = onCleanup(@() warning(warningState));
    shape = polyshape(xData, yData, "Simplify", true, "KeepCollinearPoints", false);
end

function axisLimits = computeAxisLimits(boundaryShape)
% computeAxisLimits - Whole-millimetre limits around a shape, with a margin
    [xLimits, yLimits] = boundingbox(boundaryShape);
    margin = 0.5;
    axisLimits = [floor(xLimits(1) - margin), ceil(xLimits(2) + margin), ...
        floor(yLimits(1) - margin), ceil(yLimits(2) + margin)];
end
