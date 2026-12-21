function hRegions = plotAtlasMap(hAxes, atlas)
%plotAtlasMap - Draw the dorsal surface map of an atlas
%   hRegions = fovmanager.view.plotAtlasMap(hAxes, atlas) draws the
%   regions of atlas, a fovmanager.atlas.Atlas, as polygons in hAxes and
%   returns them. Each polygon is tagged with the acronym of its region,
%   and the boundary of the map has an empty tag. The polygons do not
%   take mouse clicks, so that objects drawn on the map do.
%
%   See also fovmanager.view.showMap, fovmanager.atlas.Atlas

    arguments
        hAxes (1,1) matlab.graphics.axis.Axes
        atlas (1,1) fovmanager.atlas.Atlas
    end

    mapRegions = atlas.getDorsalRegions();

    hold(hAxes, 'on')

    hRegions = plot(hAxes, cat(1, mapRegions.Shape));
    set(hRegions, 'PickableParts', 'none', 'HitTest', 'off')
    set(hRegions, 'FaceAlpha', 1, 'EdgeColor', atlas.getRegionEdgeColor(), 'LineWidth', 0.5)
    set(hRegions, {'FaceColor'}, {mapRegions.FaceColor}')
    set(hRegions, {'Tag'}, {mapRegions.Tag}')
end
