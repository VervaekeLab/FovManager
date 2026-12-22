classdef (SharedTestFixtures = {fixtures.SourcePathFixture}) TestQueryApi < matlab.unittest.TestCase
%TestQueryApi Verify the query API on the inventory and the deprecated App methods.

    properties (Access = private)
        TemporaryFolder (1,1) string = ""
    end

    methods (TestClassSetup)
        function addUiMechanics(testCase)
            uimPath = TestQueryApi.findUiMechanics();
            if uimPath ~= ""
                testCase.applyFixture(matlab.unittest.fixtures.PathFixture(uimPath));
            end
        end
    end

    methods (TestMethodSetup)
        function useDefaultPreferences(testCase)
            testCase.applyFixture(fixtures.PreferencesFixture());
            folderFixture = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            testCase.TemporaryFolder = folderFixture.Folder;

            % Each deprecated method warns once per session; start over.
            clear("fovmanager.internal.warnDeprecated")
        end
    end

    methods (Test)
        function defaultInventoryIsLoaded(testCase)
            filePath = testCase.saveExampleInventory("default.mat");
            fovmanager.setpref(DefaultInventoryFile=filePath)

            inventory = fovmanager.Inventory.loadDefault();

            testCase.verifyEqual(numel(inventory.Subjects), 2);
            testCase.verifyEqual(inventory.FilePath, filePath);
        end

        function missingDefaultInventoryRaisesClearError(testCase)
            testCase.verifyError(@() fovmanager.Inventory.loadDefault(), ...
                "fovmanager:Inventory:NoDefaultInventory");
        end

        function roiCentersAreScaledToTheFieldOfView(testCase)
            fov = fovmanager.model.FieldOfView("w", Center=[2, -3], Outline=[1.5 -3.5; 2.5 -2.5]);

            coordinates = fov.getRoiMapCoordinates([0 0; 128 128; 256 0], [256, 256]);

            testCase.verifyEqual(coordinates, [1.5 -3.5; 2 -3; 2.5 -3.5], "AbsTol", 1e-12);
        end

        function roiCentersAreMirroredThenRotatedClockwise(testCase)
            fov = fovmanager.model.FieldOfView("w", Center=[0, 0], Outline=[-0.5 -0.5; 0.5 0.5], ...
                Orientation=fovmanager.model.Orientation(FlipHorizontal=true, RotationAngle=90));

            % A point right of the image center goes left when mirrored,
            % and up when then turned clockwise by 90 degrees.
            coordinates = fov.getRoiMapCoordinates([256 128], [256, 256]);

            testCase.verifyEqual(coordinates, [0, 0.5], "AbsTol", 1e-12);
        end

        function mapOutlineIsRotatedClockwise(testCase)
            fov = fovmanager.model.FieldOfView("w", Center=[0, 0], Outline=[1 0; 0 0], ...
                Orientation=fovmanager.model.Orientation(RotationAngle=90));

            testCase.verifyEqual(fov.getMapOutline(), [0 -1; 0 0], "AbsTol", 1e-12);
        end

        function fovRegionsAreSortedByOverlap(testCase)
            atlas = fovmanager.atlas.Atlas.fromName("paxinos");
            fov = fovmanager.model.FieldOfView("w", Center=[2.5, -3.5], ...
                Outline=[2.4 -3.6; 2.4 -3.4; 2.6 -3.4; 2.6 -3.6]);

            regions = fovmanager.atlas.getFovRegions(fov, atlas);

            testCase.verifyEqual(regions.Region(1), "V1");
            testCase.verifyTrue(issorted(regions.Overlap, "descend"));
            testCase.verifyLessThanOrEqual(sum(regions.Overlap), 1 + 1e-9);
            testCase.verifyGreaterThan(regions.Overlap(1), 0.5);
        end

        function regionOnBothSidesOfTheMidlineIsListedOnce(testCase)
            % The Paxinos map has one RSCa and one M2 per hemisphere, and
            % this FoV covers equal parts of both hemispheres.
            atlas = fovmanager.atlas.Atlas.fromName("paxinos");
            fov = fovmanager.model.FieldOfView("w", Center=[0, -1], ...
                Outline=[-0.5 -1.5; -0.5 -0.5; 0.5 -0.5; 0.5 -1.5]);

            regions = fovmanager.atlas.getFovRegions(fov, atlas);

            testCase.verifyEqual(regions.Region(1:2), ["RSCa"; "M2"]);
            testCase.verifyEqual(unique(regions.Region, "stable"), regions.Region);
            testCase.verifyGreaterThan(sum(regions.Overlap(1:2)), 0.5);
        end

        function fovOutsideTheMapHasNoRegions(testCase)
            fov = fovmanager.model.FieldOfView("w", Center=[50, 50], ...
                Outline=[49.9 49.9; 49.9 50.1; 50.1 50.1; 50.1 49.9]);

            regions = fovmanager.atlas.getFovRegions(fov, fovmanager.atlas.Atlas.fromName("paxinos"));

            testCase.verifyEmpty(regions);
        end

        function inventoryConvertsBackToTheEarlierStruct(testCase)
            fovDb = fixtures.createVersionOneDatabase();
            inventory = fovmanager.internal.readInventoryV1(fovDb);

            converted = fovmanager.internal.inventoryToVersionOneStruct(inventory);

            testCase.verifyEqual({converted.MouseId}, {fovDb.MouseId});
            testCase.verifyEqual({converted.HeadbarLabel}, {fovDb.HeadbarLabel});
            for i = 1:numel(fovDb)
                original = fovDb(i).Windows.fovArray;
                fov = converted(i).Windows.fovArray;
                testCase.verifyEqual(converted(i).Windows.center, fovDb(i).Windows.center);
                testCase.verifyEqual(converted(i).Windows.edge, fovDb(i).Windows.edge);
                testCase.verifyEqual(fov.center, original.center);
                testCase.verifyEqual(fov.edge, original.edge);
                testCase.verifyEqual(fov.image, original.image);
                testCase.verifyEqual(fov.currentSession, original.currentSession);
                testCase.verifyEqual({fov.listOfSessions.sessionID}, {original.listOfSessions.sessionID});
                testCase.verifyEqual({fov.listOfSessions.nRois}, {original.listOfSessions.nRois});
                testCase.verifyEqual({fov.listOfSessions.fovImage}, {original.listOfSessions.fovImage});
            end
        end

        function deprecatedQueriesReadAnInventoryOfEitherFormat(testCase)
            versionTwoPath = testCase.saveExampleInventory("current.mat");
            versionOnePath = fullfile(testCase.TemporaryFolder, "earlier.mat");
            fovDb = fixtures.createVersionOneDatabase();
            save(versionOnePath, "fovDb")
            warningState = warning("off", "fovmanager:deprecated:findFovFromSession");
            testCase.addTeardown(@() warning(warningState));

            for filePath = [versionTwoPath, string(versionOnePath)]
                fovmanager.setpref(DefaultInventoryFile=filePath)
                fov = fovmanager.App.findFovFromSession('m1234-20240131-01');
                testCase.verifyEqual(fov.center, [2.2, -3.1], filePath);
            end
        end

        function deprecatedQueryWarnsOncePerSession(testCase)
            fovmanager.setpref(DefaultInventoryFile=testCase.saveExampleInventory("current.mat"))

            fovCenter = testCase.verifyWarning(@() fovmanager.App.getFovCenter('m1234-20240131-01'), ...
                "fovmanager:deprecated:getFovCenter");
            testCase.verifyEqual(fovCenter, [2.2, -3.1]);

            testCase.verifyWarningFree(@() fovmanager.App.getFovCenter('m1234-20240131-01'));
        end
    end

    methods (Access = private)
        function filePath = saveExampleInventory(testCase, fileName)
            filePath = string(fullfile(testCase.TemporaryFolder, fileName));
            inventory = fovmanager.internal.readInventoryV1(fixtures.createVersionOneDatabase());
            inventory.save(filePath);
        end
    end

    methods (Static, Access = private)
        function folderPath = findUiMechanics()
        %findUiMechanics The folder of ui-mechanics-matlab's uim namespace, if on the path
        %   The deprecated App methods use uim.utility functions.
            folderPath = "";
            uimFile = which("uim.utility.range");
            if uimFile ~= ""
                folderPath = string(fileparts(fileparts(fileparts(uimFile))));
            end
        end
    end
end
