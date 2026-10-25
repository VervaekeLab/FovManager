classdef TestPreferences < matlab.unittest.TestCase
%TestPreferences Verify the FovManager preferences and their settings.

    properties (Constant, Access = private)
        % The default of every preference.
        ExpectedDefaults = struct( ...
            "Atlas", "paxinos", ...
            "Appearance", "light", ...
            "ShowGrayscaleImages", false, ...
            "ShowInjections", true, ...
            "LabelHemisphere", "right", ...
            "AskBeforeDelete", true, ...
            "OpaqueBackground", false, ...
            "DefaultInventoryFile", "", ...
            "UseDefaultInventoryFile", false, ...
            "SetupFile", "")
    end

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
        function everyPreferenceHasASetting(testCase)
            for preferenceName = TestPreferences.getPreferenceNames()
                setting = fovmanager.utility.Preferences.getSetting(preferenceName);
                testCase.verifyClass(setting, "matlab.settings.Setting", preferenceName);
            end
        end

        function missingSettingRaisesErrorNamingTheFix(testCase)
            testCase.verifyError( ...
                @() fovmanager.utility.Preferences.getSetting("NoSuchSetting"), ...
                "fovmanager:Preferences:SettingNotFound");
        end

        function factoryValuesAreTheDefaults(testCase)
            expectedDefaults = TestPreferences.ExpectedDefaults;
            testCase.verifyEqual(sort(string(fieldnames(expectedDefaults)))', ...
                sort(TestPreferences.getPreferenceNames()));

            for preferenceName = TestPreferences.getPreferenceNames()
                setting = fovmanager.utility.Preferences.getSetting(preferenceName);
                testCase.verifyEqual(setting.FactoryValue, ...
                    expectedDefaults.(preferenceName), preferenceName);
                testCase.verifyEqual(fovmanager.getpref(preferenceName), ...
                    expectedDefaults.(preferenceName), preferenceName);
            end
        end

        function setValueIsReadBack(testCase)
            fovmanager.setpref(Atlas="allen", ShowInjections=false, DefaultInventoryFile="/data/inventory.mat")

            testCase.verifyEqual(fovmanager.getpref("Atlas"), "allen");
            testCase.verifyFalse(fovmanager.getpref("ShowInjections"));
            testCase.verifyEqual(fovmanager.getpref("DefaultInventoryFile"), "/data/inventory.mat");

            preferences = fovmanager.getpref();
            testCase.verifyEqual(preferences.Atlas, "allen");
        end

        function brainGlobeAtlasNameIsAccepted(testCase)
            fovmanager.setpref(Atlas="brainglobe:allen_mouse_25um")

            testCase.verifyEqual(fovmanager.getpref("Atlas"), "brainglobe:allen_mouse_25um");
        end

        function assignedPropertyIsSaved(testCase)
            preferences = fovmanager.getpref();
            preferences.LabelHemisphere = "left";

            setting = fovmanager.utility.Preferences.getSetting("LabelHemisphere");
            testCase.verifyEqual(setting.PersonalValue, "left");
        end

        function valueIsConvertedByThePropertyType(testCase)
            fovmanager.setpref(ShowGrayscaleImages=1, Appearance='dark')

            testCase.verifyEqual(fovmanager.getpref("ShowGrayscaleImages"), true);
            testCase.verifyEqual(fovmanager.getpref("Appearance"), "dark");
        end

        function resetReturnsToTheDefaults(testCase)
            fovmanager.setpref(Atlas="waxholm", AskBeforeDelete=false)
            fovmanager.setpref(Appearance="dark", Scope="temporary")

            fovmanager.getpref().reset()

            testCase.verifyEqual(fovmanager.getpref("Atlas"), "paxinos");
            testCase.verifyTrue(fovmanager.getpref("AskBeforeDelete"));
            testCase.verifyEqual(fovmanager.getpref("Appearance"), "light");
        end

        function temporaryValueTakesPrecedence(testCase)
            fovmanager.setpref(Atlas="allen")
            fovmanager.setpref(Atlas="waxholm", Scope="temporary")

            testCase.verifyEqual(fovmanager.getpref("Atlas"), "waxholm");
            setting = fovmanager.utility.Preferences.getSetting("Atlas");
            testCase.verifyEqual(setting.PersonalValue, "allen");

            setting.clearTemporaryValue()
            testCase.verifyEqual(fovmanager.getpref("Atlas"), "allen");
        end

        function fixtureRestoresValuesAroundANestedRun(testCase)
            fovmanager.setpref(Appearance="light", Scope="temporary")
            fovmanager.setpref(Atlas="allen")

            suite = matlab.unittest.TestSuite.fromClass(?fixtures.NestedPreferencesTest);
            result = matlab.unittest.TestRunner.withNoPlugins().run(suite);

            testCase.verifyTrue(all([result.Passed]), "The nested test failed.");
            appearanceSetting = fovmanager.utility.Preferences.getSetting("Appearance");
            testCase.verifyEqual(appearanceSetting.TemporaryValue, "light");
            testCase.verifyEqual(fovmanager.getpref("Atlas"), "allen");
        end

        function invalidValueIsRejected(testCase)
            testCase.verifyError(@() fovmanager.setpref(Atlas="nosuchatlas"), ...
                "fovmanager:atlas:InvalidAtlasName");
            testCase.verifyError(@() fovmanager.setpref(Atlas="brainglobe:"), ...
                "fovmanager:atlas:InvalidAtlasName");
            testCase.verifyError(@() fovmanager.setpref(Appearance="blue"), ...
                "MATLAB:validators:mustBeMember");
            testCase.verifyError(@() fovmanager.setpref(LabelHemisphere="up"), ...
                "MATLAB:validators:mustBeMember");
            testCase.verifyError(@() fovmanager.setpref(ShowInjections="yes"), ...
                "MATLAB:validation:UnableToConvert");
            testCase.verifyError(@() fovmanager.setpref(DefaultInventoryFile=["a.mat", "b.mat"]), ...
                "MATLAB:validation:IncompatibleSize");

            testCase.verifyEqual(fovmanager.getpref("Atlas"), "paxinos");
        end

        function unknownNameIsRejected(testCase)
            testCase.verifyError(@() fovmanager.getpref("NoSuchPreference"), ...
                "fovmanager:Preferences:UnknownPreference");
            testCase.verifyError(@() fovmanager.setpref(NoSuchPreference=1), ...
                "MATLAB:TooManyInputs");
        end

        function noPreferenceIsNamedScope(testCase)
            testCase.verifyFalse(ismember("Scope", TestPreferences.getPreferenceNames()));
        end
    end

    methods (Static, Access = private)
        function preferenceNames = getPreferenceNames()
            preferenceNames = reshape(string(properties("fovmanager.utility.Preferences")), 1, []);
        end
    end
end
