classdef Inventory < handle
%Inventory - The subjects of a lab and what is placed on their brain maps
%   inventory = fovmanager.Inventory() creates an empty inventory.
%
%   An inventory holds six collections of records. Every record except a
%   subject holds the ID of its parent, and the inventory relates records
%   through these IDs:
%
%       Subject           SubjectId
%       CranialWindow     WindowId      -> SubjectId
%       FieldOfView       FovId         -> WindowId
%       ImagingSession    SessionId     -> FovId
%       InjectionSite     InjectionId   -> SubjectId
%       Annotation        AnnotationId  -> SubjectId
%
%   ADD checks that the parent of a record is in the inventory and that
%   its ID is unique, and generates the ID of a window, field of view,
%   injection site or annotation that has none. A SessionId can have a
%   record in more than one field of view, since one acquisition can
%   image several; the pair of SessionId and FovId is unique. REMOVE also
%   removes the records below the one removed. RENAMESUBJECT changes a
%   subject's ID together with the records filed under it.
%
%   Example:
%       inventory = fovmanager.Inventory();
%       inventory.add(fovmanager.model.Subject("1234"));
%       window = inventory.add(fovmanager.model.CranialWindow("1234", Center=[2, -3]));
%       fov = inventory.add(fovmanager.model.FieldOfView(window.WindowId, Center=[2.2, -3.1]));
%       inventory.add(fovmanager.model.ImagingSession("m1234-20240131-01", fov.FovId));
%       T = inventory.sessionTable();
%
%   An inventory is saved to and loaded from a MAT-file with SAVE and
%   fovmanager.Inventory.load. LOAD also reads the files of earlier
%   versions of the FovManager, which hold a variable named fovDb.
%
%   Inventory events:
%       RecordAdded   - A record was added (fovmanager.model.RecordEventData)
%       RecordRemoved - A record was removed (fovmanager.model.RecordEventData)
%
%   See also fovmanager.model.Record

    properties (SetAccess = private)
        Subjects (1,:) fovmanager.model.Subject = fovmanager.model.Subject.empty(1, 0)
        Windows (1,:) fovmanager.model.CranialWindow = fovmanager.model.CranialWindow.empty(1, 0)
        Fovs (1,:) fovmanager.model.FieldOfView = fovmanager.model.FieldOfView.empty(1, 0)
        Sessions (1,:) fovmanager.model.ImagingSession = fovmanager.model.ImagingSession.empty(1, 0)
        Injections (1,:) fovmanager.model.InjectionSite = fovmanager.model.InjectionSite.empty(1, 0)
        Annotations (1,:) fovmanager.model.Annotation = fovmanager.model.Annotation.empty(1, 0)

        FilePath (1,1) string = ""            % File the inventory was last loaded from or saved to
        FileFormatVersion (1,1) double = NaN  % Format version of that file when it was loaded
    end

    properties (Constant, Hidden)
        FormatVersion = 2  % Version of the inventory file format that save writes

        % Names of the collections, parents before children.
        CollectionNames = ["Subjects", "Windows", "Fovs", "Sessions", "Injections", "Annotations"]
    end

    events
        RecordAdded
        RecordRemoved
    end

    methods
        function save(obj, filePath, options)
        %save - Save the inventory to a MAT-file
        %   save(inventory, filePath) writes the inventory to filePath, in
        %   format version 2, and sets FilePath. It raises
        %   fovmanager:Inventory:WouldOverwriteVersion1 if filePath holds
        %   an inventory of an earlier version of the FovManager, which
        %   that version could no longer read once it is replaced.
        %
        %   save(..., OverwriteVersion1=true) replaces such a file.

            arguments
                obj (1,1) fovmanager.Inventory
                filePath (1,1) string {mustBeNonzeroLengthText}
                options.OverwriteVersion1 (1,1) logical = false
            end

            if ~options.OverwriteVersion1 && isfile(filePath) ...
                    && ismember("fovDb", string({whos("-file", filePath).name}))
                error("fovmanager:Inventory:WouldOverwriteVersion1", ...
                    "The file ""%s"" holds an inventory of an earlier version of " + ...
                    "the FovManager, which cannot read the format saved now. Save to " + ...
                    "another file, or pass OverwriteVersion1=true to replace it.", filePath)
            end

            fovInventory = fovmanager.internal.inventoryToFileData(obj);
            save(filePath, "fovInventory")
            obj.FilePath = filePath;
            obj.FileFormatVersion = obj.FormatVersion;
        end

        function record = add(obj, record)
        %add - Add a record to the inventory
        %   record = add(inventory, record) adds the record and returns it,
        %   with its ID generated if it had none. It raises
        %   fovmanager:Inventory:MissingParent if the parent of the record
        %   is not in the inventory, fovmanager:Inventory:DuplicateId if
        %   the ID is taken, and fovmanager:Inventory:AlreadyAdded if the
        %   record is in the inventory.

            arguments
                obj (1,1) fovmanager.Inventory
                record (1,1) fovmanager.model.Record
            end

            info = getRecordInfo(record);
            if any(obj.(info.Collection) == record)
                error("fovmanager:Inventory:AlreadyAdded", ...
                    "The %s ""%s"" is already in the inventory.", info.Noun, record.getId())
            end

            if info.ParentCollection ~= ""
                parentIds = getIds(obj.(info.ParentCollection), info.ParentIdName);
                if ~ismember(record.getParentId(), parentIds)
                    error("fovmanager:Inventory:MissingParent", ...
                        "The %s has the parent %s ""%s"", which is not in the inventory.", ...
                        info.Noun, info.ParentIdName, record.getParentId())
                end
            end

            existingIds = getIds(obj.(info.Collection), info.IdName);
            if info.IdPrefix ~= "" && record.(info.IdName) == ""
                newId = fovmanager.model.Record.generateId(info.IdPrefix);
                while ismember(newId, existingIds)
                    newId = fovmanager.model.Record.generateId(info.IdPrefix);
                end
                record.(info.IdName) = newId;
            elseif isa(record, "fovmanager.model.ImagingSession")
                existingFovIds = getIds(obj.Sessions, "FovId");
                if any(existingIds == record.SessionId & existingFovIds == record.FovId)
                    error("fovmanager:Inventory:DuplicateId", ...
                        "The session ""%s"" is already in the field of view ""%s"".", ...
                        record.SessionId, record.FovId)
                end
            elseif ismember(record.(info.IdName), existingIds)
                error("fovmanager:Inventory:DuplicateId", ...
                    "The inventory already has a %s with the %s ""%s"".", ...
                    info.Noun, info.IdName, record.(info.IdName))
            end

            obj.(info.Collection)(end+1) = record;
            obj.notify("RecordAdded", fovmanager.model.RecordEventData(record))
        end

        function remove(obj, record)
        %remove - Remove a record and the records below it
        %   remove(inventory, record) removes the record. Removing a
        %   subject also removes its windows, injection sites and
        %   annotations, removing a window removes its fields of view, and
        %   removing a field of view removes its sessions. The records
        %   below are removed first, each with a RecordRemoved event.

            arguments
                obj (1,1) fovmanager.Inventory
                record (1,1) fovmanager.model.Record
            end

            info = getRecordInfo(record);
            if ~any(obj.(info.Collection) == record)
                error("fovmanager:Inventory:NotInInventory", ...
                    "The %s ""%s"" is not in the inventory.", info.Noun, record.getId())
            end

            switch info.Collection
                case "Subjects"
                    children = [num2cell(obj.getWindows(record.SubjectId)), ...
                        num2cell(obj.getInjections(record.SubjectId)), ...
                        num2cell(obj.getAnnotations(record.SubjectId))];
                case "Windows"
                    children = num2cell(obj.getFovs(record.WindowId));
                case "Fovs"
                    children = num2cell(obj.getSessions(record.FovId));
                otherwise
                    % Sessions, injection sites and annotations have no
                    % records below them.
                    children = {};
            end
            for i = 1:numel(children)
                obj.remove(children{i})
            end

            if isa(record, "fovmanager.model.ImagingSession")
                fov = obj.Fovs(getIds(obj.Fovs, "FovId") == record.FovId);
                if ~isempty(fov) && fov.DisplayedSessionId == record.SessionId
                    fov.DisplayedSessionId = "";
                end
            end

            obj.(info.Collection)(obj.(info.Collection) == record) = [];
            obj.notify("RecordRemoved", fovmanager.model.RecordEventData(record))
        end

        function renameSubject(obj, subjectId, newSubjectId)
        %renameSubject - Change the ID of a subject and of the records filed under it
        %   renameSubject(inventory, subjectId, newSubjectId) sets the
        %   SubjectId of the subject, and of its windows, injection sites
        %   and annotations, to newSubjectId. It raises
        %   fovmanager:Inventory:NotInInventory if there is no subject with
        %   subjectId, and fovmanager:Inventory:DuplicateId if
        %   newSubjectId is taken by another subject.

            arguments
                obj (1,1) fovmanager.Inventory
                subjectId (1,1) string
                newSubjectId (1,1) string {mustBeNonzeroLengthText}
            end

            subject = obj.getSubject(subjectId);
            if isempty(subject)
                error("fovmanager:Inventory:NotInInventory", ...
                    "The subject ""%s"" is not in the inventory.", subjectId)
            end
            if newSubjectId == subjectId
                return
            end
            if ~isempty(obj.getSubject(newSubjectId))
                error("fovmanager:Inventory:DuplicateId", ...
                    "The inventory already has a subject with the SubjectId ""%s"".", newSubjectId)
            end

            children = [num2cell(obj.getWindows(subjectId)), ...
                num2cell(obj.getInjections(subjectId)), ...
                num2cell(obj.getAnnotations(subjectId))];
            for i = 1:numel(children)
                children{i}.SubjectId = newSubjectId;
            end
            subject.SubjectId = newSubjectId;
        end

        function subject = getSubject(obj, subjectId)
        %getSubject - The subject with an ID, or an empty array
            arguments
                obj (1,1) fovmanager.Inventory
                subjectId (1,1) string
            end
            subject = obj.Subjects(getIds(obj.Subjects, "SubjectId") == subjectId);
        end

        function windows = getWindows(obj, subjectId)
        %getWindows - The cranial windows of a subject
            arguments
                obj (1,1) fovmanager.Inventory
                subjectId (1,1) string
            end
            windows = obj.Windows(getIds(obj.Windows, "SubjectId") == subjectId);
        end

        function fovs = getFovs(obj, windowId)
        %getFovs - The fields of view in a cranial window
            arguments
                obj (1,1) fovmanager.Inventory
                windowId (1,1) string
            end
            fovs = obj.Fovs(getIds(obj.Fovs, "WindowId") == windowId);
        end

        function sessions = getSessions(obj, fovId)
        %getSessions - The imaging sessions of a field of view
            arguments
                obj (1,1) fovmanager.Inventory
                fovId (1,1) string
            end
            sessions = obj.Sessions(getIds(obj.Sessions, "FovId") == fovId);
        end

        function injections = getInjections(obj, subjectId)
        %getInjections - The injection sites of a subject
            arguments
                obj (1,1) fovmanager.Inventory
                subjectId (1,1) string
            end
            injections = obj.Injections(getIds(obj.Injections, "SubjectId") == subjectId);
        end

        function annotations = getAnnotations(obj, subjectId)
        %getAnnotations - The annotations of a subject
            arguments
                obj (1,1) fovmanager.Inventory
                subjectId (1,1) string
            end
            annotations = obj.Annotations(getIds(obj.Annotations, "SubjectId") == subjectId);
        end

        function [sessions, fovs, windows, subjects] = findSession(obj, sessionId)
        %findSession - The records of a session and the records above them
        %   [sessions, fovs, windows, subjects] = findSession(inventory,
        %   sessionId) returns every session record with the SessionId,
        %   and for each the field of view, window and subject it belongs
        %   to, as arrays of equal length. They are empty if the inventory
        %   has no session with the ID.

            arguments
                obj (1,1) fovmanager.Inventory
                sessionId (1,1) string
            end

            sessions = obj.Sessions(getIds(obj.Sessions, "SessionId") == sessionId);
            fovs = obj.getParents(sessions, obj.Fovs, "FovId");
            windows = obj.getParents(fovs, obj.Windows, "WindowId");
            subjects = obj.getParents(windows, obj.Subjects, "SubjectId");
        end

        function sessionTable = sessionTable(obj)
        %sessionTable - A table with a row for each session record
        %   T = sessionTable(inventory) returns a table with the variables
        %   SessionId, FovId, WindowId, SubjectId, FovCenterML and
        %   FovCenterAP (the center of the field of view on the map, in
        %   mm), SessionDepthUm, FovDepthUm and RoiCount. A missing number
        %   is NaN.

            sessions = obj.Sessions(:);
            fovs = obj.getParents(sessions, obj.Fovs, "FovId");
            windows = obj.getParents(fovs, obj.Windows, "WindowId");

            centers = reshape([fovs.Center], 2, [])';
            if isempty(centers)
                centers = zeros(0, 2);
            end

            sessionTable = table( ...
                getIds(sessions, "SessionId"), getIds(sessions, "FovId"), ...
                getIds(fovs, "WindowId"), getIds(windows, "SubjectId"), ...
                centers(:, 1), centers(:, 2), ...
                reshape([sessions.DepthUm], [], 1), reshape([fovs.DepthUm], [], 1), ...
                reshape([sessions.RoiCount], [], 1), ...
                'VariableNames', ["SessionId", "FovId", "WindowId", "SubjectId", ...
                    "FovCenterML", "FovCenterAP", "SessionDepthUm", "FovDepthUm", "RoiCount"]);
        end

        function image = getFovImage(obj, fov)
        %getFovImage - The image shown for a field of view
        %   image = getFovImage(inventory, fov) returns fov.Image if it is
        %   set, and otherwise the image of the session that
        %   fov.DisplayedSessionId names, or [] if there is none.

            arguments
                obj (1,1) fovmanager.Inventory
                fov (1,1) fovmanager.model.FieldOfView
            end

            image = fov.Image;
            if ~isempty(image) || fov.DisplayedSessionId == ""
                return
            end

            sessions = obj.getSessions(fov.FovId);
            session = sessions(getIds(sessions, "SessionId") == fov.DisplayedSessionId);
            if ~isempty(session)
                image = session.Image;
            end
        end
    end

    methods (Static)
        function obj = loadDefault()
        %loadDefault - Load the inventory named by the DefaultInventoryFile preference
        %   inventory = fovmanager.Inventory.loadDefault() loads the file
        %   that the DefaultInventoryFile preference names. It raises
        %   fovmanager:Inventory:NoDefaultInventory if the preference is
        %   empty or names a file that does not exist.
        %
        %   See also fovmanager.setpref

            filePath = fovmanager.getpref("DefaultInventoryFile");
            if filePath == "" || ~isfile(filePath)
                error("fovmanager:Inventory:NoDefaultInventory", ...
                    "No default inventory file is set, or it does not exist (""%s""). " + ...
                    "Set one with fovmanager.setpref(DefaultInventoryFile=filePath).", filePath)
            end
            obj = fovmanager.Inventory.load(filePath);
        end

        function obj = load(filePath)
        %load - Load an inventory from a MAT-file
        %   inventory = fovmanager.Inventory.load(filePath) reads an
        %   inventory saved with save, or one saved by an earlier version
        %   of the FovManager, which fovmanager.internal.readInventoryV1
        %   converts. FilePath and FileFormatVersion record the file and
        %   its format version.

            arguments
                filePath (1,1) string {mustBeFile}
            end

            variableNames = string({whos("-file", filePath).name});
            if ismember("fovInventory", variableNames)
                fileContents = load(filePath, "fovInventory");
                obj = fovmanager.internal.fileDataToInventory(fileContents.fovInventory);
                formatVersion = fileContents.fovInventory.FormatVersion;
            elseif ismember("fovDb", variableNames)
                fileContents = load(filePath, "fovDb");
                obj = fovmanager.internal.readInventoryV1(fileContents.fovDb);
                formatVersion = 1;
            else
                error("fovmanager:Inventory:NotAnInventoryFile", ...
                    "The file ""%s"" holds no inventory: it has no variable named " + ...
                    "fovInventory or fovDb.", filePath)
            end

            obj.FilePath = filePath;
            obj.FileFormatVersion = formatVersion;
        end
    end

    methods (Access = private)
        function parents = getParents(~, records, candidates, parentIdName)
        % getParents - The parent of each record, in the order of the records
            parentIds = getIds(records, parentIdName);
            candidateIds = getIds(candidates, parentIdName);
            [~, parentIndex] = ismember(parentIds, candidateIds);
            parents = reshape(candidates(parentIndex), 1, []);
        end
    end
