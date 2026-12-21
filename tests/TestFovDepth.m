classdef TestFovDepth < matlab.unittest.TestCase
%TestFovDepth Verify FoV region and depth reporting against the active atlas.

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
            testCase.applyFixture(fixtures.PreferencesFixture());
        end
    end

    methods (Test)
        function depthAwareStructureIsReportedForVolumeAtlas(testCase)
            fovmanager.setpref(Atlas="allen")
            fov = TestFovDepth.makeFov([2.5, -3.5], 400);

            infoText = fov.getInfoText();

            testCase.verifySubstring(infoText, "Fov Region: VISp");
            testCase.verifySubstring(infoText, "Fov Depth: 400 um");
            testCase.verifySubstring(infoText, "Structure at depth: VISp4");
        end

        function depthStructureIsOmittedWithoutVolume(testCase)
            fovmanager.setpref(Atlas="paxinos")
            fov = TestFovDepth.makeFov([2.5, -3.5], 400);

            infoText = fov.getInfoText();

            testCase.verifySubstring(infoText, "Fov Depth: 400 um");
            testCase.verifyEmpty(strfind(infoText, 'Structure at depth')); %#ok<STREMP>
        end

        function regionFollowsTheActiveAtlas(testCase)
            fov = TestFovDepth.makeFov([2.5, -3.5], []);

            fovmanager.setpref(Atlas="allen")
            testCase.verifySubstring(fov.getInfoText(), "Fov Region: VISp");

            fovmanager.setpref(Atlas="paxinos")
            testCase.verifySubstring(fov.getInfoText(), "Fov Region: V1");
        end

        function missingDepthOmitsDepthLines(testCase)
            fovmanager.setpref(Atlas="allen")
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
