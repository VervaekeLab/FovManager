classdef TestDependencyBoundary < matlab.unittest.TestCase

    properties (Constant, Access = private)
        % Each row is a regular expression for a reference the standalone
        % source must not contain, and a reference it has to match. MATLAB
        % does not process escape sequences in string literals, so a
        % literal dot is written "\." and "\\." would match a backslash.
        ForbiddenReferences = [ ...
            "nansen\.",             "nansen.App"
            "applify\.",            "applify.ModularApp"
            "uiw\.",                "uiw.widget.Table"
            "uix\.",                "uix.HBox"
            "uics\.",               "uics.addTabs"
            "javacomponent",        "javacomponent(jObject)"
            "java\.",               "java.awt.Robot"
            "javax\.",              "javax.swing.JLabel"
            "com\.mathworks",       "com.mathworks.mlwidgets"
            "findjobj",             "findjobj(hControl)"
            "getjframe",            "getjframe(hFigure)"
            "matlab\.ui\.internal", "matlab.ui.internal.toolstrip"
            "getSessionData",       "getSessionData(sessionID)"
            "loaddata",             "loaddata(sessionID)"
            "GetGoogleSpreadsheet", "GetGoogleSpreadsheet(docId)"
            "imviewer\(",           "imviewer(imageData)"
        ]
    end

    methods (Test)
        function sourceDoesNotReferenceExcludedFrameworks(testCase)
            sourceRoot = TestDependencyBoundary.getSourceRoot();
            sourceFiles = dir(fullfile(sourceRoot, "**", "*.m"));
            forbiddenPatterns = TestDependencyBoundary.ForbiddenReferences(:, 1);

            violations = strings(0, 1);
            for i = 1:numel(sourceFiles)
                filePath = fullfile(sourceFiles(i).folder, sourceFiles(i).name);
                sourceText = string(fileread(filePath));

                for pattern = forbiddenPatterns'
                    if ~isempty(regexp(sourceText, pattern, "once"))
                        relativePath = erase(string(filePath), sourceRoot + filesep);
                        violations(end+1, 1) = relativePath + " -> " + pattern; %#ok<AGROW>
                    end
                end
            end

            testCase.verifyEmpty(violations, ...
                "The standalone source contains an excluded dependency.");
        end

        function everyPatternMatchesItsExample(testCase)
            forbiddenReferences = TestDependencyBoundary.ForbiddenReferences;

            for i = 1:height(forbiddenReferences)
                pattern = forbiddenReferences(i, 1);
                example = forbiddenReferences(i, 2);
                testCase.verifyNotEmpty(regexp(example, pattern, "once"), ...
                    sprintf("The pattern ""%s"" does not match ""%s"".", pattern, example));
            end
        end
    end

    methods (Static, Access = private)
        function sourceRoot = getSourceRoot()
            arguments (Output)
                sourceRoot (1,1) string
            end

            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourceRoot = string(fullfile(repositoryRoot, "src", "fovmanager", "+fovmanager"));
        end
    end
end
