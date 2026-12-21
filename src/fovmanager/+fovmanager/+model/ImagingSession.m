classdef ImagingSession < fovmanager.model.Record
%ImagingSession - A recording session of a field of view
%   session = fovmanager.model.ImagingSession(sessionId, fovId, Name=Value)
%   creates a session of the field of view. The SessionId is the
%   identifier given at acquisition. One acquisition can image several
%   fields of view, so a SessionId can have a session record in each; the
%   pair of SessionId and FovId is unique within an inventory.
%
%   See also fovmanager.Inventory, fovmanager.model.FieldOfView

    properties (SetAccess = {?fovmanager.Inventory})
        SessionId (1,1) string = ""  % Identifier given at acquisition
        FovId (1,1) string = ""      % Identifier of the field of view
    end

    properties (SetObservable)
        DepthUm (1,1) double = NaN   % Imaging depth below the surface, in um
        RoiCount (1,1) double = NaN  % Number of regions of interest
        Image = []                   % Image of the field of view in this session
    end

    methods
        function obj = ImagingSession(sessionId, fovId, propertyValues)
            arguments
                sessionId (1,1) string {mustBeNonzeroLengthText}
                fovId (1,1) string {mustBeNonzeroLengthText}
                propertyValues.?fovmanager.model.ImagingSession
            end

            obj.SessionId = sessionId;
            obj.FovId = fovId;
            for name = reshape(string(fieldnames(propertyValues)), 1, [])
                obj.(name) = propertyValues.(name);
            end
        end

        function id = getId(obj)
            id = obj.SessionId;
        end

        function parentId = getParentId(obj)
            parentId = obj.FovId;
        end
    end
end
