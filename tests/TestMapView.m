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
            testCase.assertUiMechanicsAvailable()
            testCase.useAtlasChoice("allen")

            ax = testCase.createAxes();
            fovmanager.App.showMap(ax);

            testCase.verifyMapOfAtlas(ax, "allen")
        end

        function showMapAtlasOptionOverridesTheSelection(testCase)
            testCase.assertUiMechanicsAvailable()
            testCase.useAtlasChoice("allen")

            ax = testCase.createAxes();
            fovmanager.App.showMap(ax, "Atlas", "paxinos");

            testCase.verifyMapOfAtlas(ax, "paxinos")
        end

        function showMapDrawsIntoAGivenAxes(testCase)
            testCase.assertUiMechanicsAvailable()
            testCase.useAtlasChoice("paxinos")

            axIn = testCase.createAxes();
            [fig, ax] = fovmanager.App.showMap(axIn);

            testCase.verifySameHandle(ax, axIn);
            testCase.verifySameHandle(fig, ancestor(axIn, "figure"));
            testCase.verifyNotEmpty(findobj(axIn, "Type", "Polygon"));
        end

        function showMapLabelsThePaxinosRegions(testCase)
            testCase.assertUiMechanicsAvailable()
            atlas = fovmanager.atlas.Atlas.fromName("paxinos");

            ax = testCase.createAxes();
            fovmanager.App.showMap(ax, "Atlas", "paxinos", "ShowLabels", true);

            % Each Paxinos area is one region per hemisphere and one
            % hemisphere is labelled, so every area name appears once.
            regionTags = string({atlas.getDorsalRegions().Tag});
            areaNames = unique(regionTags(regionTags ~= ""));
            hLabels = findobj(ax, "Type", "Text");
            testCase.verifyEqual(sort(string({hLabels.String})), areaNames);
        end
    end

    methods (Access = private)
        function assertUiMechanicsAvailable(testCase)
        %assertUiMechanicsAvailable Fail if ui-mechanics-matlab is missing.
        %
        %   App.showMap parses its options with uim.utility.parseNameValue,
        %   so the tests that cover it need ui-mechanics-matlab. A missing
        %   dependency fails rather than filters these tests: they are the
        %   ones that show a drawn map follows the selected atlas, and a
        %   suite that skipped them would still report green.
            testCase.assertNotEmpty(which("uim.utility.parseNameValue"), ...
                "ui-mechanics-matlab must be on the path to test " + ...
                "fovmanager.App.showMap.")
        end

        function ax = createAxes(testCase)
        %createAxes Axes in an invisible figure, closed when the test ends.
            fig = figure("Visible", "off");
            testCase.addTeardown(@close, fig);
            ax = axes(fig);
        end

        function verifyMapOfAtlas(testCase, ax, name)
        %verifyMapOfAtlas Verify that ax shows the framed map of one atlas.
            atlas = fovmanager.atlas.Atlas.fromName(name);

            limits = atlas.getAxisLimits();
            testCase.verifyEqual(ax.XLim, limits(1:2));
            testCase.verifyEqual(ax.YLim, limits(3:4));

            % The Allen and Paxinos maps have the same x limits, so the
            % frame alone does not tell which atlas was drawn.
            regions = atlas.getDorsalRegions();
            hRegions = findobj(ax, "Type", "Polygon");
            testCase.verifyEqual(sort(string({hRegions.Tag})), ...
                sort(string({regions.Tag})));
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
