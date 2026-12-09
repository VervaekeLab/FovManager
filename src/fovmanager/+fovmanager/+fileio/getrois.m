function roiArray = getrois(source)
%GETROIS Load ROI data from a MAT-file or through the configured data loader.
%
%   roiArray = fovmanager.fileio.getrois(filePath) returns the variable
%   roiArray of the MAT-file at filePath.
%
%   roiArray = fovmanager.fileio.getrois(sessionID) returns the roiArray
%   that the data loader configured with fovmanager.fileio.setDataLoader
%   returns for the session. ROIs saved in another layout, such as inside a
%   lab's session data struct, are read by that loader.
%
%   See also fovmanager.fileio.setDataLoader, fovmanager.fileio.getdata

    arguments
        source (1,1) string
    end

    if isfile(source)
        variableNames = who("-file", source);
        if ~ismember("roiArray", variableNames)
            error("fovmanager:fileio:MissingRoiArray", ...
                "The MAT-file ""%s"" does not contain a variable named roiArray. " + ...
                "To read ROIs saved in another layout, configure a data loader " + ...
                "with fovmanager.fileio.setDataLoader and pass a session ID.", source)
        end
        loadedData = load(source, "roiArray");
        roiArray = loadedData.roiArray;
        return
    end

    data = fovmanager.fileio.getdata(source, "roiArray");
    roiArray = data.roiArray;
end
