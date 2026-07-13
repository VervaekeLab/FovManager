function app = launch(atlasName)
%launch Open the FovManager for a selected brain atlas.
%
%   fovmanager.launch() prompts for a brain atlas and opens the FovManager
%   with the chosen atlas.
%
%   fovmanager.launch(atlasName) opens the FovManager directly with the
%   given atlas, e.g. "paxinos" or "allen".
%
%   app = fovmanager.launch(...) also returns the App instance.
%
%   See also fovmanager.App, fovmanager.atlas.Atlas

    arguments
        atlasName (1,1) string = ""
    end

    if atlasName == ""
        names = fovmanager.atlas.Atlas.available();
        displayNames = fovmanager.atlas.Atlas.availableDisplayNames();

        [selection, ok] = listdlg( ...
            "PromptString", "Select a brain atlas:", ...
            "SelectionMode", "single", ...
            "ListString", cellstr(displayNames), ...
            "ListSize", [280, 80]);
        if ~ok
            app = fovmanager.App.empty;
            return
        end
        atlasName = names(selection);
    end

    app = fovmanager.App(1, "Atlas", atlasName);

    if nargout == 0
        clear app
    end
end
