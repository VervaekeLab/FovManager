function data = getdata(sessionID, dataNames)
%GETDATA Load session data through the configured data loader.
%
%   data = fovmanager.fileio.getdata(sessionID, dataNames) returns a
%   struct with a field for each of dataNames, from the data loader
%   configured with fovmanager.fileio.setDataLoader or, without one, the
%   function named by DataLoader in the setup file.
%
%   See also fovmanager.fileio.setDataLoader, fovmanager.setup.Configuration

    arguments
        sessionID (1,1) string
        dataNames
    end

    requestedNames = string(dataNames);
    dataLoader = getDataLoader();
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

function dataLoader = getDataLoader()
% getDataLoader - The loader set for this session, or else the one the setup names
    if isappdata(groot, "fovmanagerDataLoader")
        dataLoader = getappdata(groot, "fovmanagerDataLoader");
        return
    end

    setup = fovmanager.setup.Configuration.current();
    if setup.DataLoader == ""
        error("fovmanager:fileio:DataLoaderNotConfigured", ...
            "No data loader is configured. Name a data loader function as " + ...
            "DataLoader in the setup file, or configure one for this session " + ...
            "with fovmanager.fileio.setDataLoader.")
    end

    if isempty(which(setup.DataLoader))
        error("fovmanager:fileio:DataLoaderNotFound", ...
            "The data loader ""%s"" named in the setup file ""%s"" is not a " + ...
            "function on the MATLAB path.", setup.DataLoader, setup.FilePath)
    end
    dataLoader = str2func(setup.DataLoader);
end
