function warnOncePerSession(key, warningId, message, varargin)
%warnOncePerSession - Issue a warning the first time in a MATLAB session for a key
%   fovmanager.internal.warnOncePerSession(key, warningId, message, ...)
%   issues warning(warningId, message, ...) unless it was issued for key
%   before in this MATLAB session. Use it for a warning about a lasting
%   condition that would otherwise repeat on every use, such as an atlas
%   whose bregma is not known.

    arguments
        key (1,1) string
        warningId (1,1) string
        message (1,1) string
    end
    arguments (Repeating)
        varargin
    end

    persistent warnedKeys
    if isempty(warnedKeys)
        warnedKeys = strings(0, 1);
    end
    if ismember(key, warnedKeys)
        return
    end
    warnedKeys(end+1, 1) = key;

    warning(warningId, message, varargin{:})
end
