function roiArray = getrois(source)
%GETROIS Load ROI data from a MAT-file or through the configured data loader.
%
%   roiArray = fovmanager.fileio.getrois(filePath) returns the variable
%   roiArray of the MAT-file at filePath. The file is read as a MAT-file
%   whatever its extension. If it has no variable named roiArray, the
%   error fovmanager:fileio:MissingRoiArray is raised.
%
%   roiArray = fovmanager.fileio.getrois(sessionID) returns the roiArray
%   that the data loader configured with fovmanager.fileio.setDataLoader
%   returns for the session. ROIs saved in another layout, such as inside a
%   lab's session data struct, are read by that loader.
%
%   The input is read as a file path if isfile returns true for it, and as
%   a session ID otherwise. A path to a file that does not exist is
%   therefore passed to the data loader as a session ID.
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
        loadedData = load(source, "-mat", "roiArray");
        roiArray = loadedData.roiArray;
        return
    end

    data = fovmanager.fileio.getdata(source, "roiArray");
    roiArray = data.roiArray;
end
