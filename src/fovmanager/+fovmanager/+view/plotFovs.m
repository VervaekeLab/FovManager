function hFovs = plotFovs(hAxes, fovs, options)
%plotFovs - Draw fields of view on a map
%   hFovs = fovmanager.view.plotFovs(hAxes, fovs) draws the outline of
%   each of fovs, fovmanager.model.FieldOfView records, in hAxes as it is
%   placed on the map, rotated as its orientation says, and returns the
%   patches.
%
%   hFovs = fovmanager.view.plotFovs(..., Shape="circle") draws each FoV
%   as a circle of its mean width around its center instead.
%
%   See also fovmanager.view.showMap, fovmanager.view.plotWindow,
%            fovmanager.Inventory.findSession

    arguments
        hAxes (1,1) matlab.graphics.axis.Axes
        fovs fovmanager.model.FieldOfView
        options.Shape (1,1) string {mustBeMember(options.Shape, ["outline", "circle"])} = "outline"
    end

    hold(hAxes, 'on')

    hFovs = gobjects(numel(fovs), 1);
    for i = 1:numel(fovs)
        outline = fovs(i).getMapOutline();

        if options.Shape == "circle"
            radius = mean(max(fovs(i).Outline, [], 1) - min(fovs(i).Outline, [], 1)) / 2;
            theta = deg2rad(1:360)';
            outline = radius .* [cos(theta), sin(theta)] + fovs(i).Center;
        end

        hFovs(i) = patch(hAxes, outline(:, 1), outline(:, 2), ones(1, 3) * 0.5);
    end

    set(hFovs, 'FaceAlpha', 0.7, 'EdgeColor', ones(1, 3) * 0.3, 'LineWidth', 1)
end
