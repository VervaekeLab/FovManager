function warnDeprecated(functionName, replacement)
%warnDeprecated - Warn once per MATLAB session that a function is deprecated
%   fovmanager.internal.warnDeprecated(functionName, replacement) issues
%   the warning fovmanager:deprecated:<name>, where <name> is the last part
%   of functionName, saying what to use instead. Each function warns the
%   first time it is called in a MATLAB session, so that a script calling
%   it in a loop is not flooded.

    arguments
        functionName (1,1) string
        replacement (1,1) string
    end

    persistent warnedNames
    if isempty(warnedNames)
        warnedNames = strings(0, 1);
    end
    if ismember(functionName, warnedNames)
        return
    end
    warnedNames(end+1, 1) = functionName;

    nameParts = split(functionName, ".");
    warning("fovmanager:deprecated:" + nameParts(end), ...
        "%s is deprecated and will be removed in a later version. Use %s instead.", ...
        functionName, replacement)
end
