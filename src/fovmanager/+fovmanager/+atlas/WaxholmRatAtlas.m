classdef WaxholmRatAtlas < fovmanager.atlas.BrainGlobeDorsalAtlas
%WaxholmRatAtlas Dorsal cortical-surface map derived from the Waxholm SD rat.
%
%   Cerebral-cortex projection of the BrainGlobe whs_sd_rat_39um atlas (see
%   fovmanager.utility.atlas.buildWaxholmDorsalMap). Region colors and
%   acronyms follow the Waxholm ontology; coordinates are bregma-relative
%   millimeters (the anchor is provisional, see buildWaxholmDorsalMap).

    methods
        function obj = WaxholmRatAtlas()
            obj@fovmanager.atlas.BrainGlobeDorsalAtlas("waxholm", ...
                "Waxholm SD Rat (dorsal cortical surface)", "waxholm");
        end
    end
end
