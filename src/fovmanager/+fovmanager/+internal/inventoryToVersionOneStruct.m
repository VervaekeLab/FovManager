function fovDb = inventoryToVersionOneStruct(inventory)
%inventoryToVersionOneStruct - An inventory as the struct earlier versions used
%   fovDb = fovmanager.internal.inventoryToVersionOneStruct(inventory)
%   returns the inventory as the struct array earlier versions of the
%   FovManager saved, with one element per subject and the windows, FoVs
%   and sessions nested in it. The deprecated query methods of
%   fovmanager.App read it, so that they work on inventories of either
%   format. A missing number is [] and an injection depth is text, as
%   earlier versions stored them.
%
%   See also fovmanager.internal.readInventoryV1

    arguments
        inventory (1,1) fovmanager.Inventory
    end

    fovDb = mapToStruct(@(subject) subjectStruct(inventory, subject), inventory.Subjects);
    if isempty(fovDb)
        fovDb = struct("MouseId", {}, "HeadbarLabel", {}, "Windows", {}, ...
            "Injections", {}, "Annotations", {});
    end
end

function S = subjectStruct(inventory, subject)
    S = struct("MouseId", char(subject.SubjectId), "HeadbarLabel", char(subject.Label), ...
        "Windows", mapToStruct(@(window) windowStruct(inventory, window), ...
            inventory.getWindows(subject.SubjectId)), ...
        "Injections", mapToStruct(@injectionStruct, inventory.getInjections(subject.SubjectId)), ...
        "Annotations", mapToStruct(@annotationStruct, inventory.getAnnotations(subject.SubjectId)));
end

function S = windowStruct(inventory, window)
    fovs = mapToStruct(@(fov) fovStruct(inventory, fov), inventory.getFovs(window.WindowId));
    S = struct("alpha", [], "brainSurfaceAlphaMap", window.SurfaceImageMask, ...
        "center", window.Center, "edge", window.Outline, "image", window.SurfaceImage, ...
        "orientation", orientationStruct(window.Orientation), "shape", char(window.Shape), ...
        "fovArray", fovs);
end

function S = fovStruct(inventory, fov)
    sessions = inventory.getSessions(fov.FovId);
    sessionList = mapToStruct(@sessionStruct, sessions);
    if isempty(sessionList)
        sessionList = struct("sessionID", {}, "nRois", {}, "depth", {}, "fovImage", {});
    end

    displayed = sessions([sessions.SessionId] == fov.DisplayedSessionId);
    roiCount = [];
    if isscalar(displayed)
        roiCount = emptyIfNaN(displayed.RoiCount);
    end

    S = struct("alpha", [], "center", fov.Center, "currentSession", char(fov.DisplayedSessionId), ...
        "depth", emptyIfNaN(fov.DepthUm), "edge", fov.Outline, ...
        "image", inventory.getFovImage(fov), "listOfSessions", sessionList, ...
        "nRois", roiCount, "orientation", orientationStruct(fov.Orientation), ...
        "shape", char(fov.Shape));
end

function S = sessionStruct(session)
    S = struct("sessionID", char(session.SessionId), "nRois", emptyIfNaN(session.RoiCount), ...
        "depth", emptyIfNaN(session.DepthUm), "fovImage", session.Image);
end

function S = injectionStruct(injection)
    depthText = '';
    if ~isnan(injection.DepthUm)
        depthText = num2str(injection.DepthUm);
    end
    S = struct("name", char(injection.Substance), "color", injection.Color, ...
        "spread", emptyIfNaN(injection.SpreadUm), "volume", emptyIfNaN(injection.VolumeNl), ...
        "depth", depthText, "center", injection.Center, "shape", 'sphere', ...
        "edge", zeros(0, 2), "image", [], "alpha", [], ...
        "orientation", orientationStruct(fovmanager.model.Orientation()));
end

function S = annotationStruct(annotation)
    % Earlier versions kept the half extent of the outline, in um, as the radius.
    radius = [];
    if ~isempty(annotation.Outline)
        radius = (max(annotation.Outline, [], 1) - min(annotation.Outline, [], 1)) / 2 * 1000;
    end
    S = struct("name", char(annotation.Name), "color", annotation.Color, "radius", radius, ...
        "center", annotation.Center, "shape", char(annotation.Shape), "edge", annotation.Outline, ...
        "image", annotation.Image, "alpha", [], ...
        "orientation", orientationStruct(annotation.Orientation));
end

function S = orientationStruct(orientation)
    S = struct("isMirroredX", orientation.FlipHorizontal, ...
        "isMirroredY", orientation.FlipVertical, "theta", orientation.RotationAngle);
end

function value = emptyIfNaN(value)
    if isnan(value)
        value = [];
    end
end

function S = mapToStruct(convert, records)
% mapToStruct - A struct array with an element converted from each record
    S = struct.empty;
    if ~isempty(records)
        elements = arrayfun(convert, records, "UniformOutput", false);
        S = [elements{:}];
    end
end
