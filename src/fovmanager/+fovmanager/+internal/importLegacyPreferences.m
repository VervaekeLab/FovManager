function importedNames = importLegacyPreferences()
%importLegacyPreferences - Copy preferences saved with getpref into the settings
%   importedNames = fovmanager.internal.importLegacyPreferences() reads the
%   builtin MATLAB preferences of the group "fovmanager", where earlier
%   versions of the FovManager saved their preferences, and writes each
%   value that differs from the default as the personal value of the
%   corresponding setting under settings().fovmanager. It returns the
%   names of the settings it wrote, as a string row.
%
%   The import runs once. It records that it has run in the hidden
%   setting LegacyPreferencesImported, and returns without reading
%   anything when that setting is true. The builtin preferences are left
%   as they are, since the FovManager bundled with NANSEN reads them.
%
%   A saved value that is not valid for its setting is not imported, and
%   a warning with the identifier
%   fovmanager:Preferences:LegacyValueNotImported names it.
%
%   See also fovmanager.utility.Preferences, getpref

    importedNames = strings(1, 0);

    importedSetting = fovmanager.utility.Preferences.getSetting("LegacyPreferencesImported");
    if importedSetting.ActiveValue
        return
    end

    legacyGroupName = "fovmanager";
    if ispref(legacyGroupName)
        legacyValues = getpref(legacyGroupName);
        preferences = fovmanager.getpref();

        % Each row is a setting and the field path of its legacy value.
        settingMap = {
            "Atlas",                   "atlasChoice"
            "Appearance",              "appearance"
            "ShowGrayscaleImages",     ["settings", "showGrayscaleImages"]
            "ShowInjections",          ["settings", "showInjections"]
            "LabelHemisphere",         ["settings", "hemisphereToLabel"]
            "AskBeforeDelete",         ["settings", "askBeforeDelete"]
            "OpaqueBackground",        ["settings", "opaqueBackground"]
            "DefaultInventoryFile",    ["settings", "defaultFilePath"]
            "UseDefaultInventoryFile", ["settings", "useDefaultPath"]
            "FigureLocation",          "figureLocation"
            "RecentInventoryFiles",    "recentFiles"
        };

        for i = 1:height(settingMap)
            [settingName, legacyPath] = settingMap{i, :};

            [hasValue, legacyValue] = readLegacyValue(legacyValues, legacyPath);
            if ~hasValue
                continue
            end

            % Any error from the assignment means that the saved value
            % cannot be a value of the setting, whatever its cause, so
            % the value is reported and skipped.
            try
                writeValue(preferences, settingName, legacyValue)
            catch ME
                warning("fovmanager:Preferences:LegacyValueNotImported", ...
                    "The saved value of ""%s"" was not imported: %s", ...
                    strjoin(legacyPath, "."), ME.message)
                continue
            end

            % A value equal to the default is not kept, so that the
            % setting follows its default if that changes.
            setting = fovmanager.utility.Preferences.getSetting(settingName);
            if isequal(setting.PersonalValue, setting.FactoryValue)
                setting.clearPersonalValue()
            else
                importedNames(end+1) = settingName; %#ok<AGROW>
            end
        end
    end

    importedSetting.PersonalValue = true;
end

function [hasValue, value] = readLegacyValue(legacyValues, legacyPath)
% readLegacyValue - The value at a field path of the legacy preferences, if any
    value = legacyValues;
    for fieldName = legacyPath
        if ~isstruct(value) || ~isfield(value, fieldName)
            hasValue = false;
            value = [];
            return
        end
        value = value.(fieldName);
    end
    hasValue = true;
end

function writeValue(preferences, settingName, value)
% writeValue - Set a personal value, through the facade for a preference
    if isprop(preferences, settingName)
        preferences.(settingName) = value;
        return
    end

    % The hidden settings have no validator, so the value is checked here.
    switch settingName
        case "FigureLocation"
            mustBeNumeric(value)
            mustBeFinite(value)
            assert(numel(value) == 2, "fovmanager:Preferences:InvalidFigureLocation", ...
                "The figure location must have two elements.")
            value = reshape(double(value), 1, 2);
        case "RecentInventoryFiles"
            mustBeText(value)
            value = reshape(string(value), [], 1);
        otherwise
            % Every hidden setting in the map of importLegacyPreferences
            % has a case above.
            error("fovmanager:Preferences:UnknownHiddenSetting", ...
                "There is no conversion for the hidden setting ""%s"".", settingName)
    end

    setting = fovmanager.utility.Preferences.getSetting(settingName);
    setting.PersonalValue = value;
end
