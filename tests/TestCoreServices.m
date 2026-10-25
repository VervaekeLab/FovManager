classdef TestCoreServices < matlab.unittest.TestCase

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            testFolder = fileparts(mfilename("fullpath"));
            sourcePath = fullfile(fileparts(testFolder), "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(testFolder));
        end
    end

    methods (TestMethodSetup)
        function useDefaultPreferences(testCase)
            % The setup file selected in the preferences can name a data
            % loader.
            testCase.applyFixture(fixtures.PreferencesFixture());
        end
    end

    methods (TestMethodTeardown)
        function clearDataLoader(~)
            if isappdata(groot, "fovmanagerDataLoader")
                rmappdata(groot, "fovmanagerDataLoader")
            end
        end
    end

    methods (Test)
        function configuredDataLoaderProvidesRequestedData(testCase)
            fovmanager.fileio.setDataLoader(@TestCoreServices.loadSessionData);

            data = fovmanager.fileio.getdata("session-1", ...
                ["roiArray", "fovDepth"]);

            testCase.verifyEqual(data.roiArray, 1);
            testCase.verifyEqual(data.fovDepth, 2);
        end

        function unconfiguredDataLoaderRaisesClearError(testCase)
            testCase.verifyError(@() fovmanager.fileio.getdata("session-1", "roiArray"), ...
                "fovmanager:fileio:DataLoaderNotConfigured");
        end

        function dataLoaderNamedInSetupFileIsUsed(testCase)
            TestCoreServices.selectSetupFile(testCase, ...
                '{"SchemaVersion": 1, "DataLoader": "fixtures.loadExampleSessionData"}');

            data = fovmanager.fileio.getdata("session-1", ["roiArray", "fovDepth"]);

            testCase.verifyEqual(data.sessionID, "session-1");
            testCase.verifyEqual(data.roiArray, "roiArray");
        end

        function configuredDataLoaderTakesPrecedenceOverSetupFile(testCase)
            TestCoreServices.selectSetupFile(testCase, ...
                '{"SchemaVersion": 1, "DataLoader": "fixtures.loadExampleSessionData"}');
            fovmanager.fileio.setDataLoader(@TestCoreServices.loadSessionData);

            data = fovmanager.fileio.getdata("session-1", "roiArray");

            testCase.verifyEqual(data.roiArray, 1);
        end

        function missingDataLoaderFunctionRaisesClearError(testCase)
            TestCoreServices.selectSetupFile(testCase, ...
                '{"SchemaVersion": 1, "DataLoader": "nosuchnamespace.loadSessionData"}');

            testCase.verifyError(@() fovmanager.fileio.getdata("session-1", "roiArray"), ...
                "fovmanager:fileio:DataLoaderNotFound");
        end

        function bundledAtlasOpens(testCase)
            hFigure = fovmanager.view.openAtlas("paxinos", "Visibility", "invisible");
            testCase.addTeardown(@deleteValid, hFigure);

            testCase.verifyNotEmpty(findall(hFigure, "Type", "axes"));
        end

        function displayLabelsAreGeneratedLocally(testCase)
            label = fovmanager.utility.varname2label("fovmanager.mapobject.CranialWindow");

            testCase.verifyEqual(label, "Cranial Window");
        end
    end

    methods (Static, Access = private)
        function selectSetupFile(testCase, fileText)
            folderFixture = testCase.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture);
            filePath = fullfile(folderFixture.Folder, "setup.json");
            fileId = fopen(filePath, "w");
            fprintf(fileId, "%s", fileText);
            fclose(fileId);
            fovmanager.setpref(SetupFile=filePath)
        end

        function data = loadSessionData(sessionID, requestedNames)
            arguments
                sessionID (1,1) string
                requestedNames (1,:) string
            end

            data = struct( ...
                "roiArray", 1, ...
                "fovDepth", 2, ...
                "fovImage", 3, ...
                "sessionID", sessionID, ...
                "requestedNames", requestedNames);
        end
    end
end

function deleteValid(object)
    arguments
        object
    end

    if ~isempty(object) && all(isvalid(object))
        delete(object)
    end
end
