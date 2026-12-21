classdef TestSetupConfiguration < matlab.unittest.TestCase
%TestSetupConfiguration Verify reading setup files and selecting one.

    properties (Access = private)
        TemporaryFolder (1,1) string = ""
    end

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            testFolder = fileparts(mfilename("fullpath"));
            sourcePath = fullfile(fileparts(testFolder), "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(testFolder));
        end
    end

    methods (TestMethodSetup)
        function useDefaultPreferences(testCase)
            testCase.applyFixture(fixtures.PreferencesFixture());
            folderFixture = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            testCase.TemporaryFolder = folderFixture.Folder;
        end
    end

    methods (Test)
        function defaultSetupHasTheDefaultOrientation(testCase)
            setup = fovmanager.setup.Configuration.current();

            testCase.verifyEqual(setup.FilePath, fovmanager.setup.Configuration.getDefaultFilePath());
            testCase.verifyEqual(setup.Name, "Default setup");
            testCase.verifyFalse(setup.ImageFlipHorizontal);
            testCase.verifyFalse(setup.ImageFlipVertical);
            testCase.verifyEqual(setup.ImageRotationAngle, -90);
        end

        function fileOverridesOnlyTheFieldsItHas(testCase)
            filePath = testCase.writeSetupFile("rig1.json", ...
                '{"SchemaVersion": 1, "Microscope": {"ImageOrientation": {"RotationAngle": 0}}}');

            setup = fovmanager.setup.Configuration.fromFile(filePath);

            testCase.verifyEqual(setup.ImageRotationAngle, 0);
            testCase.verifyFalse(setup.ImageFlipHorizontal);
            testCase.verifyEqual(setup.Name, "rig1");
            testCase.verifyEqual(setup.FilePath, filePath);
        end

        function namedSetupKeepsItsName(testCase)
            filePath = testCase.writeSetupFile("rig.json", ...
                '{"SchemaVersion": 1, "Name": "Two-photon rig 1"}');

            setup = fovmanager.setup.Configuration.fromFile(filePath);

            testCase.verifyEqual(setup.Name, "Two-photon rig 1");
        end

        function currentFollowsTheSetupFilePreference(testCase)
            filePath = testCase.writeSetupFile("rig.json", ...
                '{"SchemaVersion": 1, "Microscope": {"ImageOrientation": {"FlipVertical": true}}}');

            fovmanager.setpref(SetupFile=filePath)

            testCase.verifyTrue(fovmanager.setup.Configuration.current().ImageFlipVertical);
        end

        function editedFileAppliesAtOnce(testCase)
            filePath = testCase.writeSetupFile("rig.json", ...
                '{"SchemaVersion": 1, "Microscope": {"ImageOrientation": {"RotationAngle": 0}}}');
            fovmanager.setpref(SetupFile=filePath)
            fovmanager.setup.Configuration.current();

            testCase.writeSetupFile("rig.json", ...
                '{"SchemaVersion": 1, "Microscope": {"ImageOrientation": {"RotationAngle": 90}}}');

            testCase.verifyEqual(fovmanager.setup.Configuration.current().ImageRotationAngle, 90);
        end

        function missingSetupFileRaisesErrorNamingThePreference(testCase)
            fovmanager.setpref(SetupFile=fullfile(testCase.TemporaryFolder, "missing.json"))

            testCase.verifyError(@() fovmanager.setup.Configuration.current(), ...
                "fovmanager:setup:SetupFileNotFound");
        end

        function subjectIdPatternMatchesTheWholeId(testCase)
            filePath = testCase.writeSetupFile("rig.json", ...
                '{"SchemaVersion": 1, "Identifiers": {"SubjectIdPattern": "\\d{3,4}"}}');
            setup = fovmanager.setup.Configuration.fromFile(filePath);

            testCase.verifyEqual(setup.SubjectIdPattern, "\d{3,4}");
            testCase.verifyTrue(setup.isValidSubjectId("1234"));
            testCase.verifyTrue(setup.isValidSubjectId("123"));
            testCase.verifyFalse(setup.isValidSubjectId("12"));
            testCase.verifyFalse(setup.isValidSubjectId("12345"));
            testCase.verifyFalse(setup.isValidSubjectId("m1234"));
            testCase.verifyFalse(setup.isValidSubjectId(""));
        end

        function sessionIdPatternMatchesTheWholeId(testCase)
            % The session ID formats of one lab, as alternatives.
            filePath = testCase.writeSetupFile("rig.json", ['{"SchemaVersion": 1, ' ...
                '"Identifiers": {"SessionIdPattern": ' ...
                '"m\\d{4}-\\d{8}-\\d{4}-\\d{3}|m\\d{4}-\\d{8}-\\d{2}|m\\d{4}_\\d{8}_\\d{2}"}}']);
            setup = fovmanager.setup.Configuration.fromFile(filePath);

            testCase.verifyTrue(setup.isValidSessionId("m1234-20240131-01"));
            testCase.verifyTrue(setup.isValidSessionId("m1234_20240131_01"));
            testCase.verifyTrue(setup.isValidSessionId("m1234-20240131-1530-001"));
            testCase.verifyFalse(setup.isValidSessionId("m1234-20240131-01-extra"));
            testCase.verifyFalse(setup.isValidSessionId("session-1"));
            testCase.verifyFalse(setup.isValidSessionId(""));
        end

        function defaultMicroscopeHasTheDefaultSizeAndZoomFactors(testCase)
            setup = fovmanager.setup.Configuration.current();

            testCase.verifyEqual(setup.FovSizeAtZoomOne, [1000, 1000]);
            testCase.verifyEqual(setup.ZoomFactors, [1:0.125:3, 4:10], "AbsTol", 1e-12);
        end

        function fovSizeCanBeOneNumberOrWidthAndHeight(testCase)
            filePath = testCase.writeSetupFile("square.json", ...
                '{"SchemaVersion": 1, "Microscope": {"FovSizeAtZoomOne": 800, "ZoomFactors": [1, 2]}}');
            setup = fovmanager.setup.Configuration.fromFile(filePath);
            testCase.verifyEqual(setup.FovSizeAtZoomOne, [800, 800]);
            testCase.verifyEqual(setup.ZoomFactors, [1, 2]);

            filePath = testCase.writeSetupFile("rectangle.json", ...
                '{"SchemaVersion": 1, "Microscope": {"FovSizeAtZoomOne": [600, 400]}}');
            setup = fovmanager.setup.Configuration.fromFile(filePath);
            testCase.verifyEqual(setup.FovSizeAtZoomOne, [600, 400]);
        end

        function emptyPatternAcceptsAnyIdThatIsNotEmpty(testCase)
            setup = fovmanager.setup.Configuration.current();

            testCase.verifyEqual(setup.SubjectIdPattern, "");
            testCase.verifyTrue(setup.isValidSubjectId("rat-07"));
            testCase.verifyFalse(setup.isValidSubjectId(""));
            testCase.verifyEqual(setup.SessionIdPattern, "");
            testCase.verifyTrue(setup.isValidSessionId("session-1"));
            testCase.verifyFalse(setup.isValidSessionId(""));
        end

        function invalidFilesAreRejected(testCase)
            invalidFiles = {
                "no version",     '{"Name": "rig"}'
                "wrong version",  '{"SchemaVersion": 2}'
                "not JSON",       '{"SchemaVersion": 1,'
                "unknown field",  '{"SchemaVersion": 1, "Microscope": {"Zoom": 2}}'
                "misspelled",     '{"SchemaVersion": 1, "Microscop": {}}'
                "text for angle", '{"SchemaVersion": 1, "Microscope": {"ImageOrientation": {"RotationAngle": "x"}}}'
                "number as flag", '{"SchemaVersion": 1, "Microscope": {"ImageOrientation": {"FlipVertical": 1}}}'
                "value as object", '{"SchemaVersion": 1, "Microscope": 1}'
                "negative size",  '{"SchemaVersion": 1, "Microscope": {"FovSizeAtZoomOne": [-1, 1]}}'
                "three sizes",    '{"SchemaVersion": 1, "Microscope": {"FovSizeAtZoomOne": [1, 2, 3]}}'
                "no zoom factors", '{"SchemaVersion": 1, "Microscope": {"ZoomFactors": []}}'
            };

            for i = 1:height(invalidFiles)
                filePath = testCase.writeSetupFile("invalid.json", invalidFiles{i, 2});
                testCase.verifyError(@() fovmanager.setup.Configuration.fromFile(filePath), ...
                    "fovmanager:setup:InvalidSetupFile", invalidFiles{i, 1});
            end
        end
    end

    methods (Access = private)
        function filePath = writeSetupFile(testCase, fileName, fileText)
            filePath = string(fullfile(testCase.TemporaryFolder, fileName));
            fileId = fopen(filePath, "w");
            fprintf(fileId, "%s", fileText);
            fclose(fileId);
        end
    end
end
