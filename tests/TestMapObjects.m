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
            % string.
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

            for i = 1:numel(mapObjects)
                for keyword = ["", "class"]
                    displayName = mapObjects{i}.getDisplayName(char(keyword));
                    testCase.verifyClass(displayName, "char", ...
                        sprintf("%s.getDisplayName(""%s"")", class(mapObjects{i}), keyword));
                end
            end
        end
    end
end