end

function ids = getIds(records, idName)
% getIds - The values of an ID property of records, as a string column
    if isempty(records)
        ids = strings(0, 1);
    else
        ids = reshape([records.(idName)], [], 1);
    end
end

function info = getRecordInfo(record)
% getRecordInfo - Where a record is kept and how it relates to its parent
    switch class(record)
        case "fovmanager.model.Subject"
            info = makeInfo("Subjects", "subject", "SubjectId", "", "", "");
        case "fovmanager.model.CranialWindow"
            info = makeInfo("Windows", "window", "WindowId", "Subjects", "SubjectId", "window");
        case "fovmanager.model.FieldOfView"
            info = makeInfo("Fovs", "field of view", "FovId", "Windows", "WindowId", "fov");
        case "fovmanager.model.ImagingSession"
            info = makeInfo("Sessions", "session", "SessionId", "Fovs", "FovId", "");
        case "fovmanager.model.InjectionSite"
            info = makeInfo("Injections", "injection site", "InjectionId", "Subjects", "SubjectId", "injection");
        case "fovmanager.model.Annotation"
            info = makeInfo("Annotations", "annotation", "AnnotationId", "Subjects", "SubjectId", "annotation");
        otherwise
            error("fovmanager:Inventory:UnknownRecord", ...
                "An inventory does not hold records of the class %s.", class(record))
    end
end

function info = makeInfo(collection, noun, idName, parentCollection, parentIdName, idPrefix)
% makeInfo - A struct describing one kind of record
    info = struct("Collection", collection, "Noun", noun, "IdName", idName, ...
        "ParentCollection", parentCollection, "ParentIdName", parentIdName, ...
        "IdPrefix", idPrefix);
end
