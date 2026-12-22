classdef (SharedTestFixtures = {fixtures.SourcePathFixture}) TestAppPreferences < matlab.unittest.TestCase
%TestAppPreferences Verify that an open app applies preferences set while it is open.

    properties (Access = private)
        App
    end

    methods (TestMethodSetup)
        function openAppWithAnInjection(testCase)
            testCase.assumeNotEmpty(which("uim.utility.range"), ...
                "The app needs ui-mechanics-matlab.");
            testCase.applyFixture(fixtures.PreferencesFixture());
            testCase.applyFixture(fixtures.LegacyPreferencesFixture());
            folderFixture = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);

            filePath = fullfile(folderFixture.Folder, "inventory.mat");
            inventory = fovmanager.Inventory();
            inventory.add(fovmanager.model.Subject("1234"));
            inventory.add(fovmanager.model.InjectionSite("1234", Center=[1, -1], SpreadUm=200));
            inventory.save(filePath)

            testCase.App = fovmanager.App(1, Atlas="paxinos");
            testCase.addTeardown(@() TestAppPreferences.closeApp(testCase.App))
            testCase.App.loadFovDatabase(filePath)
            testCase.App.changeSelectedSubject(1)
        end
    end

    methods (Test)
        function injectionVisibilityFollowsThePreference(testCase)
            hInjection = findall(testCase.App.hAxes, "Type", "hggroup", "DisplayName", "Injection Spot");
            testCase.assertNumElements(hInjection, 1);
            testCase.verifyEqual(char(hInjection.Visible), 'on');

            fovmanager.setpref(ShowInjections=false)
            testCase.verifyEqual(char(hInjection.Visible), 'off');

            fovmanager.setpref(ShowInjections=true)
            testCase.verifyEqual(char(hInjection.Visible), 'on');
        end

        function appearanceAndAtlasAreApplied(testCase)
            fovmanager.setpref(Appearance="dark", Atlas="allen")

            darkMode = fovmanager.App.getAppearance("dark");
            testCase.verifyEqual(testCase.App.hFigure.Color, darkMode.FigureBackgroundColor);
            testCase.verifyEqual(testCase.App.Atlas.Name, "allen");
        end

        function atlasThatCannotBeLoadedIsNotSaved(testCase)
            % The cached atlas has no files, so building its map fails
            % without a download.
            testCase.redirectHomeDirectory()
            mkdir(fullfile(fovmanager.brainglobe.getCacheDirectory(), "broken_atlas_v1.0"))

            testCase.verifyError(@() fovmanager.App(1, Atlas="brainglobe:broken_atlas"), ?MException);

            testCase.verifyEqual(fovmanager.getpref("Atlas"), "paxinos");
        end

        function temporaryValueIsAppliedAndCleared(testCase)
            settingsTree = settings();
            setting = settingsTree.fovmanager.Appearance;
            testCase.addTeardown(@() clearTemporaryIfSet(setting))

            setting.TemporaryValue = "dark";
            darkMode = fovmanager.App.getAppearance("dark");
            testCase.verifyEqual(testCase.App.hFigure.Color, darkMode.FigureBackgroundColor);

            setting.clearTemporaryValue();
            lightMode = fovmanager.App.getAppearance("light");
            testCase.verifyEqual(testCase.App.hFigure.Color, lightMode.FigureBackgroundColor);
        end

        function closedAppIgnoresLaterChanges(testCase)
            testCase.App.quit()

            testCase.verifyWarningFree(@() fovmanager.setpref(Appearance="dark"));
        end
    end

    methods (Access = private)
        function redirectHomeDirectory(testCase)
        %redirectHomeDirectory Use a temporary folder as home, which holds the atlas caches
            folderFixture = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            for variableName = ["HOME", "USERPROFILE"]
                originalValue = getenv(variableName);
                testCase.addTeardown(@() setenv(variableName, originalValue))
                setenv(variableName, folderFixture.Folder)
            end
        end
    end

    methods (Static, Access = private)
        function closeApp(app)
            if isvalid(app)
                app.quit()
            end
        end
    end
end

function clearTemporaryIfSet(setting)
    if setting.hasTemporaryValue()
        setting.clearTemporaryValue();
    end
end
