function [hFigure, hAxes] = showMap(hAxes, options)
%showMap - Show the dorsal surface map of an atlas
%   [hFigure, hAxes] = fovmanager.view.showMap() opens a figure with the
%   map of the atlas that the Atlas preference selects.
%
%   [hFigure, hAxes] = fovmanager.view.showMap(hAxes) draws the map in
%   hAxes, and returns its figure.
%
%   Name-value arguments:
%       Atlas           - Name of the atlas, as fovmanager.atlas.Atlas.fromName
%                         accepts it, or a fovmanager.atlas.Atlas. The
%                         default is the atlas of the Atlas preference.
%       Grayscale       - Show the regions in gray. Default false.
%       ShowLabels      - Label the regions. Default false.
%       LabelHemisphere - Hemisphere whose regions are labeled: "right"
%                         (default), "left" or "both".
%
%   See also fovmanager.view.plotAtlasMap, fovmanager.view.plotWindow,
%            fovmanager.view.plotFovs

    arguments
        hAxes matlab.graphics.axis.Axes {mustBeScalarOrEmpty} = matlab.graphics.axis.Axes.empty
        options.Atlas = fovmanager.atlas.Atlas.current()
        options.Grayscale (1,1) logical = false
        options.ShowLabels (1,1) logical = false
        options.LabelHemisphere (1,1) string {mustBeMember(options.LabelHemisphere, ...
            ["left", "right", "both"])} = "right"
    end

    atlas = options.Atlas;
    if ~isa(atlas, 'fovmanager.atlas.Atlas')
        atlas = fovmanager.atlas.Atlas.fromName(atlas);
    end

    if isempty(hAxes)
        hFigure = figure('Color', 'w');
        hAxes = axes(hFigure);
    else
        hFigure = ancestor(hAxes, 'figure');
    end

    hRegions = fovmanager.view.plotAtlasMap(hAxes, atlas);

    % The labels are placed within the limits of the whole map, which are
    % kept as the original limits so that zooming does not move them.
    limits = atlas.getAxisLimits();
    axis(hAxes, 'equal')
    hAxes.XLim = limits(1:2);
    hAxes.YLim = limits(3:4);
    setappdata(hAxes, 'XLimOrig', limits(1:2))
    setappdata(hAxes, 'YLimOrig', limits(3:4))
    hAxes.GridAlpha = 0.15;
    hAxes.Layer = 'top';

    if options.Grayscale
        for i = 1:numel(hRegions)
            grayColor = repmat(mean(hRegions(i).FaceColor), 1, 3) * 1.2;
            hRegions(i).FaceColor = min(max(grayColor, 0), 1);
        end
    end

    if options.ShowLabels
        fovmanager.utility.atlas.showBrainMapLabels(hAxes, char(options.LabelHemisphere));
    end

    if ~nargout
        clear hFigure hAxes
    end
end
