classdef CranialWindow < fovmanager.model.Record
%CranialWindow - A cranial window of a subject, placed on the map
%   window = fovmanager.model.CranialWindow(subjectId, Name=Value) creates
%   a window of the subject. Coordinates are in millimeters in the
%   bregma-relative frame of the map, x mediolateral and y
%   anteroposterior. Outline holds the vertices before rotation; on the
%   map the outline and the image are rotated about Center as Orientation
%   says. WindowId is generated when the window is added to an inventory,
%   unless it is given with WindowId=id.
%
%   See also fovmanager.Inventory, fovmanager.model.FieldOfView

    properties (SetAccess = {?fovmanager.Inventory})
        WindowId (1,1) string = ""   % Identifier of the window
        SubjectId (1,1) string = ""  % Identifier of the subject
    end

    properties (SetObservable)
        Shape (1,1) string = ""                 % Kind of window, e.g. "Round 2.5mm"
        Center (1,2) double = [0, 0]            % Center on the map, in mm
        Outline (:,2) double = zeros(0, 2)      % Outline vertices before rotation, in mm
        Orientation (1,1) fovmanager.model.Orientation = fovmanager.model.Orientation()
        SurfaceImage = []                       % Image of the brain surface in the window
        SurfaceImageMask = []                   % Pixels of SurfaceImage inside the window
    end

    methods
        function obj = CranialWindow(subjectId, propertyValues, idOptions)
            arguments
                subjectId (1,1) string {mustBeNonzeroLengthText}
                propertyValues.?fovmanager.model.CranialWindow
                idOptions.WindowId (1,1) string = ""
            end

            obj.SubjectId = subjectId;
            obj.WindowId = idOptions.WindowId;
            for name = reshape(string(fieldnames(propertyValues)), 1, [])
                obj.(name) = propertyValues.(name);
            end
        end

        function id = getId(obj)
            id = obj.WindowId;
        end

        function parentId = getParentId(obj)
            parentId = obj.SubjectId;
        end
    end
end
