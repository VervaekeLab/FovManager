classdef NestedPreferencesTest < matlab.unittest.TestCase
    % NestedPreferencesTest - Applies PreferencesFixture inside another test
    %
    % TestPreferences runs this class as a nested suite to check that the
    % fixture restores the values it found. It sets a temporary value
    % while the fixture is applied, which the fixture must remove.

    methods (Test)
        function setValueUnderFixture(testCase)
            testCase.applyFixture(fixtures.PreferencesFixture());
            fovmanager.setpref(Appearance="dark", Scope="temporary")
            testCase.verifyEqual(fovmanager.getpref("Appearance"), "dark");
        end
    end
end
