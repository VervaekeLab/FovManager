function inventory = readInventoryV1(fovDb)
%readInventoryV1 - Convert an inventory saved by an earlier version of the FovManager
%   inventory = fovmanager.internal.readInventoryV1(fovDb) creates a
%   fovmanager.Inventory from fovDb, the struct array earlier versions
%   saved with one element per mouse. Windows, FoVs and sessions are
%   nested in it, so the records get generated IDs and the IDs of the
%   records they were nested in.
%
%   Fields that earlier versions renamed are read under both names
%   (image or brainSurfaceImage, brainSurfaceAlphaMap or
%   brainSurfaceAlpha, image or fovImage), a list of sessions saved as
%   session IDs gives sessions without data, and an annotation saved as
%   an object is read through its properties. A depth or ROI count saved
%   as several values becomes their mean, as the app showed it. A FoV
%   image that equals the image of the FoV's current session is not kept,
%   since the session holds it.
%
%   Warnings name what is not converted as saved:
%     fovmanager:Inventory:SessionInSeveralSubjects - a session ID is
%         filed under more than one mouse
%     fovmanager:Inventory:DuplicateSessionInFov - a FoV lists a session
%         twice; the first is kept
%     fovmanager:Inventory:InvalidLegacyValue - a value that is not a
%         number where one is expected becomes NaN
%
%   A mouse ID that is empty or appears twice raises an error, since
%   records could not be filed under it.
%
%   See also fovmanager.Inventory.load

    arguments
        fovDb struct
    end

    inventory = fovmanager.Inventory();

    for i = 1:numel(fovDb)
        mouse = fovDb(i);
        subjectId = string(textOf(mouse.MouseId));
        inventory.add(fovmanager.model.Subject(subjectId, ...
            Label=textOf(getField(mouse, "HeadbarLabel", ""))));

        windows = getField(mouse, "Windows", struct.empty);
        for j = 1:numel(windows)
            addWindow(inventory, subjectId, toStruct(windows(j)))
        end

        injections = getField(mouse, "Injections", struct.empty);
        for j = 1:numel(injections)
            addInjection(inventory, subjectId, toStruct(injections(j)))
        end

        annotations = getField(mouse, "Annotations", struct.empty);
        for j = 1:numel(annotations)
            addAnnotation(inventory, subjectId, toStruct(annotations(j)))
        end
    end

    warnAboutSessionsInSeveralSubjects(inventory)
end

function addWindow(inventory, subjectId, windowData)
% addWindow - Add a window and its FoVs
    window = inventory.add(fovmanager.model.CranialWindow(subjectId, ...
        Shape=textOf(getField(windowData, "shape", "")), ...
        Center=getField(windowData, "center", [0, 0]), ...
        Outline=getField(windowData, "edge", zeros(0, 2)), ...
        Orientation=toOrientation(getField(windowData, "orientation", struct())), ...
        SurfaceImage=getField(windowData, ["image", "brainSurfaceImage"], []), ...
        SurfaceImageMask=getField(windowData, ["brainSurfaceAlphaMap", "brainSurfaceAlpha"], [])));

    fovs = getField(windowData, "fovArray", struct.empty);
    for k = 1:numel(fovs)
        addFov(inventory, window.WindowId, toStruct(fovs(k)))
    end
end

function addFov(inventory, windowId, fovData)
% addFov - Add a FoV and its sessions
    fov = inventory.add(fovmanager.model.FieldOfView(windowId, ...
        Shape=textOf(getField(fovData, "shape", "square")), ...
        Center=getField(fovData, "center", [0, 0]), ...
        Outline=getField(fovData, "edge", zeros(0, 2)), ...
        Orientation=toOrientation(getField(fovData, "orientation", struct())), ...
        DepthUm=meanOf(getField(fovData, "depth", []), "FoV depth"), ...
        DisplayedSessionId=textOf(getField(fovData, "currentSession", ""))));

    sessions = getField(fovData, "listOfSessions", struct.empty);
    if iscell(sessions)
        sessions = struct("sessionID", reshape(sessions, 1, []));
    end

    for m = 1:numel(sessions)
        sessionId = string(textOf(sessions(m).sessionID));
        if ~isempty(inventory.getSessions(fov.FovId)) ...
                && ismember(sessionId, [inventory.getSessions(fov.FovId).SessionId])
            warning("fovmanager:Inventory:DuplicateSessionInFov", ...
                "A FoV lists the session ""%s"" more than once. The first is kept.", sessionId)
            continue
        end
        inventory.add(fovmanager.model.ImagingSession(sessionId, fov.FovId, ...
            DepthUm=meanOf(getField(sessions(m), "depth", []), "session depth"), ...
            RoiCount=meanOf(getField(sessions(m), "nRois", []), "ROI count"), ...
            Image=getField(sessions(m), "fovImage", [])));
    end

    fovImage = getField(fovData, ["image", "fovImage"], []);
    displayedImage = inventory.getFovImage(fov);
    if ~isequal(fovImage, displayedImage)
        fov.Image = fovImage;
    end
