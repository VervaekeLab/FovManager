function hFigure = openAtlas(atlasName, options)
%fovmanager.view.openAtlas Open the saved figure of a bundled atlas map
%
%   hFigure = fovmanager.view.openAtlas() opens the figure and returns the
%   figure handle
%
%   Only the Paxinos map is distributed as a saved figure. It is the source
%   the Paxinos region polyshapes and region index map are generated from.
%   The callers are in fovmanager.utility.atlas: saveRegionsAsPolyshapes
%   and createRegionIndexMap generate those files from the figure,
%   tagBrainMap sets the region tags in it, and showBrainMapLabels labels
%   it when called without axes. Maps drawn for display are built from
%   region polyshapes through fovmanager.atlas.Atlas, which covers every
%   atlas.
%
%   See also fovmanager.view.plotDorsalMap, fovmanager.atlas.Atlas

    arguments
        atlasName (1,1) string {mustBeMember(atlasName, "paxinos")} = "paxinos"
        options.Visibility (1,1) string {mustBeMember(options.Visibility, ["visible", "invisible"])} = "visible"
    end

%   Todo:
%   - Add saggittal maps.
%   - Add lambda and bregma

    atlasFolderPath = fovmanager.localpath( 'brain_atlas' );

    loadPath = fullfile(atlasFolderPath, atlasName, 'dorsal_map.fig');
    hFigure = openfig(loadPath, options.Visibility);

    if ~nargout
        clear hFigure
    end
end
