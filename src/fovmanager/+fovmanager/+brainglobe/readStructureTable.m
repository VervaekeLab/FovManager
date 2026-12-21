function structureTable = readStructureTable(atlasFolder)
%READSTRUCTURETABLE Read the structure hierarchy of a downloaded atlas
%
%   structureTable = fovmanager.brainglobe.readStructureTable(atlasFolder)
%   reads "structures.csv" of an unpacked BrainGlobe atlas: one row per
%   structure with the variables acronym, id, name, structure_id_path and
%   parent_structure_id, which is NaN for the root.
%
%   The delimiter and the header row are given rather than detected,
%   since detection fails for a file with few rows, where the slashes of
%   structure_id_path are taken for the delimiter.
%
%   See also fovmanager.brainglobe.readAtlasStructures

    arguments
        atlasFolder (1,1) string {mustBeFolder}
    end

    structureTable = readtable(fullfile(atlasFolder, "structures.csv"), ...
        "Delimiter", ",", "ReadVariableNames", true, "NumHeaderLines", 0, ...
        "TextType", "string");
end
