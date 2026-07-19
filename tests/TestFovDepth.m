classdef TestFovDepth < matlab.unittest.TestCase
%TestFovDepth Verify FoV region and depth reporting against the active atlas.

    properties (Access = private)
        OriginalAtlasChoice = ''
    end

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourcePath = fullfile(repositoryRoot, "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
        end
    end

    methods (TestMethodSetup)
        function rememberAtlasChoice(testCase)
            if ispref("fovmanager", "atlasChoice")
                testCase.OriginalAtlasChoice = getpref("fovmanager", "atlasChoice");
            end
        end
    end

    methods (TestMethodTeardown)
        function restoreAtlasChoice(testCase)
            if ~isempty(testCase.OriginalAtlasChoice)
                setpref("fovmanager", "atlasChoice", testCase.OriginalAtlasChoice)
            end
        end
    end

    methods (Test)
        function depthAwareStructureIsReportedForVolumeAtlas(testCase)
            setpref("fovmanager", "atlasChoice", "allen")
            fov = TestFovDepth.makeFov([2.5, -3.5], 400);

            infoText = fov.getInfoText();

            testCase.verifySubstring(infoText, "Fov Region: VISp");
            testCase.verifySubstring(infoText, "Fov Depth: 400 um");
            testCase.verifySubstring(infoText, "Structure at depth: VISp4");
        end

        function depthStructureIsOmittedWithoutVolume(testCase)
            setpref("fovmanager", "atlasChoice", "paxinos")
            fov = TestFovDepth.makeFov([2.5, -3.5], 400);

            infoText = fov.getInfoText();

            testCase.verifySubstring(infoText, "Fov Depth: 400 um");
            testCase.verifyEmpty(strfind(infoText, 'Structure at depth')); %#ok<STREMP>
        end

        function regionFollowsTheActiveAtlas(testCase)
            fov = TestFovDepth.makeFov([2.5, -3.5], []);

            setpref("fovmanager", "atlasChoice", "allen")
            testCase.verifySubstring(fov.getInfoText(), "Fov Region: VISp");

            setpref("fovmanager", "atlasChoice", "paxinos")
            testCase.verifySubstring(fov.getInfoText(), "Fov Region: V1");
        end

        function missingDepthOmitsDepthLines(testCase)
            setpref("fovmanager", "atlasChoice", "allen")
            fov = TestFovDepth.makeFov([2.5, -3.5], []);

            infoText = fov.getInfoText();

            testCase.verifyEmpty(strfind(infoText, 'Fov Depth')); %#ok<STREMP>
            testCase.verifyEmpty(strfind(infoText, 'Structure at depth')); %#ok<STREMP>
        end
    end

    methods (Static, Access = private)
        function fov = makeFov(centerPoint, depthInMicron)
        %makeFov Build a FoV from a struct, which skips all plotting.
            S = struct("center", centerPoint, "shape", "square", ...
                "depth", depthInMicron);
            fov = fovmanager.mapobject.FoV(S);
        end
    end
end
