classdef Subject < fovmanager.model.Record
%Subject - An animal in the inventory
%   subject = fovmanager.model.Subject(subjectId, Label=label) creates a
%   subject. The SubjectId is the identifier the lab uses for the animal;
%   it is unique within an inventory.
%
%   See also fovmanager.Inventory

    properties (SetAccess = {?fovmanager.Inventory})
        SubjectId (1,1) string = ""  % Identifier the lab uses for the animal
    end

    properties (SetObservable)
        Label (1,1) string = ""  % Short label, for example of the head bar
    end

    methods
        function obj = Subject(subjectId, propertyValues)
            arguments
                subjectId (1,1) string {mustBeNonzeroLengthText}
                propertyValues.Label (1,1) string = ""
            end

            obj.SubjectId = subjectId;
            obj.Label = propertyValues.Label;
        end

        function id = getId(obj)
            id = obj.SubjectId;
        end

        function parentId = getParentId(~)
            parentId = "";
        end
    end
end
