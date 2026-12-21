classdef (SharedTestFixtures = {fixtures.SourcePathFixture}) TestMapObjects < matlab.unittest.TestCase
%TestMapObjects Verify map objects built from inventory records.

    properties (Access = private)
        Axes
    end

    methods (TestMethodSetup)
        function createAxes(testCase)
            testCase.assumeNotEmpty(which("uim.utility.range"), ...
                "The map objects need ui-mechanics-matlab.");
            testCase.applyFixture(fixtures.PreferencesFixture());
            hFigure = figure("Visible", "off");
            testCase.addTeardown(@() close(hFigure))
            testCase.Axes = axes(hFigure);
        end
    end

    methods (Test)
        function displayNameIsCharForEveryMapObject(testCase)
            % Graphics tags are built as [displayName, ' Outline'], which
            % gives a string array instead of one tag if the name is a
            % string. Handles are found again by that tag, so the name
            % itself is checked too.
            square = [-1 -1; -1 1; 1 1; 1 -1];
            mapObjects = { ...
                fovmanager.mapobject.Annotation(testCase.Axes, ...
                    fovmanager.model.Annotation("1234", Outline=square))
                fovmanager.mapobject.CranialWindow(testCase.Axes, ...
                    fovmanager.model.CranialWindow("1234", Shape="Round 2.5mm", Outline=square))
                fovmanager.mapobject.FoV(testCase.Axes, ...
                    fovmanager.model.FieldOfView("window-1", Outline=square))
                fovmanager.mapobject.InjectionSpot(testCase.Axes, ...
                    fovmanager.model.InjectionSite("1234", SpreadUm=100))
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
