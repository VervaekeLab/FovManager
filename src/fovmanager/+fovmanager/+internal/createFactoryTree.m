function factoryTree = createFactoryTree()
%createFactoryTree - Build the factory settings tree of the FovManager
%   factoryTree = fovmanager.internal.createFactoryTree() returns the
%   matlab.settings.FactoryGroup that holds the default value of every
%   preference of the FovManager. MATLAB calls this function when it loads
%   the factory settings named in resources/settingsInfo.json, and reaches
%   the result as settings().fovmanager.
%
%   The default of a preference is its FactoryValue here. A value a user
%   sets becomes the personal value of the setting, which is saved by
%   MATLAB and takes precedence; clearing it returns the preference to the
%   default given here.
%
%   Add a preference by adding a setting below and a property of the same
%   name to fovmanager.utility.Preferences, whose help describes what each
%   preference does.
%
%   See also fovmanager.utility.Preferences, fovmanager.getpref,
%   fovmanager.setpref

    factoryTree = matlab.settings.FactoryGroup.createToolboxGroup("fovmanager", Hidden=false);

    addSetting(factoryTree, "Atlas", ...
        FactoryValue="paxinos", Hidden=false, ...
        ValidationFcn=@fovmanager.internal.mustBeAtlasName);

    addSetting(factoryTree, "Appearance", ...
        FactoryValue="light", Hidden=false, ...
        ValidationFcn=@fovmanager.internal.mustBeAppearanceName);

    addSetting(factoryTree, "ShowGrayscaleImages", ...
        FactoryValue=false, Hidden=false, ...
        ValidationFcn=@matlab.settings.mustBeLogicalScalar);

    addSetting(factoryTree, "ShowInjections", ...
        FactoryValue=true, Hidden=false, ...
        ValidationFcn=@matlab.settings.mustBeLogicalScalar);

    addSetting(factoryTree, "LabelHemisphere", ...
        FactoryValue="right", Hidden=false, ...
        ValidationFcn=@fovmanager.internal.mustBeHemisphereName);

    addSetting(factoryTree, "AskBeforeDelete", ...
        FactoryValue=true, Hidden=false, ...
        ValidationFcn=@matlab.settings.mustBeLogicalScalar);

    addSetting(factoryTree, "OpaqueBackground", ...
        FactoryValue=false, Hidden=false, ...
        ValidationFcn=@matlab.settings.mustBeLogicalScalar);

    addSetting(factoryTree, "DefaultInventoryFile", ...
        FactoryValue="", Hidden=false, ...
        ValidationFcn=@matlab.settings.mustBeStringScalar);

    addSetting(factoryTree, "UseDefaultInventoryFile", ...
        FactoryValue=false, Hidden=false, ...
        ValidationFcn=@matlab.settings.mustBeLogicalScalar);

    addSetting(factoryTree, "SetupFile", ...
        FactoryValue="", Hidden=false, ...
        ValidationFcn=@matlab.settings.mustBeStringScalar);

    % Hidden settings hold what the app keeps between sessions without the
    % user choosing it, so fovmanager.utility.Preferences does not expose
    % them.

    % Screen position [left, bottom] of the app window, in pixels.
    addSetting(factoryTree, "FigureLocation", ...
        FactoryValue=[200, 100], Hidden=true);

    % Inventory files listed under File > Open Recent Fov Inventory, most
    % recent first, padded with empty strings.
    addSetting(factoryTree, "RecentInventoryFiles", ...
        FactoryValue=repmat("", 9, 1), Hidden=true);

    % Whether fovmanager.internal.importLegacyPreferences has run.
    addSetting(factoryTree, "LegacyPreferencesImported", ...
        FactoryValue=false, Hidden=true, ...
        ValidationFcn=@matlab.settings.mustBeLogicalScalar);
end
