function depthVolume = buildDepthVolume(atlasFolder, sourceInfo)
%BUILDDEPTHVOLUME Read the annotation volume of an atlas for depth lookup
%
%   depthVolume = fovmanager.brainglobe.buildDepthVolume(atlasFolder,
%   sourceInfo) reads the annotation volume of the unpacked BrainGlobe
%   atlas in atlasFolder, in the same frame as the dorsal map that
%   fovmanager.brainglobe.buildDorsalMap built and described in
%   sourceInfo. It returns a struct with the fields that
%   fovmanager.atlas.BrainGlobeDorsalAtlas reads from depth_volume.mat:
%   annotationVolume (DV x ML x AP), resolutionMm, bregmaVoxel,
%   volumeShape ([AP DV ML]), structureIds, structureAcronyms and
%   sourceInfo.
%
%   See also fovmanager.brainglobe.buildDorsalMap

    arguments
        atlasFolder (1,1) string {mustBeFolder}
        sourceInfo (1,1) struct
    end

    metadata = jsondecode(fileread(fullfile(atlasFolder, "metadata.json")));
    step = round(sourceInfo.resolutionMm * 1000 / metadata.resolution(1));
    annotationVolume = tiffreadVolume(fullfile(atlasFolder, "annotation.tiff"), ...
        "PixelRegion", {[1, step, inf], [1, step, inf], [1, step, inf]});

    structures = fovmanager.brainglobe.readStructureTable(atlasFolder);
    bregma = sourceInfo.bregmaVoxel0Based;

    depthVolume = struct( ...
        "annotationVolume", annotationVolume, ...
        "resolutionMm", sourceInfo.resolutionMm, ...
        "bregmaVoxel", [bregma.AP, bregma.DV, bregma.ML], ...
        "volumeShape", [size(annotationVolume, 3), size(annotationVolume, 1), ...
            size(annotationVolume, 2)], ...
        "structureIds", uint32(structures.id), ...
        "structureAcronyms", structures.acronym, ...
        "sourceInfo", sourceInfo);
end
