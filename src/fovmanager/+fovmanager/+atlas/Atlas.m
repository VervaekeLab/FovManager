classdef Atlas < handle
%Atlas Interface for a brain atlas that provides a dorsal surface map.
%
%   An Atlas exposes the cortical surface as a set of region polyshapes in
%   bregma-relative millimeter coordinates, together with the axis frame in
%   which they are drawn and a point-to-region lookup. Concrete subclasses
%   (PaxinosAtlas, AllenCcfAtlas) supply the data for a specific atlas.
%
%   Use Atlas.fromName to construct the atlas for a given choice:
%
%       atlas = fovmanager.atlas.Atlas.fromName("allen");
%       atlas = fovmanager.atlas.Atlas.fromName("brainglobe:allen_mouse_25um");
%
%   The second form selects any atlas in the BrainGlobe archive (see
%   fovmanager.atlas.BrainGlobeAtlas).

    properties (SetAccess = immutable)
        Name (1,1) string          % Identifier, e.g. "paxinos" or "allen"
        DisplayName (1,1) string   % Human-readable name shown to the user
    end

    methods (Abstract)
        % getDorsalRegions Region polyshapes of the cortical surface.
        %   Returns a struct array with fields Shape (polyshape), FaceColor
        %   (1x3 RGB) and Tag (region acronym/name). A region with an empty
        %   Tag is treated as the map boundary/outline when drawing.
        regions = getDorsalRegions(obj)

        % getAxisLimits Axis frame as [xMin xMax yMin yMax] in mm.
        limits = getAxisLimits(obj)

        % getRegionAtPoint Region index and name at a map point [x y] (mm).
        [regionIndex, regionName] = getRegionAtPoint(obj, point)
    end

    methods
        function obj = Atlas(name, displayName)
            arguments
                name (1,1) string
                displayName (1,1) string
            end
            obj.Name = name;
            obj.DisplayName = displayName;
        end

        function color = getRegionEdgeColor(obj) %#ok<MANU>
        %getRegionEdgeColor Edge color used when drawing regions.
        %   Returns 'none' by default; subclasses whose region colors are
        %   hard to distinguish can override this to draw region borders.
            color = 'none';
        end

        function tf = hasDepthVolume(obj) %#ok<MANU>
        %hasDepthVolume True if the atlas supports depth-aware lookup.
        %   False by default; volume-backed atlases override this.
            tf = false;
        end
    end

    methods (Static)
        function names = available()
        %available Identifiers of the atlases bundled with the FovManager.
        %   Atlases of the BrainGlobe archive are named "brainglobe:<atlas>";
        %   fovmanager.brainglobe.listPreparedAtlases lists those ready to
        %   use without a download.
            names = ["paxinos", "allen", "waxholm"];
        end

        function tf = isValidName(name)
        %isValidName True for a bundled atlas or a name of the form "brainglobe:<atlas>".
            arguments
                name (1,1) string
            end
            tf = ismember(name, fovmanager.atlas.Atlas.available()) ...
                || ~isempty(regexp(name, "^brainglobe:[A-Za-z0-9_.\-]+$", "once"));
        end

        function displayNames = availableDisplayNames()
        %availableDisplayNames Display names aligned with available().
            names = fovmanager.atlas.Atlas.available();
            displayNames = strings(size(names));
            for i = 1:numel(names)
                displayNames(i) = fovmanager.atlas.Atlas.fromName(names(i)).DisplayName;
            end
        end

        function obj = current()
        %current Atlas for the Atlas preference.
        %
        %   Returns a cached instance so callers such as map objects can
        %   query the active atlas cheaply. The cache is rebuilt when the
        %   Atlas preference changes, so runtime atlas switching is picked
        %   up automatically.
        %
        %   See also fovmanager.getpref

            persistent cachedAtlas cachedName

            name = fovmanager.getpref("Atlas");

            if isempty(cachedAtlas) || ~isvalid(cachedAtlas) || cachedName ~= name
                cachedAtlas = fovmanager.atlas.Atlas.fromName(name);
                cachedName = name;
            end
            obj = cachedAtlas;
        end

        function obj = fromName(name)
        %fromName Construct the atlas for a given choice.
            arguments
                name (1,1) string = "paxinos"
            end

            if startsWith(name, "brainglobe:")
                obj = fovmanager.atlas.BrainGlobeAtlas(extractAfter(name, "brainglobe:"));
                return
            end

            switch lower(name)
                case "paxinos"
                    obj = fovmanager.atlas.PaxinosAtlas();
                case "allen"
                    obj = fovmanager.atlas.AllenCcfAtlas();
                case "waxholm"
                    obj = fovmanager.atlas.WaxholmRatAtlas();
                otherwise
                    error("fovmanager:atlas:UnknownAtlas", ...
                        "Unknown atlas '%s'. Available atlases: %s.", ...
                        name, strjoin(fovmanager.atlas.Atlas.available(), ", "))
            end
        end
    end
end
