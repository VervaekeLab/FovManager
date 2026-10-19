classdef AtlasViewer < handle
%ATLASVIEWER Download a BrainGlobe atlas and view its structures in 3D
%
%   fovmanager.brainglobe.AtlasViewer() opens a viewer that lists the
%   atlases published in the BrainGlobe archive, downloads the selected
%   atlas and renders its structure meshes in a rotatable 3D axes.
%
%   Downloaded atlases are cached, so an atlas is only fetched once. See
%   fovmanager.brainglobe.getCacheDirectory for the cache location.
%
%   Mesh coordinates are drawn in the atlas' own space, in micrometres. The
%   anatomical meaning of each axis depends on the atlas orientation (the
%   "orientation" field of its metadata.json) and is not remapped here.
%
%   See also fovmanager.brainglobe.listAtlases,
%            fovmanager.brainglobe.downloadAtlas

    properties (SetAccess = private)
        Figure      matlab.ui.Figure
        Axes        matlab.ui.control.UIAxes
    end

    properties (Access = private)
        AtlasDropDown
        LoadButton
        StructureListBox
        OpacitySlider
        StatusLabel

        AtlasTable table         % Atlases available for download
        StructureTable table     % Structures of the currently loaded atlas
        MeshCache dictionary     % Structure id -> struct("Vertices", "Faces")
        StructurePatches matlab.graphics.primitive.Patch
    end

    properties (Constant, Access = private)
        % Rendered first when an atlas is loaded, if the atlas provides it.
        PREFERRED_ATLAS = "allen_mouse_100um"
        DEFAULT_OPACITY = 0.4
    end

    methods % Constructor

        function obj = AtlasViewer()

            obj.MeshCache = dictionary(double.empty, struct.empty);

            obj.createComponents()
            obj.populateAtlasList()

            obj.Figure.Visible = "on";

            if ~nargout
                clear obj
            end
        end
    end

    methods (Access = private) % Component creation

        function createComponents(obj)

            obj.Figure = uifigure( ...
                Name="BrainGlobe Atlas Viewer", ...
                Position=[100, 100, 1000, 700], ...
                Visible="off");

            mainLayout = uigridlayout(obj.Figure, [1, 2]);
            mainLayout.ColumnWidth = {260, '1x'};
            mainLayout.RowHeight = {'1x'};

            obj.createControls(mainLayout)
            obj.createAxes(mainLayout)
        end

        function createControls(obj, parentLayout)

            controlLayout = uigridlayout(parentLayout, [8, 1]);
            controlLayout.ColumnWidth = {'1x'};
            controlLayout.RowHeight = {22, 22, 30, 22, '1x', 22, 22, 40};
            controlLayout.Padding = [0, 0, 0, 0];

            uilabel(controlLayout, Text="Atlas", FontWeight="bold");

            obj.AtlasDropDown = uidropdown(controlLayout, ...
                Items="Loading atlas list...", Enable="off");

            obj.LoadButton = uibutton(controlLayout, ...
                Text="Download and load", ...
                Enable="off", ...
                ButtonPushedFcn=@(~, ~) obj.onLoadButtonPushed());

            uilabel(controlLayout, Text="Structures", FontWeight="bold");

            obj.StructureListBox = uilistbox(controlLayout, ...
                Items="", ...
                Multiselect="on", ...
                Enable="off", ...
                ValueChangedFcn=@(~, ~) obj.onStructureSelectionChanged());

            uilabel(controlLayout, Text="Opacity");

            obj.OpacitySlider = uislider(controlLayout, ...
                Limits=[0.05, 1], ...
                Value=obj.DEFAULT_OPACITY, ...
                MajorTicks=[], ...
                MinorTicks=[], ...
                ValueChangedFcn=@(~, ~) obj.onOpacityChanged());

            obj.StatusLabel = uilabel(controlLayout, ...
                Text="Select an atlas to begin.", ...
                WordWrap="on", ...
                FontColor=[0.4, 0.4, 0.4]);
        end

        function createAxes(obj, parentLayout)

            obj.Axes = uiaxes(parentLayout);

            % Equal unit lengths on all three axes, so the brain is not
            % distorted. The limits themselves are fitted to the meshes
            % once they are rendered, in fitAxesToData.
            daspect(obj.Axes, [1, 1, 1])
            view(obj.Axes, 3)

            obj.Axes.Visible = "off";

            % Meshes sit close to the axes limits, so clipping them at the
            % box edge would cut visible slices off the brain surface.
            obj.Axes.Clipping = "off";

            % Rotation is the interaction that matters for a 3D mesh; the
            % default set for uiaxes does not enable it. Pan is left out
            % because it binds the same drag gesture as rotate, and the two
            % cannot be enabled together.
            obj.Axes.Interactions = [rotateInteraction, zoomInteraction];

            % Two opposing infinite lights keep the surface readable from
            % every viewing angle without having to move a light on rotate.
            light(obj.Axes, Position=[1, 1, 1], Style="infinite");
            light(obj.Axes, Position=[-1, -1, -0.5], Style="infinite");
        end
    end

    methods (Access = private) % Callbacks

        function onLoadButtonPushed(obj)

            selectedRow = obj.AtlasDropDown.Value;
            atlasName = obj.AtlasTable.Name(selectedRow);
            atlasVersion = obj.AtlasTable.Version(selectedRow);

            progressDialog = uiprogressdlg(obj.Figure, ...
                Title="BrainGlobe", ...
                Message="Downloading " + atlasName + " (this can take a while)...", ...
                Indeterminate="on");
            closeDialog = onCleanup(@() close(progressDialog));

            try
                atlasFolder = fovmanager.brainglobe.downloadAtlas( ...
                    atlasName, atlasVersion);

                progressDialog.Message = "Reading structures...";
                obj.StructureTable = fovmanager.brainglobe.readAtlasStructures(atlasFolder);
            catch exception
                obj.setStatus("Could not load " + atlasName + ".")
                uialert(obj.Figure, exception.message, "Could not load atlas");
                return
            end

            % Meshes are cached per atlas, so drop the previous atlas' cache.
            obj.MeshCache = dictionary(double.empty, struct.empty);

            obj.populateStructureList()
            obj.renderSelectedStructures()
        end

        function onStructureSelectionChanged(obj)
            obj.renderSelectedStructures()
        end

        function onOpacityChanged(obj)
            if ~isempty(obj.StructurePatches)
                set(obj.StructurePatches, FaceAlpha=obj.OpacitySlider.Value)
            end
        end
    end

    methods (Access = private) % Data and rendering

        function populateAtlasList(obj)

            try
                obj.AtlasTable = fovmanager.brainglobe.listAtlases();
            catch exception
                obj.AtlasDropDown.Items = "Atlas list unavailable";
                obj.setStatus("Could not reach the BrainGlobe archive.")
                uialert(obj.Figure, exception.message, "Could not list atlases");
                return
            end

            obj.AtlasDropDown.Items = obj.AtlasTable.Name + " (v" + obj.AtlasTable.Version + ")";
            obj.AtlasDropDown.ItemsData = 1:height(obj.AtlasTable);
            obj.AtlasDropDown.Enable = "on";
            obj.LoadButton.Enable = "on";

            preferredRow = find(obj.AtlasTable.Name == obj.PREFERRED_ATLAS, 1);
            if ~isempty(preferredRow)
                obj.AtlasDropDown.Value = preferredRow;
            end

            obj.setStatus(height(obj.AtlasTable) + " atlases available.")
        end

        function populateStructureList(obj)

            obj.StructureListBox.Items = obj.StructureTable.Acronym + " - " + obj.StructureTable.Name;
            obj.StructureListBox.ItemsData = obj.StructureTable.Id;
            obj.StructureListBox.Enable = "on";

            % readAtlasStructures puts the whole-brain outline first, which
            % is the most useful thing to show before anything is picked.
            obj.StructureListBox.Value = obj.StructureTable.Id(1);
        end

        function renderSelectedStructures(obj)

            selectedIds = obj.StructureListBox.Value;

            % Keep the current camera angle so changing the selection does
            % not throw away the orientation the user rotated to.
            [azimuth, elevation] = view(obj.Axes);

            delete(obj.StructurePatches)
            obj.StructurePatches = matlab.graphics.primitive.Patch.empty;

            for structureId = reshape(selectedIds, 1, [])
                mesh = obj.getMesh(structureId);
                structureRow = obj.StructureTable(obj.StructureTable.Id == structureId, :);

                obj.StructurePatches(end+1) = patch(obj.Axes, ...
                    Vertices=mesh.Vertices, ...
                    Faces=mesh.Faces, ...
                    FaceColor=structureRow.Color, ...
                    FaceAlpha=obj.OpacitySlider.Value, ...
                    EdgeColor="none", ...
                    FaceLighting="gouraud", ...
                    AmbientStrength=0.5, ...
                    DiffuseStrength=0.6, ...
                    SpecularStrength=0.2);
            end

            obj.fitAxesToData()

            view(obj.Axes, azimuth, elevation)

            obj.setStatus(numel(selectedIds) + " structure(s) shown.")
        end

        function fitAxesToData(obj)
        %fitAxesToData Frame the axes limits around the rendered meshes

            if isempty(obj.StructurePatches)
                return
            end

            allVertices = vertcat(obj.StructurePatches.Vertices);

            minCorner = min(allVertices, [], 1);
            maxCorner = max(allVertices, [], 1);

            % Pad by a fraction of the largest extent, using the same
            % padding on every axis so equal aspect is preserved and the
            % surface does not sit flush against the axes box.
            padding = 0.05 * max(maxCorner - minCorner);

            obj.Axes.XLim = [minCorner(1), maxCorner(1)] + [-padding, padding];
            obj.Axes.YLim = [minCorner(2), maxCorner(2)] + [-padding, padding];
            obj.Axes.ZLim = [minCorner(3), maxCorner(3)] + [-padding, padding];

            % Freeze the aspect ratio so rotating does not rescale the view.
            axis(obj.Axes, "vis3d")
        end

        function mesh = getMesh(obj, structureId)
        %getMesh Return the mesh of a structure, reading it only once

            if isKey(obj.MeshCache, structureId)
                mesh = obj.MeshCache(structureId);
                return
            end

            meshFile = obj.StructureTable.MeshFile(obj.StructureTable.Id == structureId);

            [vertices, faces] = fovmanager.brainglobe.readObjMesh(meshFile);

            mesh = struct("Vertices", vertices, "Faces", faces);
            obj.MeshCache(structureId) = mesh;
        end

        function setStatus(obj, message)
            obj.StatusLabel.Text = message;
            drawnow limitrate
        end
    end
end
