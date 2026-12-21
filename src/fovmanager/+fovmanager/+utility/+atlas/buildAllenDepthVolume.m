function buildAllenDepthVolume(options)
%buildAllenDepthVolume Build the Allen CCF depth-lookup volume resource.
%
%   fovmanager.utility.atlas.buildAllenDepthVolume() downloads the BrainGlobe
%   allen_mouse_100um atlas and writes
%   resources/brain_atlas/allen/depth_volume.mat, used for depth-aware (2.5D)
%   region lookup.
%
%   Thin wrapper over buildBrainGlobeDepthVolume with the Allen parameters.
%   100 um is coarse relative to the 25 um dorsal map but keeps the committed
%   volume small (~0.25 MB) while resolving structures through the cortical
%   depth.
%
%   Name-Value options:
%       CacheDir : Folder for downloaded/extracted atlas data. Defaults to
%                  the BrainGlobe cache, fovmanager.brainglobe.getCacheDirectory.

    arguments
        options.CacheDir (1,1) string = fovmanager.brainglobe.getCacheDirectory()
    end

    % Bregma at 100 um voxel (0-based) AP=54 (5400 um), ML=57 (midline,
    % 5700 um); Chon et al. 2019 / cortex-lab.
    fovmanager.utility.atlas.buildBrainGlobeDepthVolume( ...
        BrainGlobeAtlas = "allen_mouse_100um", ...
        Version = "1.2", ...
        LocalName = "allen", ...
        BregmaVoxel = [54, 0, 57], ...
        CacheDir = options.CacheDir);
end
