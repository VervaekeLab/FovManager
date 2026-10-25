function buildAllenDorsalMap(options)
%buildAllenDorsalMap Build the Allen CCF dorsal cortical-surface map.
%
%   fovmanager.utility.atlas.buildAllenDorsalMap() downloads the BrainGlobe
%   allen_mouse_25um atlas, projects the isocortex to a dorsal cortical
%   surface, and writes resources/brain_atlas/allen/dorsal_map_polyshapes.mat.
%
%   This is a thin convenience wrapper over buildBrainGlobeDorsalMap with the
%   Allen-specific parameters. See buildBrainGlobeDorsalMap for the options
%   and the bregma-anchor discussion.
%
%   Name-Value options:
%       CacheDir : Folder for downloaded/extracted atlas data. Defaults to
%                  the BrainGlobe cache, fovmanager.brainglobe.getCacheDirectory.

    arguments
        options.CacheDir (1,1) string = fovmanager.brainglobe.getCacheDirectory()
    end

    % Bregma at CCF voxel (0-based) AP=216 (5400 um), ML=228 (midline,
    % 5700 um); Chon et al. 2019 / cortex-lab. Allen annotates cortex by
    % layer, so surface leaves are collapsed to their area-level parent.
    fovmanager.utility.atlas.buildBrainGlobeDorsalMap( ...
        BrainGlobeAtlas = "allen_mouse_25um", ...
        Version = "1.2", ...
        LocalName = "allen", ...
        CortexRootId = 315, ...
        BregmaVoxel = [216, 0, 228], ...
        AxisLimits = [-6 6 -6 5], ...
        CollapseToArea = true, ...
        CacheDir = options.CacheDir);
end
