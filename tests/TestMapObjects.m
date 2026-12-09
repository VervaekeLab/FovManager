classdef TestMapObjects < matlab.unittest.TestCase
%TestMapObjects Verify map objects built from structs, without plotting.

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourcePath = fullfile(repositoryRoot, "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
        end
    end

    methods (Test)
        function displayNameIsCharForEveryMapObject(testCase)
            % Graphics tags are built as [displayName, ' Outline'], which
            % gives a string array instead of one tag if the name is a
            % string. Handles are found again by that tag, so the name
            % itself is checked too.
            mapObjects = { ...
                fovmanager.mapobject.Annotation(struct("center", [0, 0], ...
                    "shape", "circle", "radius", 100, "color", "k"))
                fovmanager.mapobject.CranialWindow(struct("center", [0, 0], ...
                    "shape", "Round 2.5mm", "edge", [0, 0]))
                fovmanager.mapobject.FoV(struct("center", [0, 0], ...
                    "shape", "square", "edge", [0, 0]))
                fovmanager.mapobject.InjectionSpot(struct("center", [0, 0], ...
                    "shape", "sphere", "spread", 100))
            };

            keywords = ["", "class"];
            % One row per map object, one column per keyword.
            expectedNames = [ ...
                "Annotation", "Annotation"
                "Window", "Cranial Window"
                "Fov", "FoV"
                "Injection", "Injection Spot"
            ];

            for i = 1:numel(mapObjects)
                for j = 1:numel(keywords)
                    displayName = mapObjects{i}.getDisplayName(char(keywords(j)));
                    diagnostic = sprintf("%s.getDisplayName(""%s"")", class(mapObjects{i}), keywords(j));
                    testCase.verifyClass(displayName, "char", diagnostic);
                    testCase.verifyEqual(string(displayName), expectedNames(i, j), diagnostic);
                end
            end
        end
    end
end
