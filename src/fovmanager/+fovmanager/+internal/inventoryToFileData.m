function fileData = inventoryToFileData(inventory)
%inventoryToFileData - The struct an inventory file holds, for an inventory
%   fileData = fovmanager.internal.inventoryToFileData(inventory) returns a
%   struct with the field FormatVersion and one struct array per
%   collection of the inventory: Subjects, Windows, Fovs, Sessions,
%   Injections and Annotations. Each element has a field per property of
%   the record. An orientation is saved as a struct with the fields of
%   fovmanager.model.Orientation.
%
%   See also fovmanager.internal.fileDataToInventory, fovmanager.Inventory

    arguments
        inventory (1,1) fovmanager.Inventory
    end

    fileData = struct("FormatVersion", fovmanager.Inventory.FormatVersion);
    for collectionName = fovmanager.Inventory.CollectionNames
        fileData.(collectionName) = recordsToStruct(inventory.(collectionName));
    end
end

function S = recordsToStruct(records)
% recordsToStruct - A struct array with a field per property of the records
    propertyNames = string(properties(class(records)));
    emptyRecord = cell2struct(cell(numel(propertyNames), 1), cellstr(propertyNames), 1);
    S = repmat(emptyRecord, 1, numel(records));

    for i = 1:numel(records)
        for propertyName = reshape(propertyNames, 1, [])
            value = records(i).(propertyName);
            if isa(value, "fovmanager.model.Orientation")
                value = struct("FlipHorizontal", value.FlipHorizontal, ...
                    "FlipVertical", value.FlipVertical, "RotationAngle", value.RotationAngle);
            end
            S(i).(propertyName) = value;
        end
    end
end
