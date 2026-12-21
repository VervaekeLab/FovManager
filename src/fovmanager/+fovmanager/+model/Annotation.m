classdef Annotation < fovmanager.model.Record
%Annotation - A labeled shape on the map for a subject
%   annotation = fovmanager.model.Annotation(subjectId, Name=Value)
%   creates an annotation of the subject. On the map, Outline and Image
%   are rotated about Center as Orientation says. AnnotationId is
%   generated when the annotation is added to an inventory, unless it is
%   given with AnnotationId=id.
%
%   See also fovmanager.Inventory

    properties (SetAccess = {?fovmanager.Inventory})
        AnnotationId (1,1) string = ""  % Identifier of the annotation
        SubjectId (1,1) string = ""     % Identifier of the subject
    end

    properties (SetObservable)
        Name (1,1) string = ""                  % Text shown for the annotation
        Shape (1,1) string = "circle"           % Shape drawn on the map
        Center (1,2) double = [0, 0]            % Center on the map, in mm
        Outline (:,2) double = zeros(0, 2)      % Outline vertices before rotation, in mm
        Orientation (1,1) fovmanager.model.Orientation = fovmanager.model.Orientation()
        Color = "k"                             % Color of the outline
        Image = []                              % Image shown inside the outline
        AlwaysShow (1,1) logical = false        % Show whichever subject is selected
    end

    methods
        function obj = Annotation(subjectId, propertyValues, idOptions)
            arguments
                subjectId (1,1) string {mustBeNonzeroLengthText}
                propertyValues.?fovmanager.model.Annotation
                idOptions.AnnotationId (1,1) string = ""
            end

            obj.SubjectId = subjectId;
            obj.AnnotationId = idOptions.AnnotationId;
            for name = reshape(string(fieldnames(propertyValues)), 1, [])
                obj.(name) = propertyValues.(name);
            end
        end

        function id = getId(obj)
            id = obj.AnnotationId;
        end

        function parentId = getParentId(obj)
            parentId = obj.SubjectId;
        end
    end
end
