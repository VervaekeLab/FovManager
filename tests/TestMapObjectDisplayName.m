classdef TestMapObjectDisplayName < matlab.unittest.TestCase
%TestMapObjectDisplayName Verify the names map objects tag their graphics with.

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourcePath = fullfile(repositoryRoot, "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
        end
    end

    methods (Test)
        function annotationNameIsACharacterVector(testCase)
            % The outline tag is the name followed by ' Outline', built by
            % concatenating character vectors.
            annotation = fovmanager.mapobject.Annotation(struct("name", "marker", ...
                "shape", "circle", "color", "r", "radius", 300, "center", [0, 0]));

            displayName = annotation.getDisplayName();

            testCase.verifyClass(displayName, "char");
            testCase.verifyEqual([displayName, ' Outline'], 'Annotation Outline');
        end
    end
end
