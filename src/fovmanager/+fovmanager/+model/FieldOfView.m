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

        function id = getId(obj)
            id = obj.FovId;
        end

        function parentId = getParentId(obj)
            parentId = obj.WindowId;
        end
    end
end
