function mustBeAppearanceName(value)
%mustBeAppearanceName - Validate that a value names an app appearance
%   fovmanager.internal.mustBeAppearanceName(value) raises an error unless
%   value is "light" or "dark".

    mustBeTextScalar(value)
    mustBeMember(value, ["light", "dark"])
end
