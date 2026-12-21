classdef FieldOfView < fovmanager.model.Record
%FieldOfView - An imaged field of view inside a cranial window
%   fov = fovmanager.model.FieldOfView(windowId, Name=Value) creates a
%   field of view in the window. Coordinates are in millimeters on the
%   map. Outline holds the vertices before rotation; on the map the
%   outline and the image are rotated about Center as Orientation says.
%   FovId is generated when the field of view is added to an inventory,
%   unless it is given with FovId=id.
%
%   The image shown for a field of view is Image if it is set, and
%   otherwise the image of the session DisplayedSessionId names, so that
%   a session's image is stored once. fovmanager.Inventory.getFovImage
%   returns it.
%
%   See also fovmanager.Inventory, fovmanager.model.ImagingSession

    properties (SetAccess = {?fovmanager.Inventory})
        FovId (1,1) string = ""     % Identifier of the field of view
        WindowId (1,1) string = ""  % Identifier of the window
    end

    properties (SetObservable)
        Shape (1,1) string = "square"           % "square" or "circle"
        Center (1,2) double = [0, 0]            % Center on the map, in mm
        Outline (:,2) double = zeros(0, 2)      % Outline vertices before rotation, in mm
        Orientation (1,1) fovmanager.model.Orientation = fovmanager.model.Orientation()
        DepthUm (1,1) double = NaN              % Imaging depth below the surface, in um
        DisplayedSessionId (1,1) string = ""    % Session whose image is shown
        Image = []                              % Image that comes from no session
    end

    methods
        function obj = FieldOfView(windowId, propertyValues, idOptions)
            arguments
                windowId (1,1) string {mustBeNonzeroLengthText}
                propertyValues.?fovmanager.model.FieldOfView
                idOptions.FovId (1,1) string = ""
            end

            obj.WindowId = windowId;
            obj.FovId = idOptions.FovId;
            for name = reshape(string(fieldnames(propertyValues)), 1, [])
                obj.(name) = propertyValues.(name);
            end
        end

        function outline = getMapOutline(obj)
        %getMapOutline - The outline of the field of view as drawn on the map
        %   outline = getMapOutline(fov) returns Outline rotated clockwise
        %   about Center by Orientation.RotationAngle, in mm on the map.

            [theta, rho] = cart2pol(obj.Outline(:, 1) - obj.Center(1), obj.Outline(:, 2) - obj.Center(2));
            [x, y] = pol2cart(theta - deg2rad(obj.Orientation.RotationAngle), rho);
            outline = [x, y] + obj.Center;
        end

        function mapCoordinates = getRoiMapCoordinates(obj, roiCenters, imageSize)
        %getRoiMapCoordinates - Map coordinates of ROIs in the image of the field of view
        %   mapCoordinates = getRoiMapCoordinates(fov, roiCenters, imageSize)
        %   returns the positions on the map, in mm, of ROIs whose centers
        %   are roiCenters, an N-by-2 array of pixel coordinates [x, y] in
        %   an image of imageSize [rows, columns]. The image is scaled to
        %   the extent of Outline, mirrored and rotated as Orientation
        %   says, and centered on Center.

            arguments
                obj (1,1) fovmanager.model.FieldOfView
                roiCenters (:,2) double
                imageSize (1,2) double {mustBePositive}
            end

            % Pixel positions relative to the image center, as a fraction
            % of the image, scaled to the size of the field of view.
            relativeCenters = roiCenters ./ fliplr(imageSize) - 0.5;
            fovSize = max(obj.Outline, [], 1) - min(obj.Outline, [], 1);
            coordinates = relativeCenters .* fovSize;

            if obj.Orientation.FlipHorizontal
                coordinates(:, 1) = -coordinates(:, 1);
            end
            if obj.Orientation.FlipVertical
                coordinates(:, 2) = -coordinates(:, 2);
            end

            if obj.Orientation.RotationAngle ~= 0
                [theta, rho] = cart2pol(coordinates(:, 1), coordinates(:, 2));
                [x, y] = pol2cart(theta - deg2rad(obj.Orientation.RotationAngle), rho);
                coordinates = [x, y];
            end

            mapCoordinates = coordinates + obj.Center;
        end

        function id = getId(obj)
            id = obj.FovId;
        end

        function parentId = getParentId(obj)
            parentId = obj.WindowId;
        end
    end
end
