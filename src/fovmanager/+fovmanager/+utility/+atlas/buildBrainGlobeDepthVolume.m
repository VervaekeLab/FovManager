function buildBrainGlobeDepthVolume(options)
%buildBrainGlobeDepthVolume Build a compact depth-lookup volume resource.
%
%   Downloads a (coarse) BrainGlobe atlas and stores its annotation volume
%   plus the metadata needed for depth-aware (2.5D) region lookup, as
%   fovmanager.brainglobe.buildDepthVolume returns them, to
%   resources/brain_atlas/<LocalName>/depth_volume.mat. The label volume
%   compresses well, so a 100 um atlas is small enough to commit.
%
%   This is a developer tool: the resulting .mat is committed, so it only
%   needs to be re-run when the atlas source or bregma anchor changes.
%
%   Name-Value options:
%
%       BrainGlobeAtlas : BrainGlobe atlas id, e.g. "allen_mouse_100um".
%       Version         : Atlas version string, e.g. "1.2".
%       LocalName       : Resource sub-folder name, e.g. "allen".
%       BregmaVoxel     : [AP, DV, ML] bregma in 0-based voxels of this atlas.
%       CacheDir        : Folder for downloaded/extracted atlas data.
%                         Defaults to fovmanager.brainglobe.getCacheDirectory.
%
%   Only atlases stored in BrainGlobe "asr" orientation are supported.

    arguments
        options.BrainGlobeAtlas (1,1) string
        options.Version (1,1) string
        options.LocalName (1,1) string
        options.BregmaVoxel (1,3) double
        options.CacheDir (1,1) string = fovmanager.brainglobe.getCacheDirectory()
    end

    atlasDir = fovmanager.brainglobe.downloadAtlas(options.BrainGlobeAtlas, ...
        options.Version, CacheDirectory=options.CacheDir);

    metadata = jsondecode(fileread(fullfile(atlasDir, "metadata.json")));
    depthVolume = fovmanager.brainglobe.buildDepthVolume(atlasDir, ...
        BregmaUm=options.BregmaVoxel * metadata.resolution(1), TargetResolutionUm=0);

    savePath = fullfile(fovmanager.localpath("brain_atlas"), ...
        options.LocalName, "depth_volume.mat");
    if ~isfolder(fileparts(savePath))
        mkdir(fileparts(savePath))
    end
    save(savePath, "-struct", "depthVolume", "-v7")

    fprintf("Wrote %s (%.2f MB).\n", savePath, dir(savePath).bytes / 1e6);
end
