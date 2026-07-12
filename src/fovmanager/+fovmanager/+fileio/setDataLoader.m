function setDataLoader(dataLoader)
%SETDATALOADER Configure the session-data loader for this MATLAB session.
%
%   The loader must accept a session identifier and a string array of data
%   names, then return a struct containing those fields.

    arguments
        dataLoader (1,1) function_handle
    end

    setappdata(groot, "fovmanagerDataLoader", dataLoader)
end
