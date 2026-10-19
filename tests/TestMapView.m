classdef TestMapView < matlab.unittest.TestCase
%TestMapView Verify that drawn dorsal maps follow the selected atlas.

    methods (TestClassSetup)
        function addFovManagerSource(testCase)
            repositoryRoot = fileparts(fileparts(mfilename("fullpath")));
            sourcePath = fullfile(repositoryRoot, "src", "fovmanager");
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(sourcePath));
        end
    end

    methods (Test)
        function dorsalMapDrawsOneTaggedPolygonPerRegion(testCase)
            for name = fovmanager.atlas.Atlas.available()
                atlas = fovmanager.atlas.Atlas.fromName(name);
                ax = testCase.createAxes();

                hRegions = fovmanager.view.plotDorsalMap(ax, atlas);

                regions = atlas.getDorsalRegions();
                testCase.verifyNumElements(hRegions, numel(regions), ...
                    "Atlas '" + name + "' drew the wrong number of regions.");
                testCase.verifyEqual(string({hRegions.Tag}), ...
                    string({regions.Tag}), ...
                    "Atlas '" + name + "' drew regions in another order.");
            end
        end

        function dorsalMapReportsTheBoundarySeparately(testCase)
            % The Paxinos map carries an untagged outline region, the
            % BrainGlobe-derived maps do not.
            ax = testCase.createAxes();
            [~, hBoundary] = fovmanager.view.plotDorsalMap(ax, ...
                fovmanager.atlas.Atlas.fromName("paxinos"));

            testCase.verifyNumElements(hBoundary, 1);
            testCase.verifyEmpty(hBoundary.Tag);

            ax = testCase.createAxes();
            [~, hBoundary] = fovmanager.view.plotDorsalMap(ax, ...
                fovmanager.atlas.Atlas.fromName("allen"));

            testCase.verifyEmpty(hBoundary);
        end

        function mapAxesFrameFollowsTheAtlas(testCase)
            for name = fovmanager.atlas.Atlas.available()
                atlas = fovmanager.atlas.Atlas.fromName(name);
                limits = atlas.getAxisLimits();
                ax = testCase.createAxes();

                fovmanager.view.configureMapAxes(ax, atlas)

                testCase.verifyEqual(ax.XLim, limits(1:2));
                testCase.verifyEqual(ax.YLim, limits(3:4));
                testCase.verifyEqual(getappdata(ax, "XLimOrig"), limits(1:2));
                testCase.verifyEqual(getappdata(ax, "YLimOrig"), limits(3:4));
                testCase.verifyEqual(ax.DataAspectRatio, [1 1 1]);
            end
        end

        function showMapFollowsTheSelectedAtlas(testCase)
            testCase.assumeNotEmpty(which("uim.utility.parseNameValue"), ...
                "ui-mechanics-matlab is not on the path.")
            testCase.useAtlasChoice("allen")

            [fig, ax] = fovmanager.App.showMap();
            testCase.addTeardown(@close, fig);

            expected = fovmanager.atlas.Atlas.fromName("allen").getAxisLimits();
            testCase.verifyEqual(ax.XLim, expected(1:2));
            testCase.verifyEqual(ax.YLim, expected(3:4));
        end

        function showMapAtlasOptionOverridesTheSelection(testCase)
            testCase.assumeNotEmpty(which("uim.utility.parseNameValue"), ...
                "ui-mechanics-matlab is not on the path.")
            testCase.useAtlasChoice("allen")

            [fig, ax] = fovmanager.App.showMap("Atlas", "paxinos");
            testCase.addTeardown(@close, fig);

            expected = fovmanager.atlas.Atlas.fromName("paxinos").getAxisLimits();
            testCase.verifyEqual(ax.XLim, expected(1:2));
            testCase.verifyEqual(ax.YLim, expected(3:4));
        end

        function showMapDrawsIntoAGivenAxes(testCase)
            testCase.assumeNotEmpty(which("uim.utility.parseNameValue"), ...
                "ui-mechanics-matlab is not on the path.")
            testCase.useAtlasChoice("paxinos")

            axIn = testCase.createAxes();
            [fig, ax] = fovmanager.App.showMap(axIn);

            testCase.verifySameHandle(ax, axIn);
            testCase.verifySameHandle(fig, ancestor(axIn, "figure"));
            testCase.verifyNotEmpty(findobj(axIn, "Type", "Polygon"));
        end
    end

    methods (Access = private)
        function ax = createAxes(testCase)
        %createAxes Axes in an invisible figure, closed when the test ends.
            fig = figure("Visible", "off");
            testCase.addTeardown(@close, fig);
            ax = axes(fig);
        end

        function useAtlasChoice(testCase, name)
        %useAtlasChoice Set the atlas preference for one test.
            originalChoice = '';
            if ispref("fovmanager", "atlasChoice")
                originalChoice = getpref("fovmanager", "atlasChoice");
            end
            testCase.addTeardown(@() restoreChoice(originalChoice));

            setpref("fovmanager", "atlasChoice", char(name))

            function restoreChoice(choice)
                if ~isempty(choice)
                    setpref("fovmanager", "atlasChoice", choice)
                end
            end
        end
    end
end
