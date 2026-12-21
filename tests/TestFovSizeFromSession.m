classdef TestFovSizeFromSession < matlab.unittest.TestCase
%TestFovSizeFromSession Verify the FoV size read from a session's data.

    properties (Constant, Access = private)
        % Name of the groot application data in which
        % fovmanager.fileio.setDataLoader stores the loader.
        LoaderDataName = "fovmanagerDataLoader"
    end

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourcePath = fullfile(repositoryRoot, "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
        end
    end

    methods (TestMethodSetup)
        function startWithoutDataLoader(testCase)
            % The loader is state of the MATLAB session, so the one that
            % is configured when a test starts is set again when it ends.
            loaderDataName = testCase.LoaderDataName;
            if isappdata(groot, loaderDataName)
                originalLoader = getappdata(groot, loaderDataName);
                testCase.addTeardown(@fovmanager.fileio.setDataLoader, originalLoader);
                rmappdata(groot, loaderDataName)
            else
                testCase.addTeardown(@removeAppDataIfSet, loaderDataName);
            end
        end
    end

    methods (Test)
        function scalarSizeIsConvertedToMicrometers(testCase)
            fovmanager.fileio.setDataLoader(@(~, ~) struct("fovSize", 0.5));

            fovSize = fovmanager.mapobject.FoV.readSizeFromSession("session-1");

            testCase.verifyEqual(fovSize, 500, AbsTol=1e-9);
        end

        function widthAndHeightAreConvertedToMicrometers(testCase)
            fovmanager.fileio.setDataLoader(@(~, ~) struct("fovSize", [0.5, 0.4]));

            fovSize = fovmanager.mapobject.FoV.readSizeFromSession("session-1");

            testCase.verifyEqual(fovSize, [500, 400], AbsTol=1e-9);
        end

        function emptySizeRaisesError(testCase)
            fovmanager.fileio.setDataLoader(@(~, ~) struct("fovSize", []));

            testCase.verifyError( ...
                @() fovmanager.mapobject.FoV.readSizeFromSession("session-1"), ...
                "fovmanager:mapobject:EmptyFovSize");
        end

        function missingDataLoaderRaisesError(testCase)
            testCase.verifyError( ...
                @() fovmanager.mapobject.FoV.readSizeFromSession("session-1"), ...
                "fovmanager:fileio:DataLoaderNotConfigured");
        end
    end
end

function removeAppDataIfSet(dataName)
    if isappdata(groot, dataName)
        rmappdata(groot, dataName)
    end
end
