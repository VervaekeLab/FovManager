classdef (SharedTestFixtures = {fixtures.SourcePathFixture}) TestView < matlab.unittest.TestCase
%TestView Verify the functions that draw the map and inventory records.

    properties (Access = private)
        Axes
    end

    methods (TestMethodSetup)
        function createAxes(testCase)
            testCase.applyFixture(fixtures.PreferencesFixture());
            hFigure = figure("Visible", "off");
            testCase.addTeardown(@() close(hFigure))
            testCase.Axes = axes(hFigure);
        end
    end

    methods (Test)
        function atlasMapHasATaggedPolygonPerRegion(testCase)
            atlas = fovmanager.atlas.Atlas.fromName("paxinos");

            hRegions = fovmanager.view.plotAtlasMap(testCase.Axes, atlas);

            regions = atlas.getDorsalRegions();
            testCase.verifyEqual(numel(hRegions), numel(regions));
            testCase.verifyEqual({hRegions.Tag}, {regions.Tag});
            testCase.verifyTrue(all([hRegions.HitTest] == "off"));
        end

        function mapIsShownForTheGivenAtlasInGray(testCase)
            [hFigure, hAxes] = fovmanager.view.showMap(testCase.Axes, Atlas="allen", Grayscale=true);

            limits = fovmanager.atlas.Atlas.fromName("allen").getAxisLimits();
            testCase.verifyEqual(hAxes, testCase.Axes);
            testCase.verifyEqual(hFigure, ancestor(testCase.Axes, "figure"));
            testCase.verifyEqual([hAxes.XLim, hAxes.YLim], limits);
            hRegions = findobj(hAxes, "Type", "Polygon");
            faceColors = vertcat(hRegions.FaceColor);
            testCase.verifyEqual(faceColors(:, 1), faceColors(:, 2));
            testCase.verifyEqual(faceColors(:, 2), faceColors(:, 3));
        end

        function fovsAreDrawnRotatedOnTheMap(testCase)
            fov = fovmanager.model.FieldOfView("window-1", Center=[1, 1], ...
                Outline=[0.5 0.75; 0.5 1.25; 1.5 1.25; 1.5 0.75], ...
                Orientation=fovmanager.model.Orientation(RotationAngle=90));

            hFovs = fovmanager.view.plotFovs(testCase.Axes, fov);
            hCircles = fovmanager.view.plotFovs(testCase.Axes, fov, Shape="circle");

            testCase.verifyEqual([hFovs.XData, hFovs.YData], fov.getMapOutline(), "AbsTol", 1e-12);
            testCase.verifyEqual(max(hFovs.XData) - min(hFovs.XData), 0.5, "AbsTol", 1e-12, ...
                "The FoV is twice as wide as it is high, and turned a quarter.");
            radii = vecnorm([hCircles.XData, hCircles.YData] - fov.Center, 2, 2);
            testCase.verifyEqual(radii, repmat(0.375, 360, 1), "AbsTol", 1e-12);
        end

        function windowIsDrawnFromItsRecord(testCase)
            testCase.assumeNotEmpty(which("uim.utility.range"), ...
                "The map objects need ui-mechanics-matlab.");
            window = fovmanager.model.CranialWindow("1234", Center=[2, -3], ...
                Outline=[1 -3; 2 -2; 3 -3], SurfaceImage=uint8(ones(4, 4)), ...
                SurfaceImageMask=true(4));

            hWindow = fovmanager.view.plotWindow(testCase.Axes, window, ShowImage=true);

            testCase.verifyEqual(hWindow.Record, window);
            hOutline = findobj(hWindow.guiHandle, "Type", "patch");
            testCase.verifyEqual([hOutline.XData, hOutline.YData], window.Outline);
            hImage = findobj(hWindow.guiHandle, "Type", "image");
            testCase.verifyEqual(size(hImage.CData), [4, 4, 3]);
        end

        function mapIsCoveredOutsideTheWindows(testCase)
            testCase.assumeNotEmpty(which("uim.utility.range"), ...
                "makeMapOpaque needs ui-mechanics-matlab.");
            testCase.Axes.XLim = [-5, 5];
            testCase.Axes.YLim = [-5, 5];
            square = [0 0; 0 1; 1 1; 1 0];

            hBackground = fovmanager.view.makeMapOpaque(testCase.Axes, {square, square + 2});

            testCase.verifyEqual(hBackground.Shape.NumHoles, 2);
            testCase.verifyTrue(isinterior(hBackground.Shape, -4, -4));
            testCase.verifyFalse(isinterior(hBackground.Shape, 0.5, 0.5));
        end
    end
end
