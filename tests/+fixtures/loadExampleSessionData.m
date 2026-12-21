function data = loadExampleSessionData(sessionID, dataNames)
%loadExampleSessionData A data loader for tests, named in setup files
%   data = fixtures.loadExampleSessionData(sessionID, dataNames) returns a
%   struct with the field sessionID and a field for each of dataNames,
%   whose value is the name itself.

    arguments
        sessionID (1,1) string
        dataNames (1,:) string
    end

    data = struct("sessionID", sessionID);
    for dataName = dataNames
        data.(dataName) = dataName;
    end
end
