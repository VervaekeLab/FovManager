classdef (SharedTestFixtures = {fixtures.SourcePathFixture}) TestFovDepth < matlab.unittest.TestCase
%TestFovDepth Verify FoV region and depth reporting against the active atlas.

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
        %makeFov A FoV drawn in an invisible figure, which closes with the FoV
            if isempty(depthInMicron)
                depthInMicron = NaN;
            end
            record = fovmanager.model.FieldOfView("window-1", Center=centerPoint, ...
                Outline=centerPoint + [-0.1 -0.1; -0.1 0.1; 0.1 0.1; 0.1 -0.1], ...
                DepthUm=depthInMicron);

            hFigure = figure("Visible", "off");
            fov = fovmanager.mapobject.FoV(axes(hFigure), record);
            addlistener(fov, "ObjectBeingDestroyed", @(~, ~) close(hFigure));
        end
    end
end
