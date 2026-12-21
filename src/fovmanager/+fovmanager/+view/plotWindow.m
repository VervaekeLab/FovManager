function hWindow = plotWindow(hAxes, window, options)
%plotWindow - Draw a cranial window on a map
%   hWindow = fovmanager.view.plotWindow(hAxes, window) draws the outline
%   of window, a fovmanager.model.CranialWindow, in hAxes, as it is placed
%   on the map, and returns its fovmanager.mapobject.CranialWindow.
%
%   hWindow = fovmanager.view.plotWindow(..., ShowImage=true) also draws
%   the image of the brain surface in the window.
%
%   Example:
%       inventory = fovmanager.Inventory.loadDefault();
%       [~, ~, windows] = inventory.findSession("m1234-20240131-01");
%       [~, hAxes] = fovmanager.view.showMap();
%       fovmanager.view.plotWindow(hAxes, windows(1), ShowImage=true);
%
%   See also fovmanager.view.showMap, fovmanager.view.plotFovs

    arguments
        hAxes (1,1) matlab.graphics.axis.Axes
        window (1,1) fovmanager.model.CranialWindow
        options.ShowImage (1,1) logical = false
    end

    hold(hAxes, 'on')
    hWindow = fovmanager.mapobject.CranialWindow(hAxes, window);
    hWindow.setWindowAlpha(0)

    if options.ShowImage && ~isempty(window.SurfaceImage)
        hWindow.showImage()
    end

    hOutline = findobj(hWindow.guiHandle, 'Type', 'patch');
    hOutline.LineWidth = 1;
end
