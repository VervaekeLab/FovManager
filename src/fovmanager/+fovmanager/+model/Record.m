classdef (Abstract) Record < handle
%Record - A record of the FovManager inventory
%   A record holds data only: it draws nothing and asks nothing. Each
%   record has an ID, and every record except a subject has the ID of
%   its parent record, so that fovmanager.Inventory can relate them
%   without parsing IDs. The data properties of a record are
%   SetObservable, so that a view can listen for changes to them.
%
%   See also fovmanager.Inventory

    methods (Abstract)
        %getId - The ID of the record
        id = getId(obj)

        %getParentId - The ID of the parent record, or "" for a subject
        parentId = getParentId(obj)
    end

    methods (Static, Hidden)
        function id = generateId(prefix)
        %generateId - A random ID with a prefix naming the kind of record
        %   id = fovmanager.model.Record.generateId("window") returns an ID
        %   such as "window-3f9a1c2e". fovmanager.Inventory checks that a
        %   generated ID is unique when it adds the record.

            arguments
                prefix (1,1) string
            end

            id = prefix + "-" + lower(string(dec2hex(randi([0, 2^32 - 1]), 8)));
        end
    end
end
