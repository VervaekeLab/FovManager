function atlasNames = listPreparedAtlases(options)
%LISTPREPAREDATLASES List the BrainGlobe atlases with a map ready to use
%
%   atlasNames = fovmanager.brainglobe.listPreparedAtlases() returns the
%   names of the atlases for which fovmanager.brainglobe.prepareAtlas has
%   built a dorsal surface map, as a sorted string column without
%   versions, e.g. "allen_mouse_100um". These can be selected without
%   downloading or building anything.
%
%   Name-value arguments:
%       MapCacheDirectory - Folder of built maps. Defaults to
%                           fovmanager.brainglobe.getMapCacheDirectory().

    arguments
        options.MapCacheDirectory (1,1) string = fovmanager.brainglobe.getMapCacheDirectory()
    end

    atlasNames = strings(0, 1);
    mapFiles = dir(fullfile(options.MapCacheDirectory, "*_v*", "dorsal_map_polyshapes.mat"));
    if isempty(mapFiles)
        return
    end

    % Each map is in a folder named <atlas>_v<version>.
    [~, folderNames] = fileparts(string({mapFiles.folder}));
    atlasNames = unique(reshape(regexprep(folderNames, "_v[\d.]+$", ""), [], 1));
end
