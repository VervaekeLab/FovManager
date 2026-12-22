function regions = getFovRegions(fov, atlas)
%getFovRegions - The atlas regions a field of view overlaps
%   regions = fovmanager.atlas.getFovRegions(fov, atlas) returns a table
%   with a row for each region of the atlas' dorsal surface map that the
%   field of view overlaps: Region, the region name, and Overlap, the
%   fraction of the field of view's area inside the region. Rows are
%   sorted by Overlap, largest first. The field of view is taken as drawn
%   on the map, its outline rotated as its orientation says.
%
%   An atlas can draw one region as several shapes with the same name, such
%   as one per hemisphere in the Paxinos map. Their overlaps are added up,
%   so each name is listed once.
%
%   regions = fovmanager.atlas.getFovRegions(fov) uses the atlas selected
%   with the Atlas preference.
%
%   Example:
%       regions = fovmanager.atlas.getFovRegions(fov);
%       mainRegions = regions.Region(regions.Overlap > 0.1);
%
%   See also fovmanager.atlas.Atlas, fovmanager.model.FieldOfView

    arguments
        fov (1,1) fovmanager.model.FieldOfView
        atlas (1,1) fovmanager.atlas.Atlas = fovmanager.atlas.Atlas.current()
    end

    regions = table(strings(0, 1), zeros(0, 1), 'VariableNames', ["Region", "Overlap"]);

    outline = fov.getMapOutline();
    if size(outline, 1) < 3
        return
    end
    fovShape = polyshape(outline, "Simplify", true);
    fovArea = area(fovShape);
    if fovArea == 0
        return
    end

    % A region with an empty tag is the map boundary, not a cortical area.
    mapRegions = atlas.getDorsalRegions();
    mapRegions = mapRegions(~cellfun(@isempty, {mapRegions.Tag}));

    overlap = zeros(numel(mapRegions), 1);
    for i = 1:numel(mapRegions)
        overlap(i) = area(intersect(fovShape, mapRegions(i).Shape)) / fovArea;
    end

    [regionNames, ~, nameIndex] = unique(string({mapRegions.Tag})', "stable");
    overlap = accumarray(nameIndex, overlap);

    isOverlapping = overlap > 0;
    regions = table(regionNames(isOverlapping), overlap(isOverlapping), ...
        'VariableNames', ["Region", "Overlap"]);
    regions = sortrows(regions, "Overlap", "descend");
end
