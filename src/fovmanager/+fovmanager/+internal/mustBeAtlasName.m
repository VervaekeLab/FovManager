function mustBeAtlasName(value)
%mustBeAtlasName - Validate that a value names an available brain atlas
%   fovmanager.internal.mustBeAtlasName(value) raises an error unless value
%   is one of the names returned by fovmanager.atlas.Atlas.available.
%
%   See also fovmanager.atlas.Atlas.available

    mustBeTextScalar(value)
    mustBeMember(value, fovmanager.atlas.Atlas.available())
end
