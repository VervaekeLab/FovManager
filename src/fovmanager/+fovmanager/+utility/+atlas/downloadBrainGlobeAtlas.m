function atlasDir = downloadBrainGlobeAtlas(cacheDir, atlasName, atlasVersion)
%downloadBrainGlobeAtlas Fetch and extract a BrainGlobe atlas from GIN.
%
%   atlasDir = downloadBrainGlobeAtlas(cacheDir, atlasName, atlasVersion)
%   downloads <atlasName>_v<atlasVersion>.tar.gz into cacheDir (unless it is
%   already extracted) and returns the path to the extracted atlas folder.

    arguments
        cacheDir (1,1) string
        atlasName (1,1) string
        atlasVersion (1,1) string
    end

    if ~isfolder(cacheDir)
        mkdir(cacheDir)
    end

    package = atlasName + "_v" + atlasVersion;
    atlasDir = fullfile(cacheDir, package);
    if isfolder(atlasDir) && isfile(fullfile(atlasDir, "annotation.tiff"))
        return
    end

    tarPath = fullfile(cacheDir, package + ".tar.gz");
    if ~isfile(tarPath)
        url = "https://gin.g-node.org/BrainGlobe/atlases/raw/master/" + ...
            package + ".tar.gz";
        websave(tarPath, url, weboptions("Timeout", 600));
    end

    unzipped = gunzip(tarPath, cacheDir);
    untar(unzipped{1}, cacheDir);

    if ~isfile(fullfile(atlasDir, "annotation.tiff"))
        error("fovmanager:atlas:AtlasExtractionFailed", ...
            "Expected annotation.tiff in %s after extraction.", atlasDir)
    end
end
