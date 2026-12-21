function preference = getpref(preferenceName)
%getpref - Get the preferences of the FovManager
%   preferences = fovmanager.getpref() returns a
%   fovmanager.utility.Preferences object, whose properties are the
%   preferences. A value assigned to one of them is saved like one set
%   with fovmanager.setpref.
%
%   value = fovmanager.getpref(preferenceName) returns the value of one
%   preference.
%
%   See also fovmanager.setpref, fovmanager.utility.Preferences

    arguments
        preferenceName (1,1) string {mustBePreferenceName} = missing
    end

    preference = fovmanager.utility.Preferences();

    if ~ismissing(preferenceName)
        preference = preference.(preferenceName);
    end
end

function mustBePreferenceName(preferenceName)
    % Without a name, getpref returns every preference.
    if ~ismissing(preferenceName)
        fovmanager.utility.Preferences.assertIsPreferenceName(preferenceName)
    end
end
