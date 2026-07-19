classdef TestAtlas < matlab.unittest.TestCase
%TestAtlas Verify the brain atlas abstraction and its implementations.

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourcePath = fullfile(repositoryRoot, "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
        end
    end

    methods (Test)
        function fromNameReturnsRequestedAtlas(testCase)
            paxinos = fovmanager.atlas.Atlas.fromName("paxinos");
            allen = fovmanager.atlas.Atlas.fromName("allen");
            waxholm = fovmanager.atlas.Atlas.fromName("waxholm");

            testCase.verifyClass(paxinos, "fovmanager.atlas.PaxinosAtlas");
            testCase.verifyClass(allen, "fovmanager.atlas.AllenCcfAtlas");
            testCase.verifyClass(waxholm, "fovmanager.atlas.WaxholmRatAtlas");
            testCase.verifyEqual(paxinos.Name, "paxinos");
            testCase.verifyEqual(allen.Name, "allen");
            testCase.verifyEqual(waxholm.Name, "waxholm");
        end

        function fromNameRejectsUnknownAtlas(testCase)
            testCase.verifyError(@() fovmanager.atlas.Atlas.fromName("nope"), ...
                "fovmanager:atlas:UnknownAtlas");
        end

        function availableListsAreAligned(testCase)
            names = fovmanager.atlas.Atlas.available();
            displayNames = fovmanager.atlas.Atlas.availableDisplayNames();

            testCase.verifySize(displayNames, size(names));
            testCase.verifyTrue(all(strlength(displayNames) > 0));
        end

        function dorsalRegionsHaveExpectedFields(testCase)
            for name = fovmanager.atlas.Atlas.available()
                atlas = fovmanager.atlas.Atlas.fromName(name);
                regions = atlas.getDorsalRegions();

                testCase.verifyNotEmpty(regions, ...
                    "Atlas '" + name + "' returned no regions.");
                testCase.verifyTrue(all(isfield(regions, ...
                    {'Shape', 'FaceColor', 'Tag'})), ...
                    "Atlas '" + name + "' regions are missing fields.");
                testCase.verifyClass(regions(1).Shape, "polyshape");
            end
        end

        function axisLimitsAreValid(testCase)
            for name = fovmanager.atlas.Atlas.available()
                atlas = fovmanager.atlas.Atlas.fromName(name);
                limits = atlas.getAxisLimits();

                testCase.verifySize(limits, [1 4]);
                testCase.verifyLessThan(limits(1), limits(2));  % xMin < xMax
                testCase.verifyLessThan(limits(3), limits(4));  % yMin < yMax
            end
        end

        function paxinosRegionLookupMatchesKnownAreas(testCase)
            atlas = fovmanager.atlas.Atlas.fromName("paxinos");

            [~, name] = atlas.getRegionAtPoint([2, 0]);
            testCase.verifyEqual(name, "S1HL");

            [index, outside] = atlas.getRegionAtPoint([100, 100]);
            testCase.verifyEqual(index, 0);
            testCase.verifyEqual(outside, "n/a");
        end

        function allenRegionLookupMatchesKnownAreas(testCase)
            atlas = fovmanager.atlas.Atlas.fromName("allen");

            [~, motor] = atlas.getRegionAtPoint([0.5, 1.5]);
            testCase.verifyEqual(motor, "MOs");

            [~, visual] = atlas.getRegionAtPoint([2.5, -3.5]);
            testCase.verifyEqual(visual, "VISp");

            [index, outside] = atlas.getRegionAtPoint([100, 100]);
            testCase.verifyEqual(index, 0);
            testCase.verifyEqual(outside, "n/a");
        end

        function waxholmRegionLookupMatchesKnownAreas(testCase)
            atlas = fovmanager.atlas.Atlas.fromName("waxholm");

            [~, motor] = atlas.getRegionAtPoint([1, 6]);
            testCase.verifyEqual(motor, "M2");

            [index, outside] = atlas.getRegionAtPoint([100, 100]);
            testCase.verifyEqual(index, 0);
            testCase.verifyEqual(outside, "n/a");
        end

        function allenDepthLookupDescendsThroughCortex(testCase)
            atlas = fovmanager.atlas.Atlas.fromName("allen");
            testCase.verifyTrue(atlas.hasDepthVolume());

            % Over VISp: the surface is layer 1, deeper is layer 4.
            testCase.verifyEqual(atlas.getRegionAtDepth([2.5, -3.5], 0), "VISp1");
            testCase.verifyEqual(atlas.getRegionAtDepth([2.5, -3.5], 0.5), "VISp4");

            % A point outside the brain returns n/a.
            [name, id] = atlas.getRegionAtDepth([100, 100], 0.5);
            testCase.verifyEqual(name, "n/a");
            testCase.verifyEqual(id, 0);
        end

        function currentFollowsAtlasChoicePreference(testCase)
            originalChoice = '';
            if ispref("fovmanager", "atlasChoice")
                originalChoice = getpref("fovmanager", "atlasChoice");
            end
            testCase.addTeardown(@() restoreChoice(originalChoice));

            setpref("fovmanager", "atlasChoice", "allen")
            testCase.verifyEqual(fovmanager.atlas.Atlas.current().Name, "allen");

            setpref("fovmanager", "atlasChoice", "paxinos")
            testCase.verifyEqual(fovmanager.atlas.Atlas.current().Name, "paxinos");

            function restoreChoice(choice)
                if ~isempty(choice)
                    setpref("fovmanager", "atlasChoice", choice)
                end
            end
        end

        function paxinosReportsNoDepthVolume(testCase)
            atlas = fovmanager.atlas.Atlas.fromName("paxinos");
            testCase.verifyFalse(atlas.hasDepthVolume());
        end

        function atlasWithoutDepthVolumeReportsAndErrors(testCase)
            atlas = fovmanager.atlas.Atlas.fromName("waxholm");

            testCase.verifyFalse(atlas.hasDepthVolume());
            testCase.verifyError(@() atlas.getRegionAtDepth([0, 0], 0), ...
                "fovmanager:atlas:DepthVolumeMissing");
        end
    end
end
