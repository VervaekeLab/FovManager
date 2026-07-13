classdef AllenCcfAtlas < fovmanager.atlas.BrainGlobeDorsalAtlas
%AllenCcfAtlas Dorsal cortical-surface map derived from the Allen CCF.
%
%   Isocortex projection of the BrainGlobe allen_mouse_25um atlas (see
%   fovmanager.utility.atlas.buildAllenDorsalMap). Region colors and
%   acronyms follow the Allen ontology; coordinates are bregma-relative
%   millimeters.

    methods
        function obj = AllenCcfAtlas()
            obj@fovmanager.atlas.BrainGlobeDorsalAtlas("allen", ...
                "Allen Mouse CCF (dorsal cortical surface)", "allen");
        end
    end
end
