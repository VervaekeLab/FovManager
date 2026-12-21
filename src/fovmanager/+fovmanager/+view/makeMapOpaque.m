function hBackground = makeMapOpaque(hAxes, windowOutlines)
%makeMapOpaque - Cover the map outside cranial windows with a white layer
%   hBackground = fovmanager.view.makeMapOpaque(hAxes, windowOutlines)
%   draws a semi-transparent white polygon over the whole axes except
%   inside the windows, so that the map shows through the windows only.
%   windowOutlines is a cell array of N-by-2 arrays with the vertices of
%   each window as drawn on the map. It returns the polygon.
%
%   See also fovmanager.view.plotWindow

    arguments
        hAxes (1,1) matlab.graphics.axis.Axes
        windowOutlines cell
    end

    originalXLim = hAxes.XLim;
    originalYLim = hAxes.YLim;

    % The layer extends past the axes limits, so that its edge is not
    % seen when the map is panned a little.
    coveredXLim = originalXLim + uim.utility.range(originalXLim) .* [-0.1, 0.1];
    coveredYLim = originalYLim + uim.utility.range(originalYLim) .* [-0.1, 0.1];
    layerShape = polyshape(coveredXLim([1, 1, 2, 2]), coveredYLim([2, 1, 1, 2]));

    % polyshape repairs window outlines that are not simple polygons,
    % which is fine here, so its warning about the repair is turned off.
    warningState = warning('off', 'MATLAB:polyshape:repairedBySimplify');
    cleanup = onCleanup(@() warning(warningState));

    for i = 1:numel(windowOutlines)
        windowShape = polyshape(windowOutlines{i}(:, 1), windowOutlines{i}(:, 2));
        layerShape = subtract(layerShape, windowShape);
    end

    hBackground = plot(hAxes, layerShape, 'FaceColor', 'w', 'FaceAlpha', 0.4, 'EdgeColor', 'none');

    hAxes.XLim = originalXLim + uim.utility.range(originalXLim) .* [-0.01, 0.01];
    hAxes.YLim = originalYLim + uim.utility.range(originalYLim) .* [-0.01, 0.01];
end
