function folderPath = getMapCacheDirectory()
%GETMAPCACHEDIRECTORY Return the folder where maps built from atlases are stored
%
%   folderPath = fovmanager.brainglobe.getMapCacheDirectory() returns the
%   folder in which fovmanager.brainglobe.prepareAtlas stores the dorsal
%   surface map and depth volume it builds from a BrainGlobe atlas, one
%   subfolder per atlas version.
%
%   The folder is separate from the BrainGlobe atlas cache, which the
%   Python brainglobe-atlasapi package reads and expects to hold atlases
%   only.
%
%   See also fovmanager.brainglobe.getCacheDirectory

    if ispc
        homeDirectory = getenv("USERPROFILE");
    else
        homeDirectory = getenv("HOME");
    end

    folderPath = fullfile(homeDirectory, ".fovmanager", "brainglobe");
end
