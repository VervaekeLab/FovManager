function folderPath = getCacheDirectory()
%GETCACHEDIRECTORY Return the folder where downloaded atlases are stored
%
%   folderPath = fovmanager.brainglobe.getCacheDirectory() returns the
%   folder used to cache downloaded BrainGlobe atlases.
%
%   The default is the same location used by the Python brainglobe-atlasapi
%   package, so an atlas downloaded by either tool is reused by the other
%   instead of being downloaded twice.

    if ispc
        homeDirectory = getenv("USERPROFILE");
    else
        homeDirectory = getenv("HOME");
    end

    folderPath = fullfile(homeDirectory, ".brainglobe");
end
