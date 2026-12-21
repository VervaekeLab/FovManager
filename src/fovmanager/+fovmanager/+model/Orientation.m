classdef Orientation
%Orientation - How a map object and its image are mirrored and rotated
%   orientation = fovmanager.model.Orientation(Name=Value) creates an
%   orientation. The image is mirrored first and then rotated clockwise
%   on the map by RotationAngle degrees.

    properties
        FlipHorizontal (1,1) logical = false  % Mirror the image left-right
        FlipVertical (1,1) logical = false    % Mirror the image up-down
        RotationAngle (1,1) double {mustBeFinite} = 0  % Clockwise rotation on the map, in degrees
    end

    methods
        function obj = Orientation(propertyValues)
            arguments
                propertyValues.?fovmanager.model.Orientation
            end

            for name = reshape(string(fieldnames(propertyValues)), 1, [])
                obj.(name) = propertyValues.(name);
            end
        end
    end
end
