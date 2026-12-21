function sessionIds = parseSessionIds(text)
%parseSessionIds - Split text holding one or more session IDs into the IDs
%   sessionIds = fovmanager.utility.parseSessionIds(text) returns the
%   session IDs in text as a 1-by-N cell array of character vectors. IDs
%   may be separated by commas, white space or both, and quotes around
%   them are removed, so a list copied from MATLAB code or a spreadsheet
%   can be pasted as it is. Empty text gives an empty cell array.
%
%   Example:
%       fovmanager.utility.parseSessionIds("'m1234-20240131-01', m1234-20240201-01")
%       % returns {'m1234-20240131-01', 'm1234-20240201-01'}

    arguments
        text {mustBeTextScalar}
    end

    parts = regexp(char(text), "[,\s]+", "split");
    parts = erase(parts, ["'", """"]);
    sessionIds = parts(~cellfun(@isempty, parts));
    sessionIds = reshape(sessionIds, 1, []);
end
