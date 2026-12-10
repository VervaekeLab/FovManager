classdef TestFovRegionNames < matlab.unittest.TestCase
%TestFovRegionNames Verify the region names of a FoV on the Paxinos map.

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourcePath = fullfile(repositoryRoot, "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
        end
    end

    methods (Test)
        function fovOnTheMidlineNamesEachAreaOnce(testCase)
            % RSCa and M2 are each one region per hemisphere of the
            % Paxinos map, and this FoV covers all four.
            regionNames = testCase.namesOfSquareFovAt([0, -1]);

            testCase.verifyEqual(regionNames, ["RSCa", "M2"]);
        end

        function fovOverTwoAreasNamesBoth(testCase)
            regionNames = testCase.namesOfSquareFovAt([1.5, -2]);

            testCase.verifyEqual(regionNames, ["mPPC", "S1Tr"]);
        end

        function fovOutsideEveryRegionHasNoName(testCase)
            regionNames = testCase.namesOfSquareFovAt([5.5, 6]);

            testCase.verifyEmpty(regionNames);
        end
    end

    methods (Access = private)
        function regionNames = namesOfSquareFovAt(~, center)
        %namesOfSquareFovAt Region names of a 1 mm square FoV at [ML, AP] in mm.
            fovEdge = [-1 1; -1 -1; 1 -1; 1 1]/2 + center;
            atlas = fovmanager.atlas.Atlas.fromName("paxinos");

            regionNames = fovmanager.App.getFovRegionNames(fovEdge, atlas);
        end
    end
end
