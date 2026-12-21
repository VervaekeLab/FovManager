classdef InjectionSite < fovmanager.model.Record
%InjectionSite - An injection into a subject, placed on the map
%   site = fovmanager.model.InjectionSite(subjectId, Name=Value) creates an
%   injection site of the subject. InjectionId is generated when the site
%   is added to an inventory, unless it is given with InjectionId=id.
%
%   See also fovmanager.Inventory

    properties (SetAccess = {?fovmanager.Inventory})
        InjectionId (1,1) string = ""  % Identifier of the injection
        SubjectId (1,1) string = ""    % Identifier of the subject
    end

    properties (SetObservable)
        Substance (1,1) string = ""      % What was injected, e.g. a virus
        Color = "c"                      % Color shown on the map
        Center (1,2) double = [0, 0]     % Center on the map, in mm
        VolumeNl (1,1) double = NaN      % Injected volume, in nl
        DepthUm (1,1) double = NaN       % Depth below the surface, in um
        SpreadUm (1,1) double = NaN      % Radius of the spread, in um
    end

    methods
        function obj = InjectionSite(subjectId, propertyValues, idOptions)
            arguments
                subjectId (1,1) string {mustBeNonzeroLengthText}
                propertyValues.?fovmanager.model.InjectionSite
                idOptions.InjectionId (1,1) string = ""
            end

            obj.SubjectId = subjectId;
            obj.InjectionId = idOptions.InjectionId;
            for name = reshape(string(fieldnames(propertyValues)), 1, [])
                obj.(name) = propertyValues.(name);
            end
        end

        function id = getId(obj)
            id = obj.InjectionId;
        end

        function parentId = getParentId(obj)
            parentId = obj.SubjectId;
        end
    end
end
