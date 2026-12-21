function app = launch(atlasName)
%launch Open the FovManager for a selected brain atlas.
%
%   fovmanager.launch() prompts for a brain atlas, from the bundled atlases
%   and the BrainGlobe atlases whose map has been built, and opens the
%   FovManager with the chosen atlas. The Atlas menu of the app selects
%   any other BrainGlobe atlas.
%
%   fovmanager.launch(atlasName) opens the FovManager directly with the
%   given atlas, e.g. "paxinos", "allen" or "brainglobe:allen_mouse_25um".
%
%   app = fovmanager.launch(...) also returns the App instance.
%
%   See also fovmanager.App, fovmanager.atlas.Atlas

    arguments
        atlasName (1,1) string = ""
    end

    if atlasName == ""
        preparedNames = fovmanager.brainglobe.listPreparedAtlases();
        names = [fovmanager.atlas.Atlas.available(), "brainglobe:" + preparedNames'];
        displayNames = [fovmanager.atlas.Atlas.availableDisplayNames(), ...
            "BrainGlobe: " + preparedNames'];

        [selection, ok] = listdlg( ...
            "PromptString", "Select a brain atlas:", ...
            "SelectionMode", "single", ...
            "ListString", cellstr(displayNames), ...
            "ListSize", [280, 120]);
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
