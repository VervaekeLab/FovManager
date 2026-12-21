function [bregmaUm, source] = getBregmaAnchor(atlasName)
%GETBREGMAANCHOR Return the bregma position of a BrainGlobe atlas, if known
%
%   [bregmaUm, source] = fovmanager.brainglobe.getBregmaAnchor(atlasName)
%   returns the position of bregma in the atlas volume as [AP, DV, ML] in
%   micrometres from the volume's first voxel, and a description of where
%   the position comes from. Both are empty when the position is not
%   known for the atlas.
%
%   BrainGlobe atlases do not record bregma. The known positions are kept
%   in resources/brainglobe/bregma_anchors.json, keyed by the atlas name
%   without its resolution suffix, so that "allen_mouse_10um" and
%   "allen_mouse_100um" share one entry.
%
%   See also fovmanager.brainglobe.prepareAtlas

    arguments
        atlasName (1,1) string
    end

    bregmaUm = zeros(0, 3);
    source = "";

    anchorFile = fullfile(fileparts(fovmanager.getPackageRoot()), ...
        "resources", "brainglobe", "bregma_anchors.json");
    anchors = jsondecode(fileread(anchorFile)).Anchors;

    atlasPrefix = regexprep(atlasName, "_\d+(\.\d+)?um$", "");
    for i = 1:numel(anchors)
        if string(anchors(i).AtlasPrefix) == atlasPrefix
            bregmaUm = reshape(anchors(i).BregmaUm, 1, 3);
            source = string(anchors(i).Source);
            return
        end
    end
end
