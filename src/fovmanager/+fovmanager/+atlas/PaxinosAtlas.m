classdef PaxinosAtlas < fovmanager.atlas.Atlas
%PaxinosAtlas Dorsal cortical-surface map using Paxinos nomenclature.
%
%   Wraps the bundled 2D dorsal map (region polyshapes and rasterized
%   region index map) in the Atlas interface. Coordinates are
%   bregma-relative millimeters.

    properties (Access = private)
        Regions        % Cortical area regions (struct array)
        IndexMap       % Struct with the rasterized region index map
    end

    methods
        function obj = PaxinosAtlas()
            obj@fovmanager.atlas.Atlas("paxinos", "Paxinos (dorsal cortical surface)");
        end

        function regions = getDorsalRegions(obj)
            obj.ensureRegionsLoaded()
            regions = obj.Regions;
        end

        function limits = getAxisLimits(obj) %#ok<MANU>
            limits = [-6 6 -9 7];
        end

        function [regionIndex, regionName] = getRegionAtPoint(obj, point)
            S = obj.ensureIndexMapLoaded();
            m = S.magnificationFactor;

            x = round((point(1) - S.referencePoint(1)) * m);
            y = round((point(2) - S.referencePoint(2)) * m);

            [mapHeight, mapWidth] = size(S.indexMap);
            if x < 1 || x > mapWidth || y < 1 || y > mapHeight
                regionIndex = 0;
                regionName = "n/a";
                return
            end

            regionIndex = double(S.indexMap(y, x));
            if regionIndex == 0
                regionName = "n/a";
            else
                regionName = string(S.regionLabels{regionIndex});
            end
        end
    end

    methods (Access = private)
        function ensureRegionsLoaded(obj)
            if ~isempty(obj.Regions)
                return
            end

            loadPath = fullfile(fovmanager.localpath("brain_atlas"), ...
                "paxinos", "dorsal_map_polyshapes.mat");
            S = load(loadPath, "mapRegions");

            % All regions are returned in their original order; the region
            % with an empty tag is the map boundary and is styled as such
            % when drawn.
            obj.Regions = S.mapRegions;
        end

        function S = ensureIndexMapLoaded(obj)
            if isempty(obj.IndexMap)
                loadPath = fullfile(fovmanager.localpath("brain_atlas"), ...
                    "paxinos", "regionIndexMap.mat");
                obj.IndexMap = load(loadPath);
            end
            S = obj.IndexMap;
        end
    end
end
