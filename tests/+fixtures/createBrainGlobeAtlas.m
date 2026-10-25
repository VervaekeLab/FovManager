function atlasFolder = createBrainGlobeAtlas(cacheFolder, options)
%createBrainGlobeAtlas Write a small atlas laid out as the BrainGlobe archive does
%   atlasFolder = fixtures.createBrainGlobeAtlas(cacheFolder) writes the
%   atlas "test_mouse_100um", version 1.0, to cacheFolder and returns its
%   folder. The volume is 10 (AP) x 6 (DV) x 8 (ML) voxels of 100 um in
%   "asr" orientation. Its dorsal surface is layer 1 of VISp in the
%   posterior half and of MOs in the anterior half, with layer 4 of each
%   two voxels below; the outermost ML columns are outside the brain, and
%   one column is in the brain but in no named structure.
%
%   Name-value arguments:
%       Orientation - Orientation written to metadata.json. Default "asr".

    arguments
        cacheFolder (1,1) string
        options.Orientation (1,1) string = "asr"
    end

    atlasFolder = fullfile(cacheFolder, "test_mouse_100um_v1.0");
    mkdir(atlasFolder)

    metadata = struct("name", "test_mouse", "citation", "Test atlas", ...
        "atlas_link", "", "species", "Mus musculus", "symmetric", true, ...
        "resolution", [100, 100, 100], "orientation", options.Orientation, ...
        "version", "1.0", "shape", [10, 6, 8]);
    writeText(fullfile(atlasFolder, "metadata.json"), jsonencode(metadata))

    % id, acronym, parent id; 997 is the root.
    structures = {
        997, "root",  NaN
        100, "CTX",   997
        200, "VISp",  100
        201, "VISp1", 200
        204, "VISp4", 200
        300, "MOs",   100
        301, "MOs1",  300
        304, "MOs4",  300
    };
    lines = "acronym,id,name,structure_id_path,parent_structure_id";
    entries = struct("id", {}, "acronym", {}, "name", {}, "rgb_triplet", {});
    for i = 1:height(structures)
        [id, acronym, parentId] = structures{i, :};
        idPath = "/" + strjoin(string(pathTo(id, structures)), "/") + "/";
        parentText = "";
        if ~isnan(parentId)
            parentText = sprintf("%.1f", parentId);
        end
        lines(end+1) = sprintf("%s,%d,%s,%s,%s", acronym, id, acronym, idPath, parentText); %#ok<AGROW>
        entries(end+1) = struct("id", id, "acronym", acronym, "name", acronym, ...
            "rgb_triplet", mod([id, 2 * id, 3 * id], 256)); %#ok<AGROW>
    end
    writeText(fullfile(atlasFolder, "structures.csv"), strjoin(lines, newline))
    writeText(fullfile(atlasFolder, "structures.json"), jsonencode(entries))

    % (DV x ML x AP): rows are DV (dorsal first), pages are AP (anterior first).
    volume = zeros(6, 8, 10, "uint32");
    anterior = 1:5;
    posterior = 6:10;
    inBrain = 2:7;
    volume(2, inBrain, anterior) = 301;
    volume(3, inBrain, anterior) = 301;
    volume(4:6, inBrain, anterior) = 304;
    volume(2, inBrain, posterior) = 201;
    volume(3, inBrain, posterior) = 201;
    volume(4:6, inBrain, posterior) = 204;
    volume(2:6, 4, 10) = 997;
    writeVolume(fullfile(atlasFolder, "annotation.tiff"), volume)
end

function ids = pathTo(id, structures)
% pathTo - The ids from the root to a structure
    ids = id;
    parentId = structures{[structures{:, 1}] == id, 3};
    while ~isnan(parentId)
        ids = [parentId, ids]; %#ok<AGROW>
        parentId = structures{[structures{:, 1}] == parentId, 3};
    end
end

function writeText(filePath, text)
    fileId = fopen(filePath, "w");
    fprintf(fileId, "%s", text);
    fclose(fileId);
end

function writeVolume(filePath, volume)
% writeVolume - Write a uint32 volume as a multipage TIFF, one page per AP slice
    tiffFile = Tiff(filePath, "w");
    closeFile = onCleanup(@() tiffFile.close());
    for page = 1:size(volume, 3)
        tiffFile.setTag("ImageLength", size(volume, 1));
        tiffFile.setTag("ImageWidth", size(volume, 2));
        tiffFile.setTag("Photometric", Tiff.Photometric.MinIsBlack);
        tiffFile.setTag("BitsPerSample", 32);
        tiffFile.setTag("SampleFormat", Tiff.SampleFormat.UInt);
        tiffFile.setTag("SamplesPerPixel", 1);
        tiffFile.setTag("PlanarConfiguration", Tiff.PlanarConfiguration.Chunky);
        tiffFile.write(volume(:, :, page));
        if page < size(volume, 3)
            tiffFile.writeDirectory();
        end
    end
end
