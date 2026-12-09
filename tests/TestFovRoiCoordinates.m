classdef TestFovRoiCoordinates < matlab.unittest.TestCase
%TestFovRoiCoordinates Verify the map coordinates that a FoV gives its ROIs.
%
%   Each test places one ROI at pixel [32, 32] of a 128 x 128 pixel image in
%   a FoV of 1 mm x 1 mm centred on [1, 1] mm. The ROI is a quarter of the
%   image from the image corner, which is 0.25 mm from the FoV centre along
%   both axes.

    properties (Constant, Access = private)
        FovCenter = [1, 1]
        FovSideLength = 1
        ImageSize = [128, 128]
        RoiCenter = [32, 32]
        AbsoluteTolerance = 1e-12
    end

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourcePath = fullfile(repositoryRoot, "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
        end
    end

    methods (Test)
        function roiOfUnrotatedFovIsOffsetFromFovCenter(testCase)
            rotationInDegrees = 0;

            mapCoordinates = testCase.computeRoiMapCoordinates(rotationInDegrees);

            testCase.verifyEqual(mapCoordinates, [0.75, 0.75], ...
                AbsTol=testCase.AbsoluteTolerance);
        end

        function roiOfRotatedFovIsRotatedAboutFovCenter(testCase)
            rotationInDegrees = 90;

            mapCoordinates = testCase.computeRoiMapCoordinates(rotationInDegrees);

            testCase.verifyEqual(mapCoordinates, [0.75, 1.25], ...
                AbsTol=testCase.AbsoluteTolerance);
        end
    end

    methods (Access = private)
        function mapCoordinates = computeRoiMapCoordinates(testCase, rotationInDegrees)
        %computeRoiMapCoordinates Map coordinates of the ROI in a FoV with the given rotation.
            fov = TestFovRoiCoordinates.makeFov(rotationInDegrees);
            roiFilePath = testCase.saveRoiFile();

            % The session index is not read when the ROI source is given.
            sessionIndex = [];
            mapCoordinates = fov.getRoiMapCoordinates(sessionIndex, roiFilePath);
        end

        function roiFilePath = saveRoiFile(testCase)
        %saveRoiFile Save the ROI to a MAT-file in a temporary folder.
            roiArray = struct("center", testCase.RoiCenter, ...
                "imagesize", testCase.ImageSize);

            roiFilePath = fullfile(testCase.createTemporaryFolder(), "rois.mat");
            save(roiFilePath, "roiArray")
        end
    end

    methods (Static, Access = private)
        function fov = makeFov(rotationInDegrees)
        %makeFov Build a FoV from a struct, which skips all plotting.
            halfSideLength = TestFovRoiCoordinates.FovSideLength/2;
            fovCenter = TestFovRoiCoordinates.FovCenter;

            % Corner offsets from the centre, starting upper left and
            % counterclockwise (x, y).
            cornerOffsets = [-1, 1; -1, -1; 1, -1; 1, 1] * halfSideLength;

            S = struct("center", fovCenter, "shape", "square", ...
                "edge", fovCenter + cornerOffsets, ...
                "orientation", struct("isMirroredX", 0, "isMirroredY", 0, ...
                "theta", rotationInDegrees));
            fov = fovmanager.mapobject.FoV(S);
        end
    end
end