end

function addInjection(inventory, subjectId, injectionData)
% addInjection - Add an injection site
    inventory.add(fovmanager.model.InjectionSite(subjectId, ...
        Substance=textOf(getField(injectionData, "name", "")), ...
        Color=getField(injectionData, "color", "c"), ...
        Center=getField(injectionData, "center", [0, 0]), ...
        VolumeNl=meanOf(getField(injectionData, "volume", []), "injection volume"), ...
        DepthUm=meanOf(getField(injectionData, "depth", []), "injection depth"), ...
        SpreadUm=meanOf(getField(injectionData, "spread", []), "injection spread")));
end

function addAnnotation(inventory, subjectId, annotationData)
% addAnnotation - Add an annotation
    inventory.add(fovmanager.model.Annotation(subjectId, ...
        Name=textOf(getField(annotationData, "name", "")), ...
        Shape=textOf(getField(annotationData, "shape", "circle")), ...
        Center=getField(annotationData, "center", [0, 0]), ...
        Outline=getField(annotationData, "edge", zeros(0, 2)), ...
        Orientation=toOrientation(getField(annotationData, "orientation", struct())), ...
        Color=getField(annotationData, "color", "k"), ...
        Image=getField(annotationData, "image", [])));
end

function warnAboutSessionsInSeveralSubjects(inventory)
% warnAboutSessionsInSeveralSubjects - Warn once per session filed under several mice
    sessionTable = inventory.sessionTable();
    for sessionId = unique(sessionTable.SessionId)'
        subjectIds = unique(sessionTable.SubjectId(sessionTable.SessionId == sessionId));
        if numel(subjectIds) > 1
            warning("fovmanager:Inventory:SessionInSeveralSubjects", ...
                "The session ""%s"" is filed under the mice %s. Remove it from the " + ...
                "mouse it does not belong to.", sessionId, strjoin(subjectIds, ", "))
        end
    end
end

function value = getField(S, fieldNames, defaultValue)
% getField - The value of the first of the fields that S has, or a default
    for fieldName = fieldNames
        if isfield(S, fieldName)
            value = S.(fieldName);
            return
        end
    end
    value = defaultValue;
end

function S = toStruct(element)
% toStruct - A saved map object as a struct, whether saved as a struct or an object
%   A map object keeps the property names of the struct, so its public
%   properties are read as fields.
    if isstruct(element)
        S = element;
    elseif isa(element, "fovmanager.mapobject.BaseObject")
        S = struct();
        for propertyName = reshape(string(properties(element)), 1, [])
            S.(propertyName) = element.(propertyName);
        end
    else
        error("fovmanager:Inventory:UnknownLegacyElement", ...
            "The inventory holds a map object of the class %s, which cannot be read.", ...
            class(element))
    end
end

function text = textOf(value)
% textOf - A saved value as text: char and string as they are, numbers as digits
    if isnumeric(value) && isscalar(value)
        text = string(num2str(value));
    elseif isempty(value)
        text = "";
    else
        text = string(value);
    end
end

function value = meanOf(savedValue, description)
% meanOf - A saved number, the mean of several, or NaN when there is none
    if isempty(savedValue)
        value = NaN;
    elseif ischar(savedValue) || isstring(savedValue)
        value = str2double(savedValue);
        if isnan(value)
            warning("fovmanager:Inventory:InvalidLegacyValue", ...
                "The %s ""%s"" is not a number and is not kept.", description, savedValue)
        end
    elseif isnumeric(savedValue) || islogical(savedValue)
        value = mean(double(savedValue(:)), "omitnan");
    else
        warning("fovmanager:Inventory:InvalidLegacyValue", ...
            "The %s, saved as %s, is not a number and is not kept.", description, class(savedValue))
        value = NaN;
    end
end

function orientation = toOrientation(savedOrientation)
% toOrientation - An orientation from the struct earlier versions saved
    orientation = fovmanager.model.Orientation( ...
        FlipHorizontal=logical(getField(savedOrientation, "isMirroredX", false)), ...
        FlipVertical=logical(getField(savedOrientation, "isMirroredY", false)), ...
        RotationAngle=double(getField(savedOrientation, "theta", 0)));
end
