function setDataLoader(dataLoader)
%SETDATALOADER Configure the session-data loader for this MATLAB session.
%
%   The loader must accept a session identifier and a string array of data
%   names, then return a struct containing those fields.
%
%   A loader configured here is used instead of the one named by
%   DataLoader in the setup file, until MATLAB closes.
%
%   See also fovmanager.fileio.getdata, fovmanager.setup.Configuration

    arguments
        dataLoader (1,1) function_handle
    end

    setappdata(groot, "fovmanagerDataLoader", dataLoader)
end
