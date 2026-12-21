function testToolbox(varargin)
%testToolbox Install the requirements and run the FovManager tests
%
%   testToolbox() installs the repositories listed in requirements.txt,
%   adds their src folders to the path and runs the tests with
%   matbox.tasks.testToolbox. Requires MatBox.
%
%   testToolbox(Name, Value) forwards the name-value pairs to
%   matbox.tasks.testToolbox. The test-code action of matbox-actions calls
%   this function with the source folder, tests folder and report options.

    projectRoot = fileparts(fileparts(fileparts(mfilename("fullpath"))));

    % Only the src folder of a requirement goes on the path. The tests
    % folder of ui-mechanics-matlab also has a TestDependencyBoundary class.
    requirements = matbox.setup.internal.getRequirements(projectRoot);
    for requirement = requirements
        installation = matbox.setup.installFromSourceUri(requirement.URI, ...
            "AddToPath", false);
        addpath(genpath(fullfile(installation.FilePath, "src")))
    end

    matbox.tasks.testToolbox(projectRoot, varargin{:})
end
