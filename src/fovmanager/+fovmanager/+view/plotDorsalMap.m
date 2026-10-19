function [hRegions, hBoundary] = plotDorsalMap(hAxes, atlas)
%fovmanager.view.plotDorsalMap Draw an atlas' dorsal surface map in axes
%
%   hRegions = plotDorsalMap(hAxes, atlas) plots the dorsal cortical
%   surface regions of atlas in hAxes and returns one polygon handle per
%   region, tagged with the region acronym.
%
%   [hRegions, hBoundary] = plotDorsalMap(hAxes, atlas) also returns the
%   handles of the regions that form the map boundary. A region with an
%   empty tag is the boundary rather than a cortical area, so it is
%   returned separately for callers that style or exclude it. hBoundary is
%   a subset of hRegions.
%
%   The regions do not take part in hit testing, so that mouse events
%   reach the axes and the map objects drawn on top of the map.
%
%   See also fovmanager.view.configureMapAxes, fovmanager.atlas.Atlas

    arguments
        hAxes (1,1) matlab.graphics.axis.Axes
        atlas (1,1) fovmanager.atlas.Atlas
    end

    mapRegions = atlas.getDorsalRegions();

    hold(hAxes, 'on')

    hRegions = plot(hAxes, cat(1, mapRegions.Shape));
    set(hRegions, 'PickableParts', 'none', 'HitTest', 'off')
    set(hRegions, 'FaceAlpha', 1, 'LineWidth', 0.5, ...
        'EdgeColor', atlas.getRegionEdgeColor())
    set(hRegions, {'FaceColor'}, {mapRegions.FaceColor}')
    set(hRegions, {'Tag'}, {mapRegions.Tag}')

    isBoundary = cellfun(@isempty, {mapRegions.Tag});
    hBoundary = hRegions(isBoundary);
end
