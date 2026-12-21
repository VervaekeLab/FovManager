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
%   y anteroposterior (anterior positive), when bregma is given or known
%   for the atlas (fovmanager.brainglobe.getBregmaAnchor). Otherwise they
%   are relative to the centre of the atlas volume, and
%   sourceInfo.bregmaIsKnown is false.
%
%   Name-value arguments:
%       RootId             - Project only the structures below the one
%                            with this id, e.g. the cortex (Allen
%                            Isocortex = 315). By default the whole brain.
%       LayerMerge         - How structures are merged into their parent:
%                            "layers" (default) merges a layer, whose
%                            acronym is its parent's followed by a layer
%                            suffix such as "1", "2/3", "6a", "mo", "pu" or
%                            "gr", so "VISp1" joins "VISp" while "VISp"
%                            stays apart from "VIS". "parentInRoot" merges
%                            each structure into its parent when the parent
%                            is below RootId too. "none" merges nothing.
%       BregmaUm           - Bregma as [AP, DV, ML] in micrometres from the
%                            first voxel (see fovmanager.brainglobe.getAtlasFrame).
%       AxisLimits         - [xMin xMax yMin yMax] in mm. By default whole
%                            millimetres around the surface.
%       TargetResolutionUm - Read the volume with a stride so that a voxel
%                            is at least this large, to bound the memory
%                            used for fine atlases. Default 25; 0 reads
%                            every voxel.
%
%   Only atlases in BrainGlobe's "asr" orientation are supported.
%
%   See also fovmanager.brainglobe.getAtlasFrame,
%            fovmanager.brainglobe.buildDepthVolume,
%            fovmanager.brainglobe.prepareAtlas

    arguments
        atlasFolder (1,1) string {mustBeFolder}
        options.RootId (1,1) double = NaN
        options.LayerMerge (1,1) string {mustBeMember(options.LayerMerge, ...
            ["layers", "parentInRoot", "none"])} = "layers"
        options.BregmaUm (1,3) double = NaN(1, 3)
        options.AxisLimits double {mustBeVector(options.AxisLimits, "allow-all-empties")} = []
        options.TargetResolutionUm (1,1) double {mustBeNonnegative} = 25
    end

    frame = fovmanager.brainglobe.getAtlasFrame(atlasFolder, ...
        BregmaUm=options.BregmaUm, TargetResolutionUm=options.TargetResolutionUm);
    step = frame.step;
    volume = tiffreadVolume(fullfile(atlasFolder, "annotation.tiff"), ...
        "PixelRegion", {[1, step, inf], [1, step, inf], [1, step, inf]});

    structures = fovmanager.brainglobe.readStructureTable(atlasFolder);
    colorMap = readStructureColors(fullfile(atlasFolder, "structures.json"));

    rootIds = structures.id(isnan(structures.parent_structure_id));
    if isnan(options.RootId) || ismember(options.RootId, rootIds)
        projectedIds = [];
    else
        projectedIds = structures.id(contains(structures.structure_id_path, ...
            "/" + options.RootId + "/"));
    end

    surfaceIds = projectDorsalSurface(volume, projectedIds);
    surfaceIds = mergeStructures(surfaceIds, structures, options.LayerMerge, projectedIds);

    [mapRegions, mapBoundary] = buildRegionPolyshapes(surfaceIds, structures, ...
        colorMap, frame.bregmaVoxel, frame.resolutionMm);

    axisLimits = options.AxisLimits;
    if isempty(axisLimits)
        axisLimits = computeAxisLimits(mapBoundary.Shape);
    end

    sourceInfo = frame.sourceInfo;
    sourceInfo.rootId = options.RootId;
    sourceInfo.layerMerge = options.LayerMerge;
    sourceInfo.note = "Dorsal surface: the most dorsal projected voxel per (AP, ML) column.";

    dorsalMap = struct("mapRegions", mapRegions, "mapBoundary", mapBoundary, ...
        "axisLimits", axisLimits, "sourceInfo", sourceInfo);
end

function surfaceIds = projectDorsalSurface(volume, projectedIds)
% projectDorsalSurface - The structure seen from above, as an (ML x AP) array
%   With projectedIds empty, every voxel inside the brain is projected.
    if isempty(projectedIds)
        isProjected = volume ~= 0;
    else
        isProjected = ismember(volume, projectedIds);
    end

    % The volume is (DV x ML x AP), so the dorsal surface is the first hit
    % along the first dimension.
    [hasSurface, firstDvIndex] = max(isProjected, [], 1);
    [numDv, numMl, numAp] = size(volume);
    [mlGrid, apGrid] = ndgrid(1:numMl, 1:numAp);
    linearIndex = sub2ind([numDv, numMl, numAp], ...
        reshape(firstDvIndex, [], 1), mlGrid(:), apGrid(:));
    surfaceIds = reshape(double(volume(linearIndex)), numMl, numAp);
    surfaceIds(~squeeze(hasSurface)) = 0;
end

function surfaceIds = mergeStructures(surfaceIds, structures, layerMerge, projectedIds)
% mergeStructures - Merge surface structures into their parents, as an (AP x ML) image
    id2parent = containers.Map(num2cell(structures.id), num2cell(structures.parent_structure_id));
    id2acronym = containers.Map(num2cell(structures.id), cellstr(structures.acronym));

    switch layerMerge
        case "layers"
            % Repeat, since a layer may be split further.
            hasChanged = true;
            while hasChanged
                hasChanged = false;
                for leafId = reshape(unique(surfaceIds(surfaceIds > 0)), 1, [])
                    parentId = getParentId(leafId, id2parent, id2acronym);
                    if ~isnan(parentId) && isLayerOf(string(id2acronym(leafId)), ...
                            string(id2acronym(parentId)))
                        surfaceIds(surfaceIds == leafId) = parentId;
                        hasChanged = true;
                    end
                end
            end

        case "parentInRoot"
            % One step up, so that a layer joins its area and the area does
            % not join the larger region above it.
            merged = surfaceIds;
            for leafId = reshape(unique(surfaceIds(surfaceIds > 0)), 1, [])
                parentId = getParentId(leafId, id2parent, id2acronym);
                if ~isnan(parentId) && ismember(parentId, projectedIds)
                    merged(surfaceIds == leafId) = parentId;
                end
            end
            surfaceIds = merged;

        case "none"
            % The surface keeps the structures annotated in the volume.
    end

    % As an image: rows are AP (anterior first), columns are ML.
    surfaceIds = surfaceIds';
end

function parentId = getParentId(id, id2parent, id2acronym)
% getParentId - The id of a structure's parent, or NaN if it has none listed
    parentId = NaN;
    if isKey(id2parent, id) && ~isnan(id2parent(id)) && isKey(id2acronym, id2parent(id))
        parentId = id2parent(id);
    end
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
    colors = cellfun(@(entry) reshape(double(entry.rgb_triplet), 1, 3), ...
        entries, "UniformOutput", false);
    colors = vertcat(colors{:});

    % Colors are 0-255 in the archive's atlases; keep any already in [0 1].
    if max(colors(:)) > 1
        colors = colors / 255;
    end
    colorMap = containers.Map(num2cell(ids), num2cell(colors, 2)');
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
