classdef SourcePathFixture < matlab.unittest.fixtures.Fixture
    % SourcePathFixture - The FovManager source and the test helpers on the path
    %
    % Adds src/fovmanager, the folder that holds the fovmanager namespace
    % and its resources, and the tests folder, which holds the fixtures
    % namespace, to the path while the tests run. Adding src/fovmanager
    % also loads the settings that resources/settingsInfo.json declares.
    %
    % Usage, as a shared fixture of a test class:
    %   classdef (SharedTestFixtures = {fixtures.SourcePathFixture}) TestX < matlab.unittest.TestCase

    methods
        function setup(fixture)
            testFolder = fileparts(fileparts(mfilename("fullpath")));
            sourceFolder = fullfile(fileparts(testFolder), "src", "fovmanager");
            fixture.applyFixture(matlab.unittest.fixtures.PathFixture(sourceFolder));
            fixture.applyFixture(matlab.unittest.fixtures.PathFixture(testFolder));
        end
    end
end
