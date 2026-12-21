function mapFolder = prepareAtlas(atlasName, options)
%PREPAREATLAS Download a BrainGlobe atlas and build the map the FovManager draws
%
%   mapFolder = fovmanager.brainglobe.prepareAtlas(atlasName) makes the
%   BrainGlobe atlas atlasName, e.g. "allen_mouse_25um", ready to use as a
%   map: it downloads the atlas unless it is in the atlas cache, and
%   builds its dorsal surface map and depth volume unless they are in the
%   map cache. It returns the folder holding dorsal_map_polyshapes.mat and
%   depth_volume.mat, the files fovmanager.atlas.BrainGlobeAtlas reads.
%
%   Without a version, the newest version in the atlas cache is used, or,
%   if the cache has none, the latest version in the BrainGlobe archive.
%
%   Name-value arguments:
%       Version             - Atlas version, e.g. "1.2".
%       AtlasCacheDirectory - Folder of downloaded atlases. Defaults to
%                             fovmanager.brainglobe.getCacheDirectory().
%       MapCacheDirectory   - Folder of built maps. Defaults to
%                             fovmanager.brainglobe.getMapCacheDirectory().
%
%   Downloading a fine atlas can take minutes; building the map reads the
%   volume at about 25 um and takes seconds.
%
%   See also fovmanager.brainglobe.buildDorsalMap,
%            fovmanager.brainglobe.buildDepthVolume,
%            fovmanager.atlas.BrainGlobeAtlas

    arguments
        atlasName (1,1) string {mustBeNonzeroLengthText}
        options.Version (1,1) string = ""
        options.AtlasCacheDirectory (1,1) string = fovmanager.brainglobe.getCacheDirectory()
        options.MapCacheDirectory (1,1) string = fovmanager.brainglobe.getMapCacheDirectory()
    end

    version = options.Version;
    if version == ""
        version = findCachedVersion(atlasName, options.AtlasCacheDirectory);
    end
    if version == ""
        atlasTable = fovmanager.brainglobe.listAtlases();
        isAtlas = atlasTable.Name == atlasName;
        if ~any(isAtlas)
            error("fovmanager:brainglobe:UnknownAtlas", ...
                "The BrainGlobe archive has no atlas named ""%s"". " + ...
                "fovmanager.brainglobe.listAtlases lists the atlases it has.", atlasName)
        end
        version = atlasTable.Version(isAtlas);
    end

    atlasFolder = fovmanager.brainglobe.downloadAtlas(atlasName, version, ...
        CacheDirectory=options.AtlasCacheDirectory);

    mapFolder = fullfile(options.MapCacheDirectory, atlasName + "_v" + version);
    mapFile = fullfile(mapFolder, "dorsal_map_polyshapes.mat");
    depthFile = fullfile(mapFolder, "depth_volume.mat");

    if ~isfile(mapFile)
        dorsalMap = fovmanager.brainglobe.buildDorsalMap(atlasFolder);
        if ~isfolder(mapFolder)
            mkdir(mapFolder)
        end
        save(mapFile, "-struct", "dorsalMap")
    end

    if ~isfile(depthFile)
        mapContents = load(mapFile, "sourceInfo");
        depthVolume = fovmanager.brainglobe.buildDepthVolume(atlasFolder, mapContents.sourceInfo);
        save(depthFile, "-struct", "depthVolume", "-v7")
    end
end

function version = findCachedVersion(atlasName, cacheDirectory)
% findCachedVersion - The newest version of an atlas in the cache, or ""
    version = "";
    folders = dir(fullfile(cacheDirectory, atlasName + "_v*"));
    folders = folders([folders.isdir]);
    if isempty(folders)
        return
    end

    versions = extractAfter(string({folders.name}), atlasName + "_v");
    versions = versions(~endsWith(versions, ".incomplete"));
    if isempty(versions)
        return
    end
    [~, order] = sortrows(str2double(split(versions(:), ".", 2)), "descend");
    version = versions(order(1));
end
