function mustBeAtlasName(value)
%mustBeAtlasName - Validate that a value names a brain atlas
%   fovmanager.internal.mustBeAtlasName(value) raises an error unless value
%   is one of the names returned by fovmanager.atlas.Atlas.available, or
%   names an atlas of the BrainGlobe archive as "brainglobe:<atlas>".
%
%   See also fovmanager.atlas.Atlas.isValidName

    mustBeTextScalar(value)
    if ~fovmanager.atlas.Atlas.isValidName(value)
        error("fovmanager:atlas:InvalidAtlasName", ...
            "The atlas name must be one of %s, or ""brainglobe:"" followed by the " + ...
            "name of a BrainGlobe atlas, such as ""brainglobe:allen_mouse_25um"".", ...
            strjoin("""" + fovmanager.atlas.Atlas.available() + """", ", "))
    end
end
