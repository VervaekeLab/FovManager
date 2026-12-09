classdef TestCoreServices < matlab.unittest.TestCase

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourcePath = fullfile(repositoryRoot, "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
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

        function roiArrayIsReadFromMatFile(testCase)
            filePath = testCase.saveTemporaryMatFile( ...
                struct("roiArray", struct("center", {[1, 2], [3, 4]})));

            roiArray = fovmanager.fileio.getrois(filePath);

            testCase.verifyEqual(numel(roiArray), 2);
            testCase.verifyEqual(roiArray(2).center, [3, 4]);
        end

        function sDataLayoutMatFileRaisesMissingRoiArray(testCase)
            sData = struct("imdata", struct("roiArray", struct("center", [1, 2])));
            filePath = testCase.saveTemporaryMatFile(struct("sData", sData));

            testCase.verifyError(@() fovmanager.fileio.getrois(filePath), ...
                "fovmanager:fileio:MissingRoiArray");
        end

        function matFileWithOtherExtensionIsRead(testCase)
            matFilePath = testCase.saveTemporaryMatFile( ...
                struct("roiArray", struct("center", [1, 2])));
            filePath = replace(matFilePath, ".mat", ".roi");
            movefile(matFilePath, filePath)

            roiArray = fovmanager.fileio.getrois(filePath);

            testCase.verifyEqual(roiArray.center, [1, 2]);
        end

        function sessionRoisAreReadThroughDataLoader(testCase)
            fovmanager.fileio.setDataLoader(@TestCoreServices.echoRequest);

            roiArray = fovmanager.fileio.getrois("session-1");

            testCase.verifyEqual(roiArray, "session-1/roiArray");
        end

        function missingFilePathIsPassedToDataLoader(testCase)
            fovmanager.fileio.setDataLoader(@TestCoreServices.echoRequest);
            folderFixture = testCase.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture);
            filePath = string(fullfile(folderFixture.Folder, "missing.mat"));

            roiArray = fovmanager.fileio.getrois(filePath);

            testCase.verifyEqual(roiArray, filePath + "/roiArray");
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

    methods (Access = private)
        function filePath = saveTemporaryMatFile(testCase, variables)
            folderFixture = testCase.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture);
            filePath = fullfile(folderFixture.Folder, "rois.mat");
            save(filePath, "-struct", "variables")
        end
    end

    methods (Static, Access = private)
        function data = echoRequest(sessionID, requestedNames)
            % Returns, for each requested name, the session ID and the
            % name, so a test sees what the loader was called with.
            data = struct();
            for name = requestedNames
                data.(name) = sessionID + "/" + name;
            end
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
