classdef (SharedTestFixtures = {fixtures.SourcePathFixture}) TestLegacyPreferences < matlab.unittest.TestCase
%TestLegacyPreferences Verify the import of preferences saved with getpref.

    properties (Constant, Access = private)
        LegacyGroupName = "fovmanager"
    end

    methods (TestMethodSetup)
        function startWithoutSavedValues(testCase)
            testCase.applyFixture(fixtures.PreferencesFixture());
            testCase.applyFixture(fixtures.LegacyPreferencesFixture());
        end
    end

    methods (Test)
        function changedValuesAreImported(testCase)
            legacySettings = TestLegacyPreferences.getLegacyDefaultSettings();
            legacySettings.hemisphereToLabel = 'left';
            legacySettings.showInjections = false;
            legacySettings.defaultFilePath = '/data/inventory.mat';
            TestLegacyPreferences.saveLegacyPreferences( ...
                atlasChoice='allen', appearance='dark', settings=legacySettings, ...
                figureLocation=[10, 20], recentFiles={'/data/inventory.mat'; ''});

            importedNames = fovmanager.internal.importLegacyPreferences();

            testCase.verifyEqual(sort(importedNames), sort(["Atlas", "Appearance", ...
                "LabelHemisphere", "ShowInjections", "DefaultInventoryFile", ...
                "FigureLocation", "RecentInventoryFiles"]));

            preferences = fovmanager.getpref();
            testCase.verifyEqual(preferences.Atlas, "allen");
            testCase.verifyEqual(preferences.Appearance, "dark");
            testCase.verifyEqual(preferences.LabelHemisphere, "left");
            testCase.verifyFalse(preferences.ShowInjections);
            testCase.verifyEqual(preferences.DefaultInventoryFile, "/data/inventory.mat");
            testCase.verifyEqual(TestLegacyPreferences.getActiveValue("FigureLocation"), [10, 20]);
            testCase.verifyEqual(TestLegacyPreferences.getActiveValue("RecentInventoryFiles"), ...
                ["/data/inventory.mat"; ""]);
        end

        function defaultValuesAreNotWritten(testCase)
            % The values earlier versions saved on first startup.
            TestLegacyPreferences.saveLegacyPreferences( ...
                atlasChoice='paxinos', appearance='light', ...
                settings=TestLegacyPreferences.getLegacyDefaultSettings(), ...
                figureLocation=[200, 100], recentFiles=repmat({''}, 9, 1));

            importedNames = fovmanager.internal.importLegacyPreferences();

            testCase.verifyEmpty(importedNames);
            settingNames = [string(properties("fovmanager.utility.Preferences"))', ...
                "FigureLocation", "RecentInventoryFiles"];
            for settingName = settingNames
                setting = fovmanager.utility.Preferences.getSetting(settingName);
                testCase.verifyFalse(setting.hasPersonalValue(), settingName);
            end
        end

        function valueSetBeforeTheImportIsKept(testCase)
            legacySettings = TestLegacyPreferences.getLegacyDefaultSettings();
            legacySettings.defaultFilePath = '/data/old.mat';
            TestLegacyPreferences.saveLegacyPreferences(atlasChoice='allen', ...
                settings=legacySettings);
            fovmanager.setpref(DefaultInventoryFile="/data/new.mat")

            importedNames = fovmanager.internal.importLegacyPreferences();

            testCase.verifyEqual(fovmanager.getpref("DefaultInventoryFile"), "/data/new.mat");
            testCase.verifyEqual(importedNames, "Atlas");
        end

        function importRunsOnce(testCase)
            TestLegacyPreferences.saveLegacyPreferences(atlasChoice='allen');
            fovmanager.internal.importLegacyPreferences();

            setpref(TestLegacyPreferences.LegacyGroupName, 'atlasChoice', 'waxholm')
            importedNames = fovmanager.internal.importLegacyPreferences();

            testCase.verifyEmpty(importedNames);
            testCase.verifyEqual(fovmanager.getpref("Atlas"), "allen");
            testCase.verifyTrue(TestLegacyPreferences.getActiveValue("LegacyPreferencesImported"));
        end

        function legacyPreferencesAreLeftInPlace(testCase)
            TestLegacyPreferences.saveLegacyPreferences(atlasChoice='allen', appearance='dark');

            fovmanager.internal.importLegacyPreferences();

            legacyValues = getpref(TestLegacyPreferences.LegacyGroupName);
            testCase.verifyEqual(legacyValues.atlasChoice, 'allen');
            testCase.verifyEqual(legacyValues.appearance, 'dark');
        end

        function invalidValueIsSkippedWithAWarning(testCase)
            TestLegacyPreferences.saveLegacyPreferences( ...
                atlasChoice='nosuchatlas', appearance='dark', figureLocation=[1, 2, 3]);

            importedNames = testCase.verifyWarning( ...
                @() fovmanager.internal.importLegacyPreferences(), ...
                "fovmanager:Preferences:LegacyValueNotImported");

            testCase.verifyEqual(importedNames, "Appearance");
            testCase.verifyEqual(fovmanager.getpref("Atlas"), "paxinos");
            testCase.verifyEqual(TestLegacyPreferences.getActiveValue("FigureLocation"), [200, 100]);
        end

        function changedOrientationIsReportedNotImported(testCase)
            legacySettings = TestLegacyPreferences.getLegacyDefaultSettings();
            legacySettings.fovOrientation.flipVertical = true;
            legacySettings.fovOrientation.rotationAngle = 0;
            TestLegacyPreferences.saveLegacyPreferences(settings=legacySettings);

            importedNames = testCase.verifyWarning( ...
                @() fovmanager.internal.importLegacyPreferences(), ...
                "fovmanager:Preferences:LegacyOrientationNotImported");

            testCase.verifyEmpty(importedNames);
        end

        function defaultOrientationIsNotReported(testCase)
            TestLegacyPreferences.saveLegacyPreferences( ...
                settings=TestLegacyPreferences.getLegacyDefaultSettings());

            testCase.verifyWarningFree(@() fovmanager.internal.importLegacyPreferences());
        end

        function missingFieldsAreSkipped(testCase)
            % Earlier versions saved fewer settings.
            TestLegacyPreferences.saveLegacyPreferences( ...
                settings=struct('showInjections', false));

            importedNames = fovmanager.internal.importLegacyPreferences();

            testCase.verifyEqual(importedNames, "ShowInjections");
        end

        function withoutLegacyPreferencesNothingIsImported(testCase)
            importedNames = fovmanager.internal.importLegacyPreferences();

            testCase.verifyEmpty(importedNames);
            testCase.verifyTrue(TestLegacyPreferences.getActiveValue("LegacyPreferencesImported"));
        end

        function onlyTheImportUsesTheBuiltinPreferences(testCase)
            % The settings are the one store of the preferences, so source
            % that reads or writes the builtin group would bypass them.
            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourceRoot = fullfile(repositoryRoot, "src", "fovmanager", "+fovmanager");
            sourceFiles = dir(fullfile(sourceRoot, "**", "*.m"));
            sourceFiles(strcmp({sourceFiles.name}, "importLegacyPreferences.m")) = [];

            pattern = "(?<![\w.])(getpref|setpref|ispref|addpref|rmpref)\(\s*[""']fovmanager[""']";
            testCase.verifyNotEmpty(regexp("x = getpref('fovmanager', 'appearance');", pattern, "once"));

            violations = strings(0, 1);
            for i = 1:numel(sourceFiles)
                filePath = fullfile(sourceFiles(i).folder, sourceFiles(i).name);
                if ~isempty(regexp(string(fileread(filePath)), pattern, "once"))
                    violations(end+1, 1) = erase(string(filePath), sourceRoot + filesep); %#ok<AGROW>
                end
            end

            testCase.verifyEmpty(violations, ...
                "Use fovmanager.getpref and fovmanager.setpref for the preferences.");
        end
    end

    methods (Static, Access = private)
        function saveLegacyPreferences(legacyValues)
        %saveLegacyPreferences Save values the way earlier versions did
            arguments
                legacyValues.atlasChoice
                legacyValues.appearance
                legacyValues.settings
                legacyValues.figureLocation
                legacyValues.recentFiles
            end

            preferenceNames = fieldnames(legacyValues);
            for i = 1:numel(preferenceNames)
                setpref(TestLegacyPreferences.LegacyGroupName, preferenceNames{i}, ...
                    legacyValues.(preferenceNames{i}))
            end
        end

        function S = getLegacyDefaultSettings()
        %getLegacyDefaultSettings The settings struct earlier versions saved by default
            S = struct();
            S.defaultFilePath = '';
            S.useDefaultPath = false;
            S.opaqueBackground = false;
            S.showGrayscaleImages = false;
            S.showInjections = true;
            S.hemisphereToLabel_ = {'right', 'left'};
            S.hemisphereToLabel = 'right';
            S.askBeforeDelete = true;
            S.fovOrientation = struct('flipVertical', false, 'flipHorizontal', false, 'rotationAngle', -90);
        end

        function value = getActiveValue(settingName)
            value = fovmanager.utility.Preferences.getSetting(settingName).ActiveValue;
        end
    end
end
