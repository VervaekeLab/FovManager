classdef TestInventoryFile < matlab.unittest.TestCase
%TestInventoryFile Verify saving and loading inventories, and reading earlier files.

    properties (Access = private)
        TemporaryFolder (1,1) string = ""
    end

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourcePath = fullfile(repositoryRoot, "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
        end
    end

    methods (TestMethodSetup)
        function createTemporaryFolder(testCase)
            folderFixture = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            testCase.TemporaryFolder = folderFixture.Folder;
        end
    end

    methods (Test)
        function savedInventoryIsLoadedUnchanged(testCase)
            inventory = TestInventoryFile.createExampleInventory();
            filePath = fullfile(testCase.TemporaryFolder, "inventory.mat");

            inventory.save(filePath);
            loaded = fovmanager.Inventory.load(filePath);

            testCase.verifyEqual(loaded.FilePath, string(filePath));
            testCase.verifyEqual(loaded.FileFormatVersion, 2);
            for collectionName = fovmanager.Inventory.CollectionNames
                testCase.verifyEqual(numel(loaded.(collectionName)), ...
                    numel(inventory.(collectionName)), collectionName);
                testCase.verifyEqual(fovmanager.internal.inventoryToFileData(loaded).(collectionName), ...
                    fovmanager.internal.inventoryToFileData(inventory).(collectionName), collectionName);
            end
        end

        function emptyInventoryIsSavedAndLoaded(testCase)
            filePath = fullfile(testCase.TemporaryFolder, "empty.mat");

            fovmanager.Inventory().save(filePath);
            loaded = fovmanager.Inventory.load(filePath);

            testCase.verifyEmpty(loaded.Subjects);
            testCase.verifyEmpty(loaded.Sessions);
        end

        function versionOneFileIsNotOverwrittenUnlessAsked(testCase)
            filePath = fullfile(testCase.TemporaryFolder, "old.mat");
            fovDb = TestInventoryFile.createVersionOneDatabase();
            save(filePath, "fovDb")
            inventory = fovmanager.Inventory.load(filePath);

            testCase.verifyError(@() inventory.save(filePath), ...
                "fovmanager:Inventory:WouldOverwriteVersion1");
            testCase.verifyTrue(ismember("fovDb", string({whos("-file", filePath).name})));

            inventory.save(filePath, OverwriteVersion1=true);
            testCase.verifyEqual(fovmanager.Inventory.load(filePath).FileFormatVersion, 2);
        end

        function otherFilesAreRejected(testCase)
            filePath = fullfile(testCase.TemporaryFolder, "other.mat");
            x = 1;
            save(filePath, "x")
            testCase.verifyError(@() fovmanager.Inventory.load(filePath), ...
                "fovmanager:Inventory:NotAnInventoryFile");

            fovInventory = struct("FormatVersion", 3);
            save(filePath, "fovInventory")
            testCase.verifyError(@() fovmanager.Inventory.load(filePath), ...
                "fovmanager:Inventory:UnsupportedFormatVersion");
        end

        function versionOneDatabaseIsConverted(testCase)
            fovDb = TestInventoryFile.createVersionOneDatabase();

            inventory = fovmanager.internal.readInventoryV1(fovDb);

            testCase.verifyEqual([inventory.Subjects.SubjectId], ["1234", "567"]);
            testCase.verifyEqual([inventory.Subjects.Label], ["HB-7", ""]);
            testCase.verifyEqual(numel(inventory.Windows), 2);
            testCase.verifyEqual(numel(inventory.Fovs), 2);
            testCase.verifyEqual(numel(inventory.Sessions), 3);

            window = inventory.getWindows("1234");
            testCase.verifyEqual(window.Shape, "Round 2.5mm");
            testCase.verifyEqual(window.Center, [2, -3]);
            testCase.verifyEqual(window.SurfaceImage, uint8(ones(4, 4, 3)));
            testCase.verifyEqual(window.SurfaceImageMask, true(4));

            fov = inventory.getFovs(window.WindowId);
            testCase.verifyEqual(fov.Center, [2.2, -3.1]);
            testCase.verifyEqual(fov.Orientation.RotationAngle, -90);
            testCase.verifyEqual(fov.DisplayedSessionId, "m1234-20240131-01");
            testCase.verifyEqual(fov.DepthUm, 250);

            session = inventory.findSession("m1234-20240131-01");
            testCase.verifyEqual(session.RoiCount, 42);
            testCase.verifyEqual(session.DepthUm, 250);
            testCase.verifyEqual(inventory.findSession("m1234-20240201-01").DepthUm, NaN);
        end

        function fovImageEqualToItsSessionImageIsStoredOnce(testCase)
            fovDb = TestInventoryFile.createVersionOneDatabase();

            inventory = fovmanager.internal.readInventoryV1(fovDb);

            fovs = inventory.Fovs;
            testCase.verifyEmpty(fovs(1).Image, ...
                "The image of the current session is kept only in the session.");
            testCase.verifyEqual(inventory.getFovImage(fovs(1)), uint8(magic(4)));
            testCase.verifyEqual(fovs(2).Image, uint8(eye(4)), ...
                "An image that is no session's is kept in the FoV.");
        end

        function sessionInSeveralMiceIsKeptAndReported(testCase)
            fovDb = TestInventoryFile.createVersionOneDatabase();
            fovDb(2).Windows.fovArray.listOfSessions(end+1) = ...
                fovDb(1).Windows.fovArray.listOfSessions(1);

            inventory = testCase.verifyWarning( ...
                @() fovmanager.internal.readInventoryV1(fovDb), ...
                "fovmanager:Inventory:SessionInSeveralSubjects");

            [~, ~, ~, subjects] = inventory.findSession("m1234-20240131-01");
            testCase.verifyEqual([subjects.SubjectId], ["1234", "567"]);
        end

        function sessionListedTwiceInAFovIsKeptOnce(testCase)
            fovDb = TestInventoryFile.createVersionOneDatabase();
            sessions = fovDb(1).Windows.fovArray.listOfSessions;
            fovDb(1).Windows.fovArray.listOfSessions = [sessions, sessions(1)];

            inventory = testCase.verifyWarning( ...
                @() fovmanager.internal.readInventoryV1(fovDb), ...
                "fovmanager:Inventory:DuplicateSessionInFov");

            testCase.verifyEqual(numel(inventory.findSession("m1234-20240131-01")), 1);
        end

        function olderFieldNamesAndFormsAreRead(testCase)
            fovDb = TestInventoryFile.createVersionOneDatabase();
            fovDb = rmfield(fovDb, ["HeadbarLabel", "Annotations"]);
            window = fovDb(1).Windows;
            window.brainSurfaceImage = window.image;
            window.brainSurfaceAlpha = window.brainSurfaceAlphaMap;
            window = rmfield(window, ["image", "brainSurfaceAlphaMap"]);
            window.fovArray.listOfSessions = {'m1234-20240131-01', 'm1234-20240201-01'};
            window.fovArray.fovImage = window.fovArray.image;
            window.fovArray = rmfield(window.fovArray, "image");
            fovDb(1).Windows = window;

            inventory = fovmanager.internal.readInventoryV1(fovDb);

            readWindow = inventory.getWindows("1234");
            testCase.verifyEqual(readWindow.SurfaceImage, uint8(ones(4, 4, 3)));
            testCase.verifyEqual(readWindow.SurfaceImageMask, true(4));
            testCase.verifyEqual(numel(inventory.getSessions(inventory.Fovs(1).FovId)), 2);
            testCase.verifyEqual(inventory.Fovs(1).Image, uint8(magic(4)));
            testCase.verifyEqual(inventory.Subjects(1).Label, "");
        end

        function injectionsAndAnnotationsAreConverted(testCase)
            fovDb = TestInventoryFile.createVersionOneDatabase();
            fovDb(1).Injections = struct("name", 'AAV-GCaMP', "color", 'r', "spread", 200, ...
                "volume", 100, "depth", '300', "center", [1, -1], "shape", 'sphere', ...
                "edge", zeros(0, 2), "image", [], "alpha", [], ...
                "orientation", struct("isMirroredX", 0, "isMirroredY", 0, "theta", 0));
            fovDb(1).Annotations = struct("name", 'V1 border', "color", 'k', "radius", 300, ...
                "center", [0.5, -2], "shape", 'circle', "edge", [0 0; 1 0; 1 1], ...
                "image", [], "alpha", [], ...
                "orientation", struct("isMirroredX", 0, "isMirroredY", 0, "theta", 30));

            inventory = fovmanager.internal.readInventoryV1(fovDb);

            injection = inventory.getInjections("1234");
            testCase.verifyEqual(injection.Substance, "AAV-GCaMP");
            testCase.verifyEqual(injection.DepthUm, 300);
            testCase.verifyEqual([injection.VolumeNl, injection.SpreadUm], [100, 200]);
            annotation = inventory.getAnnotations("1234");
            testCase.verifyEqual(annotation.Name, "V1 border");
            testCase.verifyEqual(annotation.Outline, [0 0; 1 0; 1 1]);
            testCase.verifyEqual(annotation.Orientation.RotationAngle, 30);
        end

        function textThatIsNotANumberIsReported(testCase)
            fovDb = TestInventoryFile.createVersionOneDatabase();
            fovDb(1).Injections = struct("name", 'AAV', "color", 'r', "spread", 200, ...
                "volume", 100, "depth", 'deep', "center", [1, -1]);

            inventory = testCase.verifyWarning( ...
                @() fovmanager.internal.readInventoryV1(fovDb), ...
                "fovmanager:Inventory:InvalidLegacyValue");

            testCase.verifyEqual(inventory.Injections.DepthUm, NaN);
        end

        function numericMouseIdBecomesText(testCase)
            fovDb = TestInventoryFile.createVersionOneDatabase();
            fovDb(2).MouseId = 567;

            inventory = fovmanager.internal.readInventoryV1(fovDb);

            testCase.verifyEqual(inventory.Subjects(2).SubjectId, "567");
        end

        function duplicateMouseIdIsRejected(testCase)
            fovDb = TestInventoryFile.createVersionOneDatabase();
            fovDb(2).MouseId = fovDb(1).MouseId;

            testCase.verifyError(@() fovmanager.internal.readInventoryV1(fovDb), ...
                "fovmanager:Inventory:DuplicateId");
        end
    end

    methods (Static, Access = private)
        function inventory = createExampleInventory()
        %createExampleInventory An inventory with a record of every kind
            inventory = fovmanager.Inventory();
            inventory.add(fovmanager.model.Subject("1234", Label="HB-7"));
            window = inventory.add(fovmanager.model.CranialWindow("1234", Shape="Round 2.5mm", ...
                Center=[2, -3], Outline=[1 -3; 2 -2; 3 -3], ...
                Orientation=fovmanager.model.Orientation(FlipVertical=true, RotationAngle=-90), ...
                SurfaceImage=uint8(ones(4, 4, 3)), SurfaceImageMask=true(4)));
            fov = inventory.add(fovmanager.model.FieldOfView(window.WindowId, ...
                Center=[2.2, -3.1], Outline=[2 -3; 2.4 -3; 2.4 -3.2], DisplayedSessionId="s1"));
            inventory.add(fovmanager.model.ImagingSession("s1", fov.FovId, DepthUm=250, ...
                RoiCount=42, Image=uint8(magic(4))));
            inventory.add(fovmanager.model.ImagingSession("s2", fov.FovId));
            inventory.add(fovmanager.model.InjectionSite("1234", Substance="AAV", ...
                Color=[1, 0, 0], Center=[1, -1], VolumeNl=100, DepthUm=300, SpreadUm=200));
            inventory.add(fovmanager.model.Annotation("1234", Name="note", AlwaysShow=true));
        end

        function fovDb = createVersionOneDatabase()
        %createVersionOneDatabase Two mice saved the way earlier versions saved them
            orientation = struct("isMirroredX", 0, "isMirroredY", 0, "theta", -90);
            sessions = struct("sessionID", {'m1234-20240131-01', 'm1234-20240201-01'}, ...
                "nRois", {42, []}, "depth", {250, []}, "fovImage", {uint8(magic(4)), uint8(eye(4) * 2)});
            fov = struct("alpha", [], "center", [2.2, -3.1], "currentSession", 'm1234-20240131-01', ...
                "depth", [240, 260], "edge", [2 -3; 2.4 -3; 2.4 -3.2; 2 -3.2], "image", uint8(magic(4)), ...
                "listOfSessions", sessions, "nRois", 42, "orientation", orientation, "shape", 'square');
            window = struct("alpha", [], "brainSurfaceAlphaMap", true(4), "center", [2, -3], ...
                "edge", [1 -3; 2 -2; 3 -3], "image", uint8(ones(4, 4, 3)), ...
                "orientation", orientation, "shape", 'Round 2.5mm', "fovArray", fov);

            secondFov = fov;
            secondFov.currentSession = 'm0567-20240305-01';
            secondFov.image = uint8(eye(4));
            secondFov.depth = [];
            secondFov.listOfSessions = struct("sessionID", 'm0567-20240305-01', "nRois", 10, ...
                "depth", 100, "fovImage", uint8(magic(4) + 1));
            secondWindow = window;
            secondWindow.shape = 'Trapezoidal 3x5mm';
            secondWindow.fovArray = secondFov;

            fovDb = struct("MouseId", {'1234', '567'}, "HeadbarLabel", {'HB-7', ''}, ...
                "Windows", {window, secondWindow}, "Injections", {struct.empty, struct.empty}, ...
                "Annotations", {struct.empty, struct.empty});
        end
    end
end
