classdef TestBrainGlobe < matlab.unittest.TestCase
%TESTBRAINGLOBE Tests for the BrainGlobe atlas download and mesh reading
%
%   These tests run offline. The functions that contact the BrainGlobe
%   archive (listAtlases, and the download branch of downloadAtlas) are
%   exercised only through their cached or local code paths, so the suite
%   does not depend on network availability.

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourcePath = fullfile(repositoryRoot, "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
        end
    end

    methods (Test) % readObjMesh

        function triangularMeshIsRead(testCase)
            objFile = testCase.writeTempFile("tri.obj", [ ...
                "# comment"
                "v 0 0 0"
                "v 1 0 0"
                "v 0 1 0"
                "vn 0 0 1"
                "f 1 2 3"]);

            [vertices, faces] = fovmanager.brainglobe.readObjMesh(objFile);

            testCase.verifyEqual(vertices, [0 0 0; 1 0 0; 0 1 0]);
            testCase.verifyEqual(faces, [1 2 3]);
        end

        function faceIndicesWithNormalsAreRead(testCase)
            % OBJ allows "v", "v/vt", "v//vn" and "v/vt/vn" face entries.
            objFile = testCase.writeTempFile("normals.obj", [ ...
                "v 0 0 0"
                "v 1 0 0"
                "v 0 1 0"
                "f 1//1 2//2 3//3"
                "f 1/4/1 2/5/2 3/6/3"]);

            [~, faces] = fovmanager.brainglobe.readObjMesh(objFile);

            testCase.verifyEqual(faces, [1 2 3; 1 2 3]);
        end

        function nonTriangularMeshIsRejected(testCase)
            objFile = testCase.writeTempFile("quad.obj", [ ...
                "v 0 0 0"
                "v 1 0 0"
                "v 1 1 0"
                "v 0 1 0"
                "f 1 2 3 4"]);

            testCase.verifyError(@() fovmanager.brainglobe.readObjMesh(objFile), ...
                "fovmanager:brainglobe:NonTriangularMesh");
        end

        function meshWithoutFacesIsRejected(testCase)
            objFile = testCase.writeTempFile("novertex.obj", [ ...
                "v 0 0 0"
                "v 1 0 0"]);

            testCase.verifyError(@() fovmanager.brainglobe.readObjMesh(objFile), ...
                "fovmanager:brainglobe:EmptyMesh");
        end
    end

    methods (Test) % readAtlasStructures

        function structuresWithoutMeshesAreExcluded(testCase)
            % "CH" is listed in structures.json but has no mesh file, so it
            % cannot be rendered and must not appear in the table.
            atlasFolder = testCase.createFakeAtlas();

            structureTable = fovmanager.brainglobe.readAtlasStructures(atlasFolder);

            testCase.verifyEqual(sort(structureTable.Id), [8; 997]);
        end

        function rootStructureIsListedFirst(testCase)
            atlasFolder = testCase.createFakeAtlas();

            structureTable = fovmanager.brainglobe.readAtlasStructures(atlasFolder);

            testCase.verifyEqual(structureTable.Acronym(1), "root");
        end

        function colorsAreScaledToUnitRange(testCase)
            atlasFolder = testCase.createFakeAtlas();

            structureTable = fovmanager.brainglobe.readAtlasStructures(atlasFolder);
            rootColor = structureTable.Color(structureTable.Id == 997, :);

            testCase.verifyEqual(rootColor, [1 1 1], AbsTol=1e-12);
        end

        function missingStructureFileRaisesClearError(testCase)
            emptyFolder = testCase.createTemporaryFolder();

            testCase.verifyError(@() fovmanager.brainglobe.readAtlasStructures(emptyFolder), ...
                "fovmanager:brainglobe:MissingStructureFile");
        end
    end

    methods (Test) % downloadAtlas and cache

        function cachedAtlasIsReturnedWithoutDownloading(testCase)
            cacheDirectory = testCase.createTemporaryFolder();
            expectedFolder = fullfile(cacheDirectory, "example_mouse_100um_v1.2");
            mkdir(expectedFolder)

            % No network is available to the test; reaching the download
            % branch would therefore fail rather than return.
            atlasFolder = fovmanager.brainglobe.downloadAtlas( ...
                "example_mouse_100um", "1.2", CacheDirectory=cacheDirectory);

            testCase.verifyEqual(atlasFolder, string(expectedFolder));
        end

        function archiveUrlIsBuiltFromArchiveRoot(testCase)
            url = fovmanager.brainglobe.archiveUrl("last_versions.conf");

            testCase.verifyEqual(url, ...
                "https://gin.g-node.org/BrainGlobe/atlases/raw/master/last_versions.conf");
        end

        function cacheDirectoryIsSharedWithBrainglobePython(testCase)
            % Sharing the ".brainglobe" folder avoids downloading an atlas
            % twice when brainglobe-atlasapi is also installed.
            cacheDirectory = fovmanager.brainglobe.getCacheDirectory();

            testCase.verifyEqual(string(cacheDirectory), ...
                string(fullfile(fileparts(cacheDirectory), ".brainglobe")));
        end
    end

    methods (Access = private) % Test helpers

        function filePath = writeTempFile(testCase, fileName, lines)
            filePath = fullfile(testCase.createTemporaryFolder(), fileName);
            writelines(lines, filePath);
        end

        function atlasFolder = createFakeAtlas(testCase)
        %createFakeAtlas Build a minimal atlas folder with two meshes

            atlasFolder = testCase.createTemporaryFolder();
            mkdir(fullfile(atlasFolder, "meshes"))

            structures = [ ...
                struct("acronym", "root", "id", 997, "name", "root", ...
                       "structure_id_path", 997, "rgb_triplet", [255, 255, 255])
                struct("acronym", "grey", "id", 8, "name", "Basic cell groups", ...
                       "structure_id_path", [997, 8], "rgb_triplet", [0, 128, 255])
                struct("acronym", "CH", "id", 567, "name", "Cerebrum", ...
                       "structure_id_path", [997, 8, 567], "rgb_triplet", [10, 20, 30])];

            writelines(jsonencode(structures), fullfile(atlasFolder, "structures.json"));

            % Only "root" and "grey" get a mesh; "CH" is deliberately left out.
            triangle = ["v 0 0 0"; "v 1 0 0"; "v 0 1 0"; "f 1 2 3"];
            writelines(triangle, fullfile(atlasFolder, "meshes", "997.obj"));
            writelines(triangle, fullfile(atlasFolder, "meshes", "8.obj"));
        end
    end
end
