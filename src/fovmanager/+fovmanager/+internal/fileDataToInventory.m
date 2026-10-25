function inventory = fileDataToInventory(fileData)
%fileDataToInventory - The inventory an inventory file describes
%   inventory = fovmanager.internal.fileDataToInventory(fileData) creates
%   an inventory from the struct written by
%   fovmanager.internal.inventoryToFileData. It raises
%   fovmanager:Inventory:UnsupportedFormatVersion for another format
%   version, and the errors of fovmanager.Inventory.add for records that
%   do not fit together.
%
%   See also fovmanager.internal.inventoryToFileData, fovmanager.Inventory

    arguments
        fileData (1,1) struct
    end

    if ~isfield(fileData, "FormatVersion") ...
            || ~isequal(fileData.FormatVersion, fovmanager.Inventory.FormatVersion)
        error("fovmanager:Inventory:UnsupportedFormatVersion", ...
            "The inventory file has format version %s, and this version of the " + ...
            "FovManager reads version %d.", formatVersionText(fileData), ...
            fovmanager.Inventory.FormatVersion)
    end

    % Each row is a collection and how its records are constructed: the
    % class, and the fields passed to the constructor before the
    % name-value arguments. The order adds parents before children.
    collections = {
        "Subjects",    "fovmanager.model.Subject",        "SubjectId",              strings(1, 0)
        "Windows",     "fovmanager.model.CranialWindow",  "SubjectId",              "WindowId"
        "Fovs",        "fovmanager.model.FieldOfView",    "WindowId",               "FovId"
        "Sessions",    "fovmanager.model.ImagingSession", ["SessionId", "FovId"],   strings(1, 0)
        "Injections",  "fovmanager.model.InjectionSite",  "SubjectId",              "InjectionId"
        "Annotations", "fovmanager.model.Annotation",     "SubjectId",              "AnnotationId"
    };

    inventory = fovmanager.Inventory();
    for i = 1:height(collections)
        [collectionName, className, positionalNames, idNames] = collections{i, :};
        if ~isfield(fileData, collectionName)
            continue
        end

        records = fileData.(collectionName);
        for j = 1:numel(records)
            inventory.add(createRecord(className, records(j), positionalNames, idNames));
        end
    end
end

function record = createRecord(className, recordData, positionalNames, idNames)
% createRecord - A record of a class, from the fields saved for it
    positionalValues = arrayfun(@(name) recordData.(name), positionalNames, "UniformOutput", false);

    propertyNames = setdiff(string(fieldnames(recordData)), [positionalNames, idNames], "stable");
    nameValuePairs = cell(1, 0);
    for propertyName = reshape(propertyNames, 1, [])
        value = recordData.(propertyName);
        if propertyName == "Orientation"
            value = fovmanager.model.Orientation(FlipHorizontal=value.FlipHorizontal, ...
                FlipVertical=value.FlipVertical, RotationAngle=value.RotationAngle);
        end
        nameValuePairs = [nameValuePairs, {char(propertyName), value}]; %#ok<AGROW>
    end
    for idName = idNames
        nameValuePairs = [nameValuePairs, {char(idName), recordData.(idName)}]; %#ok<AGROW>
    end

    constructor = str2func(className);
    record = constructor(positionalValues{:}, nameValuePairs{:});
end

function text = formatVersionText(fileData)
% formatVersionText - The format version of file data, as text for a message
    if isfield(fileData, "FormatVersion") && isnumeric(fileData.FormatVersion) ...
            && isscalar(fileData.FormatVersion)
        text = num2str(fileData.FormatVersion);
    else
        text = "unknown";
    end
end
