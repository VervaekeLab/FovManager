function buildWaxholmDorsalMap(options)
%buildWaxholmDorsalMap Build the Waxholm SD rat dorsal cortical-surface map.
%
%   fovmanager.utility.atlas.buildWaxholmDorsalMap() downloads the BrainGlobe
%   whs_sd_rat_39um atlas, projects its cerebral cortex to a dorsal surface,
%   and writes resources/brain_atlas/waxholm/dorsal_map_polyshapes.mat.
%
%   Thin convenience wrapper over buildBrainGlobeDorsalMap with the Waxholm
%   parameters.
%
%   Note on scope: the Waxholm cortex root is "Cerebral cortex" (Cx, id
%   1015), which includes allocortical and hippocampal areas (piriform,
%   entorhinal, hippocampal formation) that Allen's "Isocortex" root
%   excludes. A top-down projection therefore also captures ventral-lateral
%   and dorsal-hippocampal cortex where it reaches the surface.
%
%   Note on bregma: the Waxholm atlas origin is the anterior commissure, not
%   bregma. The anchor below places the map midline at the volume center and
%   AP=0 near the cortical centroid; it is a provisional placeholder, not a
%   verified rat bregma location.
%
%   Name-Value options:
%       CacheDir : Folder for downloaded/extracted atlas data. Defaults to
%                  the BrainGlobe cache, fovmanager.brainglobe.getCacheDirectory.

    arguments
        options.CacheDir (1,1) string = fovmanager.brainglobe.getCacheDirectory()
    end

    fovmanager.utility.atlas.buildBrainGlobeDorsalMap( ...
        BrainGlobeAtlas = "whs_sd_rat_39um", ...
        Version = "1.2", ...
        LocalName = "waxholm", ...
        CortexRootId = 1015, ...
        BregmaVoxel = [442, 0, 256], ...
        AxisLimits = [-11 11 -17 12], ...
        CollapseToArea = false, ...
        CacheDir = options.CacheDir);
end
