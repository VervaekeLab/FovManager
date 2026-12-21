classdef TestBrainGlobeAtlas < matlab.unittest.TestCase
%TestBrainGlobeAtlas Verify selecting an atlas of the BrainGlobe archive as the map.

    properties (Access = private)
        AtlasCache (1,1) string = ""
        MapCache (1,1) string = ""
    end

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            testFolder = fileparts(mfilename("fullpath"));
            sourcePath = fullfile(fileparts(testFolder), "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(testFolder));
        end
    end

    methods (TestMethodSetup)
        function createCaches(testCase)
            folderFixture = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            testCase.AtlasCache = fullfile(folderFixture.Folder, "atlases");
            testCase.MapCache = fullfile(folderFixture.Folder, "maps");
            mkdir(testCase.AtlasCache)

            % The bregma warning is issued once per session; start over.
            clear("fovmanager.internal.warnOncePerSession")
        end
    end

    methods (Test)
        function layersAreMergedIntoTheirArea(testCase)
            atlasFolder = fixtures.createBrainGlobeAtlas(testCase.AtlasCache);

            dorsalMap = fovmanager.brainglobe.buildDorsalMap(atlasFolder);

            tags = sort(string({dorsalMap.mapRegions.Tag}));
            testCase.verifyEqual(tags, ["MOs", "VISp"], ...
                "Layers join their area, areas stay apart from their parent, and root is no region.");
            testCase.verifyEmpty(dorsalMap.mapBoundary.Tag);
        end

        function subtreeIsProjectedWithTheChosenMerge(testCase)
            % The options the developer scripts use for the bundled maps.
            atlasFolder = fixtures.createBrainGlobeAtlas(testCase.AtlasCache);
            options = {"RootId", 100, "BregmaUm", [500, 0, 400], "AxisLimits", [-1 1 -1 1]};

            parentMap = fovmanager.brainglobe.buildDorsalMap(atlasFolder, ...
                options{:}, LayerMerge="parentInRoot");
            unmergedMap = fovmanager.brainglobe.buildDorsalMap(atlasFolder, ...
                options{:}, LayerMerge="none");

            testCase.verifyEqual(sort(string({parentMap.mapRegions.Tag})), ["MOs", "VISp"]);
            testCase.verifyEqual(sort(string({unmergedMap.mapRegions.Tag})), ["MOs1", "VISp1"]);
            testCase.verifyEqual(parentMap.axisLimits, [-1 1 -1 1]);
            testCase.verifyTrue(parentMap.sourceInfo.bregmaIsKnown);
            testCase.verifyEqual(parentMap.sourceInfo.bregmaVoxel0Based.AP, 5);
        end

        function depthVolumeSharesTheMapFrame(testCase)
            atlasFolder = fixtures.createBrainGlobeAtlas(testCase.AtlasCache);

            dorsalMap = fovmanager.brainglobe.buildDorsalMap(atlasFolder);
            depthVolume = fovmanager.brainglobe.buildDepthVolume(atlasFolder);

            bregma = dorsalMap.sourceInfo.bregmaVoxel0Based;
            testCase.verifyEqual(depthVolume.bregmaVoxel, [bregma.AP, bregma.DV, bregma.ML]);
            testCase.verifyEqual(depthVolume.resolutionMm, dorsalMap.sourceInfo.resolutionMm);
            testCase.verifyEqual(depthVolume.volumeShape, [10, 6, 8]);
        end

        function shortStructureTableAndUnlistedIdsAreRead(testCase)
            % A structure table of a few rows, as in example_mouse_100um,
            % that does not list every id in the volume (here MOs).
            atlasFolder = fixtures.createBrainGlobeAtlas(testCase.AtlasCache);
            fileId = fopen(fullfile(atlasFolder, "structures.csv"), "w");
            fprintf(fileId, "%s\n", "acronym,id,name,structure_id_path,parent_structure_id", ...
                "VISp1,201,VISp1,/997/201/,997.0", "root,997,root,/997/,");
            fclose(fileId);

            dorsalMap = fovmanager.brainglobe.buildDorsalMap(atlasFolder);

            testCase.verifyEqual(string({dorsalMap.mapRegions.Tag}), "VISp1");
            [~, yLimits] = boundingbox(dorsalMap.mapBoundary.Shape);
            testCase.verifyGreaterThan(yLimits(2), 0.3, ...
                "The unlisted MOs voxels are part of the outline.");
        end

        function mapIsCenteredWhenBregmaIsUnknown(testCase)
            atlasFolder = fixtures.createBrainGlobeAtlas(testCase.AtlasCache);

            dorsalMap = fovmanager.brainglobe.buildDorsalMap(atlasFolder);

            testCase.verifyFalse(dorsalMap.sourceInfo.bregmaIsKnown);
            testCase.verifyEqual(dorsalMap.sourceInfo.bregmaUm, [500, 0, 400]);
            [xLimits, yLimits] = boundingbox(dorsalMap.mapBoundary.Shape);
            limits = dorsalMap.axisLimits;
            testCase.verifyLessThanOrEqual([limits(1), limits(3)], [xLimits(1), yLimits(1)]);
            testCase.verifyGreaterThanOrEqual([limits(2), limits(4)], [xLimits(2), yLimits(2)]);
        end

        function knownBregmaIsLookedUpByAtlasFamily(testCase)
            testCase.verifyEqual(fovmanager.brainglobe.getBregmaAnchor("allen_mouse_25um"), [5400, 0, 5700]);
            testCase.verifyEqual(fovmanager.brainglobe.getBregmaAnchor("allen_mouse_100um"), [5400, 0, 5700]);
            testCase.verifyEmpty(fovmanager.brainglobe.getBregmaAnchor("test_mouse_100um"));
        end

        function otherOrientationIsRejected(testCase)
            atlasFolder = fixtures.createBrainGlobeAtlas(testCase.AtlasCache, Orientation="lsa");

            testCase.verifyError(@() fovmanager.brainglobe.buildDorsalMap(atlasFolder), ...
                "fovmanager:brainglobe:UnsupportedOrientation");
        end

        function cachedAtlasIsPreparedOnceWithoutTheArchive(testCase)
            fixtures.createBrainGlobeAtlas(testCase.AtlasCache);

            mapFolder = fovmanager.brainglobe.prepareAtlas("test_mouse_100um", ...
                AtlasCacheDirectory=testCase.AtlasCache, MapCacheDirectory=testCase.MapCache);
            mapFile = dir(fullfile(mapFolder, "dorsal_map_polyshapes.mat"));
            depthFile = dir(fullfile(mapFolder, "depth_volume.mat"));
            fovmanager.brainglobe.prepareAtlas("test_mouse_100um", ...
                AtlasCacheDirectory=testCase.AtlasCache, MapCacheDirectory=testCase.MapCache);

            testCase.verifyEqual(mapFolder, fullfile(testCase.MapCache, "test_mouse_100um_v1.0"));
            testCase.verifyEqual(dir(fullfile(mapFolder, "dorsal_map_polyshapes.mat")).datenum, mapFile.datenum);
            testCase.verifyEqual(dir(fullfile(mapFolder, "depth_volume.mat")).datenum, depthFile.datenum);
            testCase.verifyEqual(fovmanager.brainglobe.listPreparedAtlases( ...
                MapCacheDirectory=testCase.MapCache), "test_mouse_100um");
        end

        function atlasShowsRegionsAndStructuresAtDepth(testCase)
            fixtures.createBrainGlobeAtlas(testCase.AtlasCache);
            atlas = testCase.createAtlas();

            testCase.verifyWarning(@() atlas.getAxisLimits(), "fovmanager:atlas:BregmaUnknown");
            testCase.verifyWarningFree(@() testCase.createAtlas().getAxisLimits(), ...
                "The warning is issued once per atlas and session.");

            [~, anteriorRegion] = atlas.getRegionAtPoint([0, 0.3]);
            [~, posteriorRegion] = atlas.getRegionAtPoint([0, -0.2]);
            testCase.verifyEqual([anteriorRegion, posteriorRegion], ["MOs", "VISp"]);

            testCase.verifyTrue(atlas.hasDepthVolume());
            testCase.verifyEqual(atlas.getRegionAtDepth([0, -0.2], 0), "VISp1");
            testCase.verifyEqual(atlas.getRegionAtDepth([0, -0.2], 0.1), "VISp1");
            testCase.verifyEqual(atlas.getRegionAtDepth([0, -0.2], 0.2), "VISp4");
            testCase.verifyEqual(atlas.getRegionAtDepth([0, 0.3], 0.3), "MOs4");
            testCase.verifyEqual(atlas.getRegionAtDepth([2, 2], 0), "n/a");
        end

        function atlasIsNamedForTheArchive(testCase)
            atlas = fovmanager.atlas.Atlas.fromName("brainglobe:allen_mouse_25um");

            testCase.verifyClass(atlas, "fovmanager.atlas.BrainGlobeAtlas");
            testCase.verifyEqual(atlas.Name, "brainglobe:allen_mouse_25um");
            testCase.verifyEqual(atlas.AtlasName, "allen_mouse_25um");
            testCase.verifyTrue(fovmanager.atlas.Atlas.isValidName("brainglobe:allen_mouse_25um"));
            testCase.verifyTrue(fovmanager.atlas.Atlas.isValidName("allen"));
            testCase.verifyFalse(fovmanager.atlas.Atlas.isValidName("brainglobe:"));
            testCase.verifyFalse(fovmanager.atlas.Atlas.isValidName("brainglobe:with space"));
        end

        function fovInfoReportsTheStructureAtItsDepth(testCase)
            fixtures.createBrainGlobeAtlas(testCase.AtlasCache);
            atlas = testCase.createAtlas();
            warningState = warning("off", "fovmanager:atlas:BregmaUnknown");
            testCase.addTeardown(@() warning(warningState));

            regions = fovmanager.atlas.getFovRegions(fovmanager.model.FieldOfView("w", ...
                Center=[0, -0.2], Outline=[-0.1 -0.3; -0.1 -0.1; 0.1 -0.1; 0.1 -0.3]), atlas);

            testCase.verifyEqual(regions.Region(1), "VISp");
            testCase.verifyEqual(atlas.getRegionAtDepth([0, -0.2], 0.25), "VISp4");
        end
    end

    methods (Access = private)
        function atlas = createAtlas(testCase)
            atlas = fovmanager.atlas.BrainGlobeAtlas("test_mouse_100um", ...
                AtlasCacheDirectory=testCase.AtlasCache, MapCacheDirectory=testCase.MapCache);
        end
    end
end
