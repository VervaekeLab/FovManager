function roiArray = getrois(source)
%GETROIS Load ROI data from a configured data loader or MAT-file.

    arguments
        source (1,1) string
    end

    if isfile(source)
        loadedData = load(source);
        if isfield(loadedData, "roiArray")
            roiArray = loadedData.roiArray;
        elseif isfield(loadedData, "sData") && isfield(loadedData.sData, "imdata") && ...
                isfield(loadedData.sData.imdata, "roiArray")
            roiArray = loadedData.sData.imdata.roiArray;
        else
            error("fovmanager:fileio:MissingRoiArray", ...
                "The MAT-file does not contain roiArray data.")
        end
        return
    end

    data = fovmanager.fileio.getdata(source, "roiArray");
    roiArray = data.roiArray;
end
