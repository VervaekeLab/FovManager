classdef Preferences < matlab.mixin.CustomDisplay
%Preferences - Preferences of the FovManager
%   The preferences are the properties of this class.
%   fovmanager.getpref reads them and fovmanager.setpref sets them.
%
%       Atlas (string)                    : Brain atlas the map shows: paxinos, allen or waxholm
%       Appearance (string)               : Color scheme of the app: light or dark
%       ShowGrayscaleImages (logical)     : Show brain surface images in grayscale
%       ShowInjections (logical)          : Show the injection spots of the selected subject
%       LabelHemisphere (string)          : Hemisphere that map labels are placed on: left or right
%       AskBeforeDelete (logical)         : Ask for confirmation before deleting a map object
%       OpaqueBackground (logical)        : Shade the map outside the cranial windows
%       DefaultInventoryFile (string)     : Inventory file to load and save by default
%       UseDefaultInventoryFile (logical) : Load and save DefaultInventoryFile without asking for a file
%       SetupFile (string)                : Setup file of the lab's equipment; empty for the default setup
%
%   A value set here is the personal value of a MATLAB setting under
%   settings().fovmanager, which MATLAB saves for later sessions. The
%   default of each preference is its factory value, declared in
%   fovmanager.internal.createFactoryTree and loaded through
%   resources/settingsInfo.json. RESET returns the preferences to those
%   defaults. Reading or setting a preference whose setting is not loaded
%   raises an error that says how to load it.
%
%   Example:
%       fovmanager.setpref(Atlas="allen")
%       fovmanager.getpref("Atlas")
%
%   Preferences methods:
%       setTemporaryValue - Set preferences for this MATLAB session only
%       reset             - Return every preference to its default value
%
%   See also fovmanager.getpref, fovmanager.setpref,
%   fovmanager.internal.createFactoryTree, fovmanager.setup.Configuration

    % Each preference is also a setting declared in
    % fovmanager.internal.createFactoryTree. No preference may be named
    % Scope, which fovmanager.setpref takes as its own option.
    properties (Dependent)
        Atlas (1,1) string {fovmanager.internal.mustBeAtlasName}
        Appearance (1,1) string {fovmanager.internal.mustBeAppearanceName}
        ShowGrayscaleImages (1,1) logical
        ShowInjections (1,1) logical
        LabelHemisphere (1,1) string {fovmanager.internal.mustBeHemisphereName}
        AskBeforeDelete (1,1) logical
        OpaqueBackground (1,1) logical
        DefaultInventoryFile (1,1) string
        UseDefaultInventoryFile (1,1) logical
        SetupFile (1,1) string
    end

    properties (Constant, Hidden)
        GroupName = "fovmanager"  % Settings group the values are stored in
    end

    methods
        function value = get.Atlas(obj)
            value = obj.readValue("Atlas");
        end

        function obj = set.Atlas(obj, value)
            obj.writeValue("Atlas", value)
        end

        function value = get.Appearance(obj)
            value = obj.readValue("Appearance");
        end

        function obj = set.Appearance(obj, value)
            obj.writeValue("Appearance", value)
        end

        function value = get.ShowGrayscaleImages(obj)
            value = obj.readValue("ShowGrayscaleImages");
        end

        function obj = set.ShowGrayscaleImages(obj, value)
            obj.writeValue("ShowGrayscaleImages", value)
        end

        function value = get.ShowInjections(obj)
            value = obj.readValue("ShowInjections");
        end

        function obj = set.ShowInjections(obj, value)
            obj.writeValue("ShowInjections", value)
        end

        function value = get.LabelHemisphere(obj)
            value = obj.readValue("LabelHemisphere");
        end

        function obj = set.LabelHemisphere(obj, value)
            obj.writeValue("LabelHemisphere", value)
        end

        function value = get.AskBeforeDelete(obj)
            value = obj.readValue("AskBeforeDelete");
        end

        function obj = set.AskBeforeDelete(obj, value)
            obj.writeValue("AskBeforeDelete", value)
        end

        function value = get.OpaqueBackground(obj)
            value = obj.readValue("OpaqueBackground");
        end

        function obj = set.OpaqueBackground(obj, value)
            obj.writeValue("OpaqueBackground", value)
        end

        function value = get.DefaultInventoryFile(obj)
            value = obj.readValue("DefaultInventoryFile");
        end

        function obj = set.DefaultInventoryFile(obj, value)
            obj.writeValue("DefaultInventoryFile", value)
        end

        function value = get.UseDefaultInventoryFile(obj)
            value = obj.readValue("UseDefaultInventoryFile");
        end

        function obj = set.UseDefaultInventoryFile(obj, value)
            obj.writeValue("UseDefaultInventoryFile", value)
        end

        function value = get.SetupFile(obj)
            value = obj.readValue("SetupFile");
        end

        function obj = set.SetupFile(obj, value)
            obj.writeValue("SetupFile", value)
        end

        function setTemporaryValue(obj, preferenceValues)
        %setTemporaryValue - Set preferences for this MATLAB session only
        %   setTemporaryValue(OBJ,Name=Value) gives one or more preferences
        %   a value that applies until MATLAB closes and that takes
        %   precedence over the value the user has set, which is left as it
        %   is. A value is validated and converted as when it is assigned
        %   to the property. RESET removes the values, as does
        %   clearTemporaryValue on a setting itself.
        %
        %   fovmanager.setpref(...,Scope="temporary") does the same.
        %
        %   See also fovmanager.setpref, reset

            arguments
                obj (1,1) fovmanager.utility.Preferences
                preferenceValues.?fovmanager.utility.Preferences
            end

            for preferenceName = reshape(string(fieldnames(preferenceValues)), 1, [])
                setting = obj.getSetting(preferenceName);
                setting.TemporaryValue = preferenceValues.(preferenceName);
            end
        end

        function reset(obj)
        %RESET - Return every preference to its default value
        %   reset(OBJ) removes the value set for each preference, for this
        %   session and for later ones, so that the factory value of its
        %   setting applies again.

            for preferenceName = obj.getPreferenceNames()
                setting = obj.getSetting(preferenceName);
                if setting.hasTemporaryValue()
                    setting.clearTemporaryValue()
                end
                if setting.hasPersonalValue()
                    setting.clearPersonalValue()
                end
            end
        end
    end

    methods (Access = protected) % CustomDisplay override
        function header = getHeader(obj)
            header = sprintf('  %s for the FovManager:\n', ...
                matlab.mixin.CustomDisplay.getClassNameForHeader(obj));
        end
    end

    methods (Access = private)
        function value = readValue(obj, preferenceName)
        %readValue - The value that applies for a preference
            value = obj.getSetting(preferenceName).ActiveValue;
        end

        function writeValue(obj, preferenceName, value)
        %writeValue - Set the value of a preference for this user
            setting = obj.getSetting(preferenceName);
            setting.PersonalValue = value;
        end

        function preferenceNames = getPreferenceNames(obj)
        %getPreferenceNames - Names of the preferences, as a string row
            preferenceNames = reshape(string(properties(obj)), 1, []);
        end
    end

    methods (Static, Hidden)
        function assertIsPreferenceName(preferenceName)
        %assertIsPreferenceName - Raise an error for a name that is not a preference
        %   fovmanager.utility.Preferences.assertIsPreferenceName(preferenceName)
        %   raises fovmanager:Preferences:UnknownPreference, listing the
        %   preferences, when preferenceName is not one of them.
        %   fovmanager.getpref uses it to check the name it is given; the
        %   functions that take Name=Value pairs have MATLAB check them.

            arguments
                preferenceName (1,1) string
            end

            preferenceNames = reshape(string(properties("fovmanager.utility.Preferences")), 1, []);
            if ismember(preferenceName, preferenceNames)
                return
            end

            error("fovmanager:Preferences:UnknownPreference", ...
                "There is no preference named ""%s"". The preferences are: %s.", ...
                preferenceName, strjoin(preferenceNames, ", "))
        end

        function setting = getSetting(settingName)
        %getSetting - The matlab.settings.Setting with a given name
        %   setting = fovmanager.utility.Preferences.getSetting(settingName)
        %   returns the setting under settings().fovmanager, or raises
        %   fovmanager:Preferences:SettingNotFound when it is not loaded.
        %   Besides the preferences, the group holds hidden settings that
        %   the app keeps between sessions, which are read through this
        %   method as well.

            arguments
                settingName (1,1) string
            end

            settingsRoot = settings;
            groupName = fovmanager.utility.Preferences.GroupName;

            % MATLAB loads the settings from resources/settingsInfo.json
            % when the toolbox folder is added to the path, and keeps them
            % until the folder is added again. A setting is therefore
            % missing when the folder is on the path without that file, or
            % when the toolbox was updated in place during the session. The
            % group existing is no evidence, since MATLAB also creates it
            % from the file of values the user has set, without settings.
            isLoaded = settingsRoot.hasGroup(groupName) ...
                && settingsRoot.(groupName).hasSetting(settingName);
            if ~isLoaded
                error("fovmanager:Preferences:SettingNotFound", ...
                    "The setting ""%s"" of the FovManager was not " + ...
                    "found. If the toolbox was updated in this MATLAB session, " + ...
                    "restart MATLAB, or remove the toolbox folder from the path " + ...
                    "and add it again. Otherwise add the folder that holds both " + ...
                    "the fovmanager namespace and the resources folder of the " + ...
                    "toolbox to the MATLAB path.", settingName)
            end

            setting = settingsRoot.(groupName).(settingName);
        end
    end
end
