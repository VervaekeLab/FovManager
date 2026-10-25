function mustBeHemisphereName(value)
%mustBeHemisphereName - Validate that a value names a brain hemisphere
%   fovmanager.internal.mustBeHemisphereName(value) raises an error unless
%   value is "left" or "right".

    mustBeTextScalar(value)
    mustBeMember(value, ["left", "right"])
end
