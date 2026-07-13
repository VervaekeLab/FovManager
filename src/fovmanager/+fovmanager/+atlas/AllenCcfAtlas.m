classdef AllenCcfAtlas < fovmanager.atlas.Atlas
%AllenCcfAtlas Dorsal cortical-surface map derived from the Allen CCF.
%
%   Wraps the dorsal cortical-surface projection built from the BrainGlobe
%   allen_mouse_25um atlas (see fovmanager.utility.atlas.buildAllenDorsalMap)
%   in the Atlas interface. Region colors and acronyms follow the Allen
%   ontology; coordinates are bregma-relative millimeters.

    properties (Access = private)
        Regions        % Cortical area regions (struct array)
        AxisLimits     % [xMin xMax yMin yMax] in mm
    end

    methods
        function obj = AllenCcfAtlas()
            obj@fovmanager.atlas.Atlas("allen", "Allen Mouse CCF (dorsal cortical surface)");
        end

        function regions = getDorsalRegions(obj)
            obj.ensureLoaded()
            regions = obj.Regions;
        end

        function limits = getAxisLimits(obj)
            obj.ensureLoaded()
            limits = obj.AxisLimits;
        end

        function color = getRegionEdgeColor(obj) %#ok<MANU>
            % Allen cortical areas share a similar green color family, so a
            % light border keeps neighbouring areas visually distinct.
            color = [0.15 0.15 0.15];
        end

        function [regionIndex, regionName] = getRegionAtPoint(obj, point)
            obj.ensureLoaded()

            regionIndex = 0;
            regionName = "n/a";
            for i = 1:numel(obj.Regions)
                if isinterior(obj.Regions(i).Shape, point(1), point(2))
                    regionIndex = i;
                    regionName = string(obj.Regions(i).Tag);
                    return
                end
            end
        end
    end

    methods (Access = private)
        function ensureLoaded(obj)
            if ~isempty(obj.Regions)
                return
            end

            loadPath = fullfile(fovmanager.localpath("brain_atlas"), ...
                "allen", "dorsal_map_polyshapes.mat");
            if ~isfile(loadPath)
                error("fovmanager:atlas:AllenMapMissing", ...
                    ["The Allen dorsal map has not been built. Run " ...
                     "fovmanager.utility.atlas.buildAllenDorsalMap to " ...
                     "generate it."])
            end

            S = load(loadPath, "mapRegions", "axisLimits");
            obj.Regions = S.mapRegions;
            obj.AxisLimits = S.axisLimits;
        end
    end
end
