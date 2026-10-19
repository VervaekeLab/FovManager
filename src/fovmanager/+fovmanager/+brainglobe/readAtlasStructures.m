function structureTable = readAtlasStructures(atlasFolder)
%READATLASSTRUCTURES Read the brain structures of a downloaded atlas
%
%   structureTable = fovmanager.brainglobe.readAtlasStructures(atlasFolder)
%   reads "structures.json" from an unpacked BrainGlobe atlas and returns
%   one row per structure that has a surface mesh available.
%
%   Structures without a mesh file are omitted, because only structures
%   with a mesh can be rendered in 3D. Which structures carry a mesh varies
%   between atlases.
%
%   Output variables:
%       Id       - Numeric structure id.
%       Acronym  - Structure acronym, e.g. "root", "CH".
%       Name     - Full structure name.
%       Color    - 1-by-3 RGB triplet in the range [0 1].
%       MeshFile - Full path of the structure's OBJ mesh.
%
%   See also fovmanager.brainglobe.readObjMesh

    arguments
        atlasFolder (1,1) string {mustBeFolder}
    end

    structureFile = fullfile(atlasFolder, "structures.json");

    if ~isfile(structureFile)
        error("fovmanager:brainglobe:MissingStructureFile", ...
            "No 'structures.json' was found in '%s'. " + ...
            "The folder does not look like an unpacked BrainGlobe atlas.", ...
            atlasFolder)
    end

    structures = jsondecode(fileread(structureFile));

    % jsondecode returns a struct array when every entry has the same
    % fields, and a cell array of structs when they differ.
    if isstruct(structures)
        structures = num2cell(structures);
    end

    structureCount = numel(structures);

    ids = zeros(structureCount, 1);
    acronyms = strings(structureCount, 1);
    names = strings(structureCount, 1);
    colors = zeros(structureCount, 3);
    meshFiles = strings(structureCount, 1);
    hasMesh = false(structureCount, 1);

    for i = 1:structureCount
        thisStructure = structures{i};

        ids(i) = thisStructure.id;
        acronyms(i) = string(thisStructure.acronym);
        names(i) = string(thisStructure.name);

        % Colours are stored as 0-255 integers, but graphics need [0 1].
        colors(i, :) = reshape(double(thisStructure.rgb_triplet), 1, 3) / 255;

        meshFiles(i) = fullfile(atlasFolder, "meshes", string(thisStructure.id) + ".obj");
        hasMesh(i) = isfile(meshFiles(i));
    end

    structureTable = table(ids, acronyms, names, colors, meshFiles, ...
        VariableNames=["Id", "Acronym", "Name", "Color", "MeshFile"]);

    structureTable = structureTable(hasMesh, :);

    if isempty(structureTable)
        error("fovmanager:brainglobe:NoMeshesAvailable", ...
            "None of the structures in '%s' have a mesh file.", atlasFolder)
    end

    % Show the whole-brain outline ("root") first, then the rest by name.
    isRoot = structureTable.Acronym == "root";
    structureTable = [structureTable(isRoot, :); sortrows(structureTable(~isRoot, :), "Name")];
end
