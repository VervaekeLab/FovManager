classdef Configuration
%Configuration - Description of the experimental setup the FovManager is used with
%   A setup is the equipment and the conventions of a lab: how the
%   microscope orients its images, for example. It is described in a JSON
%   file that can be shared by everyone who uses the same setup, and the
%   preference SetupFile selects the file to use. Without one, the
%   built-in resources/setups/default.json applies.
%
%   A setup file needs only the fields that differ from the default
%   setup, and must state the version of the format it is written in:
%
%       {
%           "SchemaVersion": 1,
%           "Name": "Two-photon rig 1",
%           "DataLoader": "mylab.fovmanager.loadSessionData",
%           "Identifiers": {
%               "SubjectIdPattern": "\\d{3,4}",
%               "SessionIdPattern": "m\\d{4}-\\d{8}-\\d{2}"
%           },
%           "Microscope": {
%               "FovSizeAtZoomOne": [1000, 1000],
%               "ZoomFactors": [1, 1.5, 2, 3, 4],
%               "ImageOrientation": {
%                   "FlipHorizontal": false,
%                   "FlipVertical": false,
%                   "RotationAngle": -90
%               }
%           }
%       }
%
%       Field                                  Property
%       -------------------------------------  ----------------------------
%       Name                                   Name
%       DataLoader                             DataLoader
%       Identifiers.SubjectIdPattern           SubjectIdPattern
%       Identifiers.SessionIdPattern           SessionIdPattern
%       Microscope.FovSizeAtZoomOne (um)       FovSizeAtZoomOne
%       Microscope.ZoomFactors                 ZoomFactors
%       Microscope.ImageOrientation
%           .FlipHorizontal (logical)          ImageFlipHorizontal
%           .FlipVertical (logical)            ImageFlipVertical
%           .RotationAngle (degrees)           ImageRotationAngle
%
%   DataLoader is the name of a function on the MATLAB path that loads
%   the data of a session, called as fovmanager.fileio.setDataLoader
%   describes. An empty name means that no loader is configured.
%
%   An ID pattern is a regular expression that a whole ID must match, as
%   in regexp. An empty pattern accepts any ID that is not empty. In JSON,
%   a backslash in a pattern is written twice. regexp does not reject a
%   malformed pattern, which then matches no ID.
%
%   FovSizeAtZoomOne is the width and height of the field of view at zoom
%   factor 1, in micrometers; one number gives a square field of view. The
%   size at another zoom factor is this size divided by the factor.
%   ZoomFactors are the factors offered when a FoV is added.
%
%   The image orientation is applied to new FoVs: their image is mirrored
%   and rotated, and so is the outline of a non-square FoV.
%
%   Configuration methods:
%       isValidSubjectId   - Whether an ID matches the subject ID pattern
%       isValidSessionId   - Whether an ID matches the session ID pattern
%       fromFile           - Read the setup described in a file
%       current            - The setup selected with the SetupFile preference
%       getDefaultFilePath - Path of the built-in default setup file
%
%   See also fovmanager.setpref, fovmanager.utility.Preferences

    properties (SetAccess = private)
        FilePath (1,1) string = ""            % File the setup was read from
        Name (1,1) string = ""                % Name of the setup
        DataLoader (1,1) string = ""          % Function that loads the data of a session
        SubjectIdPattern (1,1) string = ""    % Pattern that subject IDs must match
        SessionIdPattern (1,1) string = ""    % Pattern that session IDs must match
        FovSizeAtZoomOne (1,2) double {mustBePositive, mustBeFinite} = [1, 1]  % Width and height of the field of view at zoom 1, in um
        ZoomFactors (1,:) double {mustBeNonempty, mustBePositive, mustBeFinite} = 1  % Zoom factors offered for a new FoV
        ImageFlipHorizontal (1,1) logical = false  % Mirror new FoV images horizontally
        ImageFlipVertical (1,1) logical = false    % Mirror new FoV images vertically
        ImageRotationAngle (1,1) double {mustBeFinite} = 0  % Rotation of new FoV images, in degrees
    end

    properties (Constant, Hidden)
        SchemaVersion = 1  % Version of the setup file format this class reads

        % Each row is a field path in a setup file and the property that
        % holds its value.
        FieldMap = {
            "Name",                                          "Name"
            "DataLoader",                                    "DataLoader"
            ["Identifiers", "SubjectIdPattern"],             "SubjectIdPattern"
            ["Identifiers", "SessionIdPattern"],             "SessionIdPattern"
            ["Microscope", "FovSizeAtZoomOne"],              "FovSizeAtZoomOne"
            ["Microscope", "ZoomFactors"],                   "ZoomFactors"
            ["Microscope", "ImageOrientation", "FlipHorizontal"], "ImageFlipHorizontal"
            ["Microscope", "ImageOrientation", "FlipVertical"],   "ImageFlipVertical"
            ["Microscope", "ImageOrientation", "RotationAngle"],  "ImageRotationAngle"
        }
    end

    methods
        function tf = isValidSubjectId(obj, subjectId)
        %isValidSubjectId - Whether an ID matches the subject ID pattern
        %   tf = isValidSubjectId(setup, subjectId) is true when subjectId
        %   is not empty and, if the setup has a SubjectIdPattern, the
        %   whole ID matches it.

            arguments
                obj (1,1) fovmanager.setup.Configuration
                subjectId (1,1) string
            end

            tf = matchesPattern(subjectId, obj.SubjectIdPattern);
        end

        function tf = isValidSessionId(obj, sessionId)
        %isValidSessionId - Whether an ID matches the session ID pattern
        %   tf = isValidSessionId(setup, sessionId) is true when sessionId
        %   is not empty and, if the setup has a SessionIdPattern, the
        %   whole ID matches it.

            arguments
                obj (1,1) fovmanager.setup.Configuration
                sessionId (1,1) string
            end

            tf = matchesPattern(sessionId, obj.SessionIdPattern);
        end
    end

    methods (Static)
        function obj = fromFile(filePath)
        %fromFile - Read the setup described in a file
        %   setup = fovmanager.setup.Configuration.fromFile(filePath) reads
        %   the JSON setup file at filePath. A field the file leaves out
        %   takes its value from the default setup. An unknown field, a
        %   value of the wrong type, or a SchemaVersion other than the one
        %   this class reads raises fovmanager:setup:InvalidSetupFile.

            arguments
                filePath (1,1) string {mustBeFile}
            end

            defaultFilePath = fovmanager.setup.Configuration.getDefaultFilePath();
            setupData = readSetupFile(defaultFilePath);

            if ~strcmp(filePath, defaultFilePath)
                fileData = readSetupFile(filePath);
                setupData = mergeSetupData(setupData, fileData, filePath, strings(1, 0));

                % A setup without a name of its own is named after its file,
                % rather than taking the name of the default setup.
                if ~isfield(fileData, "Name")
                    [~, setupData.Name] = fileparts(filePath);
                end
            end

            obj = fovmanager.setup.Configuration();
            obj.FilePath = filePath;

            fieldMap = fovmanager.setup.Configuration.FieldMap;
            for i = 1:height(fieldMap)
                [fieldPath, propertyName] = fieldMap{i, :};
                value = getFieldValue(setupData, fieldPath);
                try
                    % A typed property converts text to numbers by
                    % character code, so the type is checked first.
                    mustHaveTypeOf(value, obj.(propertyName))
                    obj.(propertyName) = value;
                catch ME
                    error("fovmanager:setup:InvalidSetupFile", ...
                        "The value of %s in the setup file ""%s"" is not valid: %s", ...
                        strjoin(fieldPath, "."), filePath, ME.message)
                end
            end
        end

        function obj = current()
        %current - The setup selected with the SetupFile preference
        %   setup = fovmanager.setup.Configuration.current() reads the file
        %   that the SetupFile preference names, or the default setup file
        %   when the preference is empty. The file is read on every call,
        %   so a change to it applies the next time the setup is used.

            setupFile = fovmanager.getpref("SetupFile");
            if setupFile == ""
                setupFile = fovmanager.setup.Configuration.getDefaultFilePath();
            elseif ~isfile(setupFile)
                error("fovmanager:setup:SetupFileNotFound", ...
                    "The setup file ""%s"" named by the SetupFile preference does not exist. " + ...
                    "Set the preference to an existing file, or to """" for the default " + ...
                    "setup, with fovmanager.setpref(SetupFile=...).", setupFile)
            end
            obj = fovmanager.setup.Configuration.fromFile(setupFile);
        end

        function filePath = getDefaultFilePath()
        %getDefaultFilePath - Path of the built-in default setup file
            toolboxFolder = fileparts(fovmanager.getPackageRoot());
            filePath = string(fullfile(toolboxFolder, "resources", "setups", "default.json"));
        end
    end
end

function setupData = readSetupFile(filePath)
% readSetupFile - The decoded contents of a setup file, with a checked version
    try
        setupData = jsondecode(fileread(filePath));
    catch ME
        error("fovmanager:setup:InvalidSetupFile", ...
            "The setup file ""%s"" is not valid JSON: %s", filePath, ME.message)
    end

    schemaVersion = fovmanager.setup.Configuration.SchemaVersion;
    if ~isstruct(setupData) || ~isfield(setupData, "SchemaVersion") ...
            || ~isequal(setupData.SchemaVersion, schemaVersion)
        error("fovmanager:setup:InvalidSetupFile", ...
            "The setup file ""%s"" must have the field ""SchemaVersion"": %d.", ...
            filePath, schemaVersion)
    end
end

function setupData = mergeSetupData(setupData, overrides, filePath, parentPath)
% mergeSetupData - The setup data with the fields of a setup file replaced
    for fieldName = reshape(string(fieldnames(overrides)), 1, [])
        fieldPath = [parentPath, fieldName];
        if ~isfield(setupData, fieldName)
            error("fovmanager:setup:InvalidSetupFile", ...
                "The setup file ""%s"" has the unknown field %s. Valid fields here are: %s.", ...
                filePath, strjoin(fieldPath, "."), strjoin(string(fieldnames(setupData)), ", "))
        end

        if isstruct(setupData.(fieldName)) && isstruct(overrides.(fieldName))
            setupData.(fieldName) = mergeSetupData(setupData.(fieldName), ...
                overrides.(fieldName), filePath, fieldPath);
        elseif isstruct(setupData.(fieldName))
            error("fovmanager:setup:InvalidSetupFile", ...
                "The field %s in the setup file ""%s"" must be an object.", ...
                strjoin(fieldPath, "."), filePath)
        else
            setupData.(fieldName) = overrides.(fieldName);
        end
    end
end

function mustHaveTypeOf(value, exampleValue)
% mustHaveTypeOf - Validate that a decoded value is of the kind a property holds
    if islogical(exampleValue)
        isValid = islogical(value);
        typeName = "true or false";
    elseif isnumeric(exampleValue)
        isValid = isnumeric(value);
        typeName = "a number";
    else
        isValid = ischar(value) || isstring(value);
        typeName = "text";
    end

    if ~isValid
        error("fovmanager:setup:WrongValueType", "The value must be %s.", typeName)
    end
end

function tf = matchesPattern(identifier, pattern)
% matchesPattern - Whether a whole ID matches a pattern, or any ID for an empty pattern
    tf = strlength(identifier) > 0;
    if tf && pattern ~= ""
        tf = ~isempty(regexp(identifier, "^(?:" + pattern + ")$", "once"));
    end
end

function value = getFieldValue(setupData, fieldPath)
% getFieldValue - The value at a field path of decoded setup data
    value = setupData;
    for fieldName = fieldPath
        value = value.(fieldName);
    end
end
