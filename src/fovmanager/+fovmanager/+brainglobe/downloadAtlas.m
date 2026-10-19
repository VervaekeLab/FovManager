function atlasFolder = downloadAtlas(atlasName, atlasVersion, options)
%DOWNLOADATLAS Download and unpack a BrainGlobe atlas, with caching
%
%   atlasFolder = fovmanager.brainglobe.downloadAtlas(atlasName, atlasVersion)
%   downloads the given atlas from the BrainGlobe archive, unpacks it into
%   the local cache and returns the path of the unpacked atlas folder.
%
%   If the atlas is already present in the cache it is not downloaded again
%   and the cached folder is returned immediately.
%
%   Inputs:
%       atlasName    - Atlas name, e.g. "allen_mouse_100um".
%       atlasVersion - Atlas version, e.g. "1.2".
%
%   Name-value arguments:
%       CacheDirectory - Folder in which atlases are cached. Defaults to
%                        fovmanager.brainglobe.getCacheDirectory().
%
%   Atlases range from tens of megabytes to several gigabytes, so the first
%   call for a large atlas can take a long time.
%
%   See also fovmanager.brainglobe.listAtlases

    arguments
        atlasName (1,1) string
        atlasVersion (1,1) string
        options.CacheDirectory (1,1) string = fovmanager.brainglobe.getCacheDirectory()
    end

    folderName = atlasName + "_v" + atlasVersion;
    atlasFolder = fullfile(options.CacheDirectory, folderName);

    if isfolder(atlasFolder)
        return
    end

    if ~isfolder(options.CacheDirectory)
        mkdir(options.CacheDirectory)
    end

    url = fovmanager.brainglobe.archiveUrl(folderName + ".tar.gz");

    archivePath = fullfile(tempdir, folderName + ".tar.gz");
    stagingFolder = fullfile(options.CacheDirectory, folderName + ".incomplete");

    % Remove the staging folder and the temporary archive however this
    % function exits, so a failed attempt leaves nothing behind.
    cleanup = onCleanup(@() discardPartialDownload(archivePath, stagingFolder));

    % The default 5 second timeout is far too short for atlas downloads.
    websave(archivePath, url, weboptions("Timeout", Inf));

    % Unpack into a staging folder and move the result into place only once
    % it is complete. Extracting directly into the cache would leave a
    % partial atlas that a later call would mistake for a valid one.
    if isfolder(stagingFolder)
        rmdir(stagingFolder, "s")
    end
    untar(archivePath, stagingFolder);

    % The archive contains a single top-level folder named after the atlas.
    unpackedFolder = fullfile(stagingFolder, folderName);

    if ~isfolder(unpackedFolder)
        error("fovmanager:brainglobe:UnexpectedArchiveLayout", ...
            "The archive for '%s' did not contain the expected folder '%s'.", ...
            atlasName, folderName)
    end

    movefile(unpackedFolder, atlasFolder);
end

function discardPartialDownload(archivePath, stagingFolder)
    if isfile(archivePath)
        delete(archivePath)
    end
    if isfolder(stagingFolder)
        rmdir(stagingFolder, "s")
    end
end
