function buildBrainGlobeDepthVolume(options)
%buildBrainGlobeDepthVolume Build a compact depth-lookup volume resource.
%
%   Downloads a (coarse) BrainGlobe atlas and stores its annotation volume
%   plus the metadata needed for depth-aware (2.5D) region lookup to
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
%
%   Only atlases stored in BrainGlobe "asr" orientation are supported.

    arguments
        options.BrainGlobeAtlas (1,1) string
        options.Version (1,1) string
        options.LocalName (1,1) string
        options.BregmaVoxel (1,3) double
        options.CacheDir (1,1) string = fullfile(tempdir, "fovmanager_brainglobe")
    end

    atlasDir = fovmanager.utility.atlas.downloadBrainGlobeAtlas( ...
        options.CacheDir, options.BrainGlobeAtlas, options.Version);

    meta = jsondecode(fileread(fullfile(atlasDir, "metadata.json")));
    if ~strcmpi(meta.orientation, "asr")
        error("fovmanager:atlas:UnsupportedOrientation", ...
            "Only 'asr' atlases are supported; '%s' is '%s'.", ...
            options.BrainGlobeAtlas, meta.orientation)
    end

    % Annotation volume oriented (DV x ML x AP).
    annotationVolume = uint32(tiffreadVolume(fullfile(atlasDir, "annotation.tiff")));
    resolutionMm = meta.resolution(1) / 1000;
    volumeShape = [size(annotationVolume, 3), size(annotationVolume, 1), ...
        size(annotationVolume, 2)];   % [AP DV ML]
    bregmaVoxel = options.BregmaVoxel;

    structures = readtable(fullfile(atlasDir, "structures.csv"), ...
        "TextType", "string");
    structureIds = uint32(structures.id);
    structureAcronyms = structures.acronym;

    sourceInfo = struct( ...
        "atlas", char(options.BrainGlobeAtlas), ...
        "source", "BrainGlobe atlas API", ...
        "citation", meta.citation, ...
        "version", char(options.Version), ...
        "resolutionMm", resolutionMm, ...
        "orientation", "asr", ...
        "bregmaVoxel0Based", struct("AP", bregmaVoxel(1), ...
            "DV", bregmaVoxel(2), "ML", bregmaVoxel(3)));

    savePath = fullfile(fovmanager.localpath("brain_atlas"), ...
        options.LocalName, "depth_volume.mat");
    if ~isfolder(fileparts(savePath))
        mkdir(fileparts(savePath))
    end
    save(savePath, "annotationVolume", "resolutionMm", "bregmaVoxel", ...
        "volumeShape", "structureIds", "structureAcronyms", "sourceInfo", "-v7")

    fprintf("Wrote %s (%.2f MB).\n", savePath, dir(savePath).bytes / 1e6);
end
