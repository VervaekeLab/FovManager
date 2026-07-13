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
