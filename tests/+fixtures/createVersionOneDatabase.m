function fovDb = createVersionOneDatabase()
%createVersionOneDatabase Two mice saved the way earlier versions saved them
%   fovDb = fixtures.createVersionOneDatabase() returns the struct array
%   that earlier versions of the FovManager saved as fovDb, with the field
%   names and classes of a real inventory: mouse 1234 has a round window
%   with one FoV of two sessions, and mouse 567 a trapezoidal window with
%   one FoV of one session whose image is not the session's.

    orientation = struct("isMirroredX", 0, "isMirroredY", 0, "theta", -90);
    sessions = struct("sessionID", {'m1234-20240131-01', 'm1234-20240201-01'}, ...
        "nRois", {42, []}, "depth", {250, []}, "fovImage", {uint8(magic(4)), uint8(eye(4) * 2)});
    fov = struct("alpha", [], "center", [2.2, -3.1], "currentSession", 'm1234-20240131-01', ...
        "depth", [240, 260], "edge", [2 -3; 2.4 -3; 2.4 -3.2; 2 -3.2], "image", uint8(magic(4)), ...
        "listOfSessions", sessions, "nRois", 42, "orientation", orientation, "shape", 'square');
    window = struct("alpha", [], "brainSurfaceAlphaMap", true(4), "center", [2, -3], ...
        "edge", [1 -3; 2 -2; 3 -3], "image", uint8(ones(4, 4, 3)), ...
        "orientation", orientation, "shape", 'Round 2.5mm', "fovArray", fov);

    secondFov = fov;
    secondFov.currentSession = 'm0567-20240305-01';
    secondFov.image = uint8(eye(4));
    secondFov.depth = [];
    secondFov.listOfSessions = struct("sessionID", 'm0567-20240305-01', "nRois", 10, ...
        "depth", 100, "fovImage", uint8(magic(4) + 1));
    secondWindow = window;
    secondWindow.shape = 'Trapezoidal 3x5mm';
    secondWindow.fovArray = secondFov;

    fovDb = struct("MouseId", {'1234', '567'}, "HeadbarLabel", {'HB-7', ''}, ...
        "Windows", {window, secondWindow}, "Injections", {struct.empty, struct.empty}, ...
        "Annotations", {struct.empty, struct.empty});
end
