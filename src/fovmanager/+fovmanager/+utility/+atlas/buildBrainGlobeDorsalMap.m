function buildBrainGlobeDorsalMap(options)
%buildBrainGlobeDorsalMap Build a dorsal cortical-surface map from BrainGlobe.
%
%   Downloads a BrainGlobe atlas, projects its cortex to a dorsal (top-down)
%   surface parcellation with fovmanager.brainglobe.buildDorsalMap, and
%   writes the region polyshapes used by a BrainGlobeDorsalAtlas to
%   resources/brain_atlas/<LocalName>/dorsal_map_polyshapes.mat.
%
%   This is a developer tool: the resulting .mat is committed to the
%   repository, so it only needs to be re-run when the atlas source, the
%   bregma anchor, or the projection method changes.
%
%   Name-Value options:
%
%       BrainGlobeAtlas : BrainGlobe atlas id, e.g. "allen_mouse_25um".
%       Version         : Atlas version string, e.g. "1.2".
%       LocalName       : Resource sub-folder name, e.g. "allen".
%       CortexRootId    : Structure id whose descendants form the cortex
%                         (Allen Isocortex = 315; Waxholm "Cx" = 1015).
%       BregmaVoxel     : [AP, DV, ML] bregma location in 0-based voxels.
%       AxisLimits      : [xMin xMax yMin yMax] map frame in bregma-relative
%                         mm.
%       CollapseToArea  : Collapse each surface leaf to its cortical parent.
%                         Use true when the atlas annotates cortex by layer
%                         (Allen); false when leaves are already areas (WHS).
%       CacheDir        : Folder for downloaded/extracted atlas data.
%                         Defaults to fovmanager.brainglobe.getCacheDirectory.
%
%   Only atlases stored in BrainGlobe "asr" orientation are supported.

    arguments
        options.BrainGlobeAtlas (1,1) string
        options.Version (1,1) string
        options.LocalName (1,1) string
        options.CortexRootId (1,1) double
        options.BregmaVoxel (1,3) double
        options.AxisLimits (1,4) double
        options.CollapseToArea (1,1) logical
        options.CacheDir (1,1) string = fovmanager.brainglobe.getCacheDirectory()
    end

    atlasDir = fovmanager.brainglobe.downloadAtlas(options.BrainGlobeAtlas, ...
        options.Version, CacheDirectory=options.CacheDir);

    if options.CollapseToArea
        layerMerge = "parentInRoot";
    else
        layerMerge = "none";
    end

    dorsalMap = fovmanager.brainglobe.buildDorsalMap(atlasDir, ...
        RootId=options.CortexRootId, LayerMerge=layerMerge, ...
        BregmaUm=bregmaVoxelToUm(atlasDir, options.BregmaVoxel), ...
        AxisLimits=options.AxisLimits, TargetResolutionUm=0);

    savePath = fullfile(fovmanager.localpath("brain_atlas"), ...
        options.LocalName, "dorsal_map_polyshapes.mat");
    if ~isfolder(fileparts(savePath))
        mkdir(fileparts(savePath))
    end
    save(savePath, "-struct", "dorsalMap")

    fprintf("Wrote %s (%d regions).\n", savePath, numel(dorsalMap.mapRegions));
end

function bregmaUm = bregmaVoxelToUm(atlasDir, bregmaVoxel)
% bregmaVoxelToUm - A bregma voxel of the atlas in micrometres from the first voxel
    metadata = jsondecode(fileread(fullfile(atlasDir, "metadata.json")));
    bregmaUm = bregmaVoxel * metadata.resolution(1);
end
