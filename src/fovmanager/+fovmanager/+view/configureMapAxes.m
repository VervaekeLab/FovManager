function configureMapAxes(hAxes, atlas)
%fovmanager.view.configureMapAxes Set up axes for an atlas' map frame
%
%   configureMapAxes(hAxes, atlas) configures hAxes for the
%   bregma-relative millimeter frame of atlas: axis limits and ticks from
%   the atlas, equal data aspect ratio, and the grid used to read
%   coordinates off the map.
%
%   The unzoomed limits are also stored as the XLimOrig and YLimOrig axes
%   appdata. fovmanager.utility.atlas.showBrainMapLabels reads them to
%   place the region labels in the frame of the whole map, whatever the
%   axes limits are when it runs.

    arguments
        hAxes (1,1) matlab.graphics.axis.Axes
        atlas (1,1) fovmanager.atlas.Atlas
    end

    limits = atlas.getAxisLimits();
    xLim = limits(1:2);
    yLim = limits(3:4);

    setappdata(hAxes, 'XLimOrig', xLim)
    setappdata(hAxes, 'YLimOrig', yLim)

    hAxes.XLim = xLim;
    hAxes.YLim = yLim;
    hAxes.XTick = ceil(xLim(1)):floor(xLim(2));
    hAxes.YTick = ceil(yLim(1)):floor(yLim(2));
    hAxes.DataAspectRatio = [1 1 1];
    hAxes.DataAspectRatioMode = 'manual';

    hAxes.GridLineStyle = '-';
    hAxes.MinorGridLineStyle = '-';
    hAxes.XGrid = 'on';
    hAxes.YGrid = 'on';
    hAxes.XMinorTick = 'on';
    hAxes.YMinorTick = 'on';
    hAxes.Box = 'on';
end
