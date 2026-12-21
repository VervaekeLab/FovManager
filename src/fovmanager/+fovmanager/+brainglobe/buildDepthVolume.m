function depthVolume = buildDepthVolume(atlasFolder, options)
%BUILDDEPTHVOLUME Read the annotation volume of an atlas for depth lookup
%
%   depthVolume = fovmanager.brainglobe.buildDepthVolume(atlasFolder) reads
%   the annotation volume of the unpacked BrainGlobe atlas in atlasFolder,
%   in the frame fovmanager.brainglobe.getAtlasFrame gives, and returns a
%   struct with the fields that fovmanager.atlas.BrainGlobeDorsalAtlas
%   reads from depth_volume.mat: annotationVolume (DV x ML x AP),
%   resolutionMm, bregmaVoxel, volumeShape ([AP DV ML]), structureIds,
%   structureAcronyms and sourceInfo.
%
%   Name-value arguments:
%       BregmaUm, TargetResolutionUm - As for
%           fovmanager.brainglobe.getAtlasFrame. Pass the values used for
%           the dorsal map, so that the two line up.
%
%   See also fovmanager.brainglobe.buildDorsalMap,
%            fovmanager.brainglobe.getAtlasFrame

    arguments
        atlasFolder (1,1) string {mustBeFolder}
        options.BregmaUm (1,3) double = NaN(1, 3)
        options.TargetResolutionUm (1,1) double {mustBeNonnegative} = 25
    end

    frame = fovmanager.brainglobe.getAtlasFrame(atlasFolder, ...
        BregmaUm=options.BregmaUm, TargetResolutionUm=options.TargetResolutionUm);
    step = frame.step;
    annotationVolume = tiffreadVolume(fullfile(atlasFolder, "annotation.tiff"), ...
        "PixelRegion", {[1, step, inf], [1, step, inf], [1, step, inf]});

    structures = fovmanager.brainglobe.readStructureTable(atlasFolder);

    depthVolume = struct( ...
        "annotationVolume", annotationVolume, ...
        "resolutionMm", frame.resolutionMm, ...
        "bregmaVoxel", frame.bregmaVoxel, ...
        "volumeShape", [size(annotationVolume, 3), size(annotationVolume, 1), ...
            size(annotationVolume, 2)], ...
        "structureIds", uint32(structures.id), ...
        "structureAcronyms", structures.acronym, ...
        "sourceInfo", frame.sourceInfo);
end
