classdef TestAtlasCoordinateTransform < matlab.unittest.TestCase
%TestAtlasCoordinateTransform Verify map-mm <-> CCF voxel conversions.

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourcePath = fullfile(repositoryRoot, "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
        end
    end

    methods (Test)
        function bregmaMapsToAnchorVoxel(testCase)
            t = fovmanager.atlas.AtlasCoordinateTransform(0.025, [216, 0, 228]);

            testCase.verifyEqual(t.mapToVoxel([0, 0, 0]), [216, 0, 228], ...
                "AbsTol", 1e-9);
            testCase.verifyEqual(t.voxelToMap([216, 0, 228]), [0, 0, 0], ...
                "AbsTol", 1e-9);
        end

        function knownOffsetsUseTheRightAxes(testCase)
            t = fovmanager.atlas.AtlasCoordinateTransform(0.025, [216, 0, 228]);

            % 1 mm anterior -> 40 voxels toward lower AP index.
            testCase.verifyEqual(t.mapToVoxel([0, 1, 0]), [176, 0, 228], ...
                "AbsTol", 1e-9);
            % 1 mm left (positive x) -> +40 voxels in ML.
            testCase.verifyEqual(t.mapToVoxel([1, 0, 0]), [216, 0, 268], ...
                "AbsTol", 1e-9);
            % 0.5 mm deep -> +20 voxels in DV.
            testCase.verifyEqual(t.mapToVoxel([0, 0, 0.5]), [216, 20, 228], ...
                "AbsTol", 1e-9);
        end

        function roundTripReturnsOriginalPoint(testCase)
            t = fovmanager.atlas.AtlasCoordinateTransform(0.039, [442, 5, 256]);

            points = [ 0, 0, 0
                       2.5, -3.1, 0.8
                      -4.0, 6.2, 0
                       1.1, -0.4, 2.0 ];
            for i = 1:size(points, 1)
                p = points(i, :);
                testCase.verifyEqual(t.voxelToMap(t.mapToVoxel(p)), p, ...
                    "AbsTol", 1e-9, ...
                    "Round trip failed for [" + join(string(p), " ") + "]");
            end
        end

        function twoElementPointAssumesZeroDepth(testCase)
            t = fovmanager.atlas.AtlasCoordinateTransform(0.025, [216, 0, 228]);

            testCase.verifyEqual(t.mapToVoxel([1, 1]), t.mapToVoxel([1, 1, 0]), ...
                "AbsTol", 1e-9);
        end

        function boundsCheckUsesVolumeShape(testCase)
            t = fovmanager.atlas.AtlasCoordinateTransform(0.025, [216, 0, 228], ...
                VolumeShape = [528, 320, 456]);

            testCase.verifyTrue(t.isVoxelInBounds([216, 0, 228]));
            testCase.verifyFalse(t.isVoxelInBounds([600, 0, 228]));
            testCase.verifyFalse(t.isVoxelInBounds([216, -1, 228]));
        end

        function invalidMapPointIsRejected(testCase)
            t = fovmanager.atlas.AtlasCoordinateTransform(0.025, [216, 0, 228]);

            testCase.verifyError(@() t.mapToVoxel([1, 2, 3, 4]), ...
                "fovmanager:atlas:InvalidMapPoint");
        end

        function allenAtlasProvidesConsistentTransform(testCase)
            atlas = fovmanager.atlas.Atlas.fromName("allen");
            t = atlas.getCoordinateTransform();

            % Bregma anchor round-trips through the atlas-provided transform.
            testCase.verifyEqual(t.voxelToMap(t.mapToVoxel([2, -1.5, 0.3])), ...
                [2, -1.5, 0.3], "AbsTol", 1e-9);
            testCase.verifyEqual(t.mapToVoxel([0, 0, 0]), [216, 0, 228], ...
                "AbsTol", 1e-9);
        end
    end
end
