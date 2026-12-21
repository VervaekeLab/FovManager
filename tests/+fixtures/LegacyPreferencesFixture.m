classdef LegacyPreferencesFixture < matlab.unittest.fixtures.Fixture
    % LegacyPreferencesFixture - No legacy preferences for a test, the user's restored after
    %
    % Earlier versions of the FovManager saved their preferences with the
    % builtin setpref, in the group "fovmanager", and
    % fovmanager.internal.importLegacyPreferences copies them into the
    % settings. Applying this fixture removes that group and clears the
    % hidden settings the import writes, so that a test starts with
    % neither. At teardown it puts back the group and the hidden settings
    % it found.
    %
    % Apply fixtures.PreferencesFixture as well for the preferences that
    % the import writes.
    %
    % Usage:
    %   testCase.applyFixture(fixtures.LegacyPreferencesFixture());

    properties (Constant, Access = private)
        LegacyGroupName = "fovmanager"
        HiddenSettingNames = ["FigureLocation", "RecentInventoryFiles", "LegacyPreferencesImported"]
    end

    methods
        function setup(fixture)
            groupName = fixture.LegacyGroupName;
            if ispref(groupName)
                legacyValues = getpref(groupName);
                fixture.addTeardown(@() restoreLegacyGroup(groupName, legacyValues));
                rmpref(groupName)
            else
                fixture.addTeardown(@() removeLegacyGroup(groupName));
            end

            for settingName = fixture.HiddenSettingNames
                setting = fovmanager.utility.Preferences.getSetting(settingName);
                recordedValues = recordSetting(setting);
                fixture.addTeardown(@() restoreSetting(setting, recordedValues));
                clearSetting(setting)
            end
        end
    end
end

function recordedValues = recordSetting(setting)
% recordSetting - The personal and temporary value of a setting, if any
    recordedValues = struct("Personal", {{}}, "Temporary", {{}});
    if setting.hasPersonalValue()
        recordedValues.Personal = {setting.PersonalValue};
    end
    if setting.hasTemporaryValue()
        recordedValues.Temporary = {setting.TemporaryValue};
    end
end

function clearSetting(setting)
% clearSetting - Remove the personal and temporary value of a setting
    if setting.hasTemporaryValue()
        setting.clearTemporaryValue()
    end
    if setting.hasPersonalValue()
        setting.clearPersonalValue()
    end
end

function restoreSetting(setting, recordedValues)
% restoreSetting - Set the recorded values of a setting again, and clear the rest
    clearSetting(setting)
    if ~isempty(recordedValues.Personal)
        setting.PersonalValue = recordedValues.Personal{1};
    end
    if ~isempty(recordedValues.Temporary)
        setting.TemporaryValue = recordedValues.Temporary{1};
    end
end

function restoreLegacyGroup(groupName, legacyValues)
% restoreLegacyGroup - Replace the legacy group with the recorded values
    removeLegacyGroup(groupName)
    preferenceNames = fieldnames(legacyValues);
    for i = 1:numel(preferenceNames)
        setpref(groupName, preferenceNames{i}, legacyValues.(preferenceNames{i}))
    end
end

function removeLegacyGroup(groupName)
% removeLegacyGroup - Remove the legacy group if it exists
    if ispref(groupName)
        rmpref(groupName)
    end
end
