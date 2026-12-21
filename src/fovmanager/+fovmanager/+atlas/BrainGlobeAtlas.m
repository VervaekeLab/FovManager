classdef BrainGlobeAtlas < fovmanager.atlas.BrainGlobeDorsalAtlas
%BrainGlobeAtlas Dorsal surface map of any atlas in the BrainGlobe archive.
%
%   atlas = fovmanager.atlas.BrainGlobeAtlas(atlasName) creates the atlas
%   for the BrainGlobe atlas atlasName, e.g. "allen_mouse_25um". Its Name
%   is "brainglobe:" followed by atlasName, the form that
%   fovmanager.atlas.Atlas.fromName and the Atlas preference accept.
%
%   Creating the atlas reads nothing. The first use of its map downloads
%   the atlas and builds the map and depth volume with
%   fovmanager.brainglobe.prepareAtlas, which keeps both for later
%   sessions; a first download can take minutes. The map shows the whole
%   dorsal surface of the brain, and every atlas has a depth volume, so
%   structures can be looked up below a point on the surface.
%
%   Map coordinates are millimetres from bregma when bregma is known for
%   the atlas (fovmanager.brainglobe.getBregmaAnchor). Otherwise they are
%   from the centre of the atlas volume, and the first use of the map in
%   a MATLAB session raises the warning fovmanager:atlas:BregmaUnknown.
%
%   Name-value arguments:
%       AtlasCacheDirectory - Folder of downloaded atlases.
%       MapCacheDirectory   - Folder of built maps.
%
%   See also fovmanager.brainglobe.prepareAtlas, fovmanager.atlas.Atlas

    properties (SetAccess = immutable)
        AtlasName (1,1) string  % Name of the atlas in the BrainGlobe archive
    end

    properties (Access = private)
        AtlasCacheDirectory (1,1) string
        MapCacheDirectory (1,1) string
        DataFolder (1,1) string = ""
    end

    methods
        function obj = BrainGlobeAtlas(atlasName, options)
            arguments
                atlasName (1,1) string {mustBeNonzeroLengthText}
                options.AtlasCacheDirectory (1,1) string = fovmanager.brainglobe.getCacheDirectory()
                options.MapCacheDirectory (1,1) string = fovmanager.brainglobe.getMapCacheDirectory()
            end

            obj@fovmanager.atlas.BrainGlobeDorsalAtlas("brainglobe:" + atlasName, ...
                "BrainGlobe: " + atlasName, "");
            obj.AtlasName = atlasName;
            obj.AtlasCacheDirectory = options.AtlasCacheDirectory;
            obj.MapCacheDirectory = options.MapCacheDirectory;
        end

        function tf = hasDepthVolume(~)
        %hasDepthVolume True: a depth volume is built with the map.
            tf = true;
        end
    end

    methods (Access = protected)
        function folder = getDataFolder(obj)
            if obj.DataFolder == ""
                obj.DataFolder = fovmanager.brainglobe.prepareAtlas(obj.AtlasName, ...
                    AtlasCacheDirectory=obj.AtlasCacheDirectory, ...
                    MapCacheDirectory=obj.MapCacheDirectory);
                obj.warnIfBregmaUnknown()
            end
            folder = obj.DataFolder;
        end
    end

    methods (Access = private)
        function warnIfBregmaUnknown(obj)
            mapContents = load(fullfile(obj.DataFolder, "dorsal_map_polyshapes.mat"), "sourceInfo");
            if ~mapContents.sourceInfo.bregmaIsKnown
                fovmanager.internal.warnOncePerSession("BregmaUnknown:" + obj.AtlasName, ...
                    "fovmanager:atlas:BregmaUnknown", ...
                    "Bregma is not known for the atlas ""%s"", so its map coordinates " + ...
                    "are millimetres from the centre of the atlas volume. FoVs placed " + ...
                    "on another atlas will not line up with it.", obj.AtlasName)
            end
        end
    end
end
