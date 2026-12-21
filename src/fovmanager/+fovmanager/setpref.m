function preferences = setpref(preferenceValues, options)
%setpref - Set preferences of the FovManager
%   fovmanager.setpref(Name=Value) sets one or more preferences and saves
%   them, so that they also apply in later MATLAB sessions. The names are
%   those of the properties of fovmanager.utility.Preferences, whose help
%   describes each preference.
%
%   fovmanager.setpref(...,Scope=SCOPE) also specifies how long the values
%   apply. SCOPE must be:
%       "personal"  - (default) Save the values for later sessions.
%       "temporary" - Apply the values until MATLAB closes, leaving the
%                     saved ones as they are. A temporary value takes
%                     precedence over a saved one, so use this to try a
%                     preference without changing what is configured.
%
%   preferences = fovmanager.setpref(...) also returns a
%   fovmanager.utility.Preferences object.
%
%   See also fovmanager.getpref, fovmanager.utility.Preferences

    arguments
        preferenceValues.?fovmanager.utility.Preferences
        options.Scope (1,1) string ...
            {mustBeMember(options.Scope, ["personal", "temporary"])} = "personal"
    end

    preferenceObject = fovmanager.utility.Preferences();

    if options.Scope == "temporary"
        nameValuePairs = namedargs2cell(preferenceValues);
        preferenceObject.setTemporaryValue(nameValuePairs{:})
    else
        preferenceNames = string(fieldnames(preferenceValues));
        for preferenceName = reshape(preferenceNames, 1, [])
            preferenceObject.(preferenceName) = preferenceValues.(preferenceName);
        end
    end

    % Returned only when asked for, so that a call without a semicolon
    % does not display the preferences.
    if nargout > 0
        preferences = preferenceObject;
    end
end
