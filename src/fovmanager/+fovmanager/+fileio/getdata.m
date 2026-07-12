function data = getdata(sessionID, dataNames)
%GETDATA Load session data through the configured application adapter.

    arguments
        sessionID (1,1) string
        dataNames
    end

    if ~isappdata(groot, "fovmanagerDataLoader")
        error("fovmanager:fileio:DataLoaderNotConfigured", ...
            ["Configure a data loader with fovmanager.fileio.setDataLoader " + ...
             "before loading session data."])
    end

    requestedNames = string(dataNames);
    dataLoader = getappdata(groot, "fovmanagerDataLoader");
    data = dataLoader(sessionID, requestedNames);

    if ~isstruct(data)
        error("fovmanager:fileio:InvalidDataLoaderOutput", ...
            "The configured data loader must return a struct.")
    end

    missingNames = requestedNames(~isfield(data, requestedNames));
    if ~isempty(missingNames)
        error("fovmanager:fileio:MissingRequestedData", ...
            "The data loader did not return: %s.", strjoin(missingNames, ", "))
    end
end
