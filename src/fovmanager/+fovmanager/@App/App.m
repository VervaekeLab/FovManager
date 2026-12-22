classdef App < handle

    properties (Constant, Hidden = true)
        ICONS = uim.style.IconSet(fovmanager.App.getIconPath)

        PLOTCOLORS = struct('EdgeColor', ones(1,3)*0.2, ...
                            'EdgeColorSelected', 'g')

        figureSizeSmall = [440, 580];
        figureMargins = [30, 30, 30, 58];
    end

    properties

        hFigure
        hAxes

        Atlas       % fovmanager.atlas.Atlas providing the brain surface map

        selectedObject
    end

    properties (SetAccess = private)
        Inventory   % fovmanager.Inventory with the records shown on the map
    end

    properties (Access = private)

        % The map objects of each subject, in the order of the subject
        % selection menu. The FoVs of a window are in its fovArray.
        mapObjects = struct('SubjectId', {}, 'Windows', {}, 'Injections', {}, 'Annotations', {})

        initialized = false
        isSaved = true
        currentFile = '';
        hSetDefaultMenuItem % Menu item that makes currentFile the default inventory file

        WindowMouseMotionListener
        WindowMouseReleaseListener
        DataCursorToggledListener
        PreferenceListeners = event.listener.empty % Apply a preference when it changes

        % Temp handles...
        subjectDropdownMenu

        textCoords
        mapCoordinatesMode = 'none'
        hObjectInformation

        hAnnotationAxes

        hRegions
        hMapBoundary
        hHighlightedRegion

        hInfoBox
        hSlider

        pointerManager

        tempFovHandles
        prevMousePointAx
        hBg % Background / patch everything outside window...

        resizeRectHandle            % Imrect handle for resizing FoVs.

        hMapLabels

        % Widgets...
        Toolbar

        msgBox
    end

    methods % Structors

        function obj = App(mode, options)

            arguments
                mode (1,1) double {mustBeMember(mode, [1 2])} = 1
                options.Atlas (1,1) string = ""
            end

            fovmanager.internal.importLegacyPreferences();

            obj.Inventory = fovmanager.Inventory();

            % Resolve and remember the selected atlas.
            atlasChoice = options.Atlas;
            if atlasChoice == ""
                atlasChoice = fovmanager.getpref("Atlas");
            end
            obj.Atlas = fovmanager.atlas.Atlas.fromName(atlasChoice);

            % Load the atlas before saving the choice, so that an atlas that
            % cannot be downloaded or built does not become the preference.
            obj.Atlas.getAxisLimits();
            fovmanager.setpref(Atlas=atlasChoice)

            if mode == 1
                obj.initializeGui()
                obj.createAxesContextMenu()

            elseif mode == 2
                obj.initializeGuiSimple()
            end

            obj.pointerManager = uim.interface.PointerManager(obj.hFigure, ...
                obj.hAxes, {'zoomIn', 'zoomOut', 'pan', 'dataCursor'});

            hDataCursor = obj.pointerManager.Pointers.dataCursor;
            hDataCursor.CursorMovedFcn = @obj.onMouseOver;

            el = listener(hDataCursor, 'ToggledPointerTool', @obj.onDataCursorToggled);
            obj.DataCursorToggledListener = el;

            % Create UIComponentCanvas for drawing uicontrols and widget on.
            % The canvas registers itself in the figure's appdata;
            % consumers retrieve it via UIComponentCanvas.getOrCreate.
            uim.UIComponentCanvas(obj.hFigure);

            obj.addComponents()
            obj.addToolbar()

            obj.setAppearance()

            obj.hFigure.Visible = 'on';

            obj.initialized = true;
            obj.isSaved = true;

            if mode == 1
                obj.listenToPreferences()
            end

            if ~nargout
                clear obj
            end
        end

        function delete(obj)
        end

        function quit(obj)

            if obj.initialized

                % Save database
                if ~obj.isSaved
                    answer = questdlg('Do you want to save changes to the fov inventory?');
                    switch lower(answer)
                        case 'yes'
                            obj.saveFovDatabase()
                        case 'cancel'
                            return
                    end
                end

                obj.setAppState("FigureLocation", obj.hFigure.Position(1:2))
            end

            % A closed app does not react to later preference changes.
            delete(obj.PreferenceListeners)

            % Delete map objects to get rid of listeners before deleting obj.
            for i = 1:numel(obj.mapObjects)
                obj.deleteMapObjects(i)
            end

            % Close figure
            delete(obj.hFigure)

            % Delete obj
            delete(obj)
        end
    end

    methods (Access = protected, Hidden) % Gui Construction

        function listenToPreferences(obj)
        %listenToPreferences Apply each preference the app shows when it changes
        %
        %   The settings group notifies PostSet when the active value of a
        %   setting changes: when a personal or temporary value is set,
        %   with the settings dialog, fovmanager.setpref or the settings
        %   API, and when one is cleared. Writing a value equal to the
        %   active one does not notify. The listeners are deleted with
        %   the app.

            settingsTree = settings();
            preferenceNames = ["Atlas", "Appearance", "ShowGrayscaleImages", ...
                "ShowInjections", "LabelHemisphere", "OpaqueBackground"];

            for name = preferenceNames
                obj.PreferenceListeners(end+1) = listener(settingsTree.fovmanager, name, ...
                    'PostSet', @(~, ~) obj.onPreferenceChanged(name));
            end
        end

        function onPreferenceChanged(obj, preferenceName)
        %onPreferenceChanged Apply the new value of a preference to the app

            if ~isvalid(obj) || ~obj.initialized || ~isvalid(obj.hFigure)
                return
            end

            value = fovmanager.getpref(preferenceName);

            % An error from applying a value, such as an atlas that cannot
            % be downloaded, is shown in the app rather than lost in the
            % listener.
            try
                switch preferenceName
                    case "Atlas"
                        obj.switchAtlas(value)
                    case "Appearance"
                        obj.setAppearance()
                    case "OpaqueBackground"
                        obj.makeBackgroundOpaque()
                    otherwise
                        obj.onSettingsChanged(char(preferenceName), value)
                end
            catch ME
                obj.msgBox.displayMessage(ME.message, 3)
            end
        end

        function onSettingsChanged(obj, fieldname, value)
           switch fieldname
                case 'ShowGrayscaleImages'
                    for i = 1:numel(obj.mapObjects)
                        for j = 1:numel(obj.mapObjects(i).Windows)
                            obj.mapObjects(i).Windows(j).setGrayscaleImage(value)
                        end
                    end

                case 'ShowInjections'
                    obj.changeSelectedSubject() % Refresh current subject

                case 'LabelHemisphere'
                    if ~isempty(obj.hMapLabels)

                        txtPos = cat(1, obj.hMapLabels.Position);

                        switch value
                            case 'left'
                                txtPos(:,1) =  -1 * abs( txtPos(:, 1) );
                            case 'right'
                                txtPos(:,1) = abs( txtPos(:, 1) );
                        end

                        txtPos = arrayfun(@(i) txtPos(i,:), 1:numel(obj.hMapLabels), 'uni', 0);

                        set(obj.hMapLabels, {'Position'}, txtPos' )
                   end
           end
        end

        function toggleResize(obj, src, ~)

            switch src.Tooltip
                case 'Maximize Figure'
                    src.Icon = obj.ICONS.minimize;
                    src.Tooltip = 'Restore Figure';
                    screenSize = get(0, 'ScreenSize');
                    obj.setAppState("FigureLocation", obj.hFigure.Position(1:2))

                    height = screenSize(4)-80;
                    width = height .* obj.hFigure.Position(3)./obj.hFigure.Position(4);
                    newPosition = [(screenSize(3)-width)/2, 5, width, height];
                    obj.hFigure.Position = newPosition;

                    obj.Toolbar.Spacing = 12;
                    obj.setAxesPosition()

                case 'Restore Figure'
                    src.Icon = obj.ICONS.maximize2;
                    src.Tooltip = 'Maximize Figure';

                    figureLocation = obj.getAppState("FigureLocation");
                    figurePosition = [figureLocation, obj.figureSizeSmall];
                    obj.hFigure.Position = figurePosition;
                    obj.Toolbar.Spacing = 7;
                    obj.setAxesPosition()
            end

            obj.hAnnotationAxes.XLim = [1, obj.hAnnotationAxes.Position(3)];
            obj.hAnnotationAxes.YLim = [1, obj.hAnnotationAxes.Position(4)];

            obj.setSubjectSelectorPosition()
            obj.msgBox.resetAxesPosition()
        end

        function setAppearance(obj, newAppearance)
        %setAppearance Show the app in the appearance of the Appearance preference
        %
        %   setAppearance(obj, newAppearance) sets the preference, and the
        %   preference listener applies it.

            if nargin >= 2
                fovmanager.setpref(Appearance=newAppearance)
                return
            end

            S = obj.getAppearance(fovmanager.getpref("Appearance"));

            % Set colors of figure and axes
            obj.hFigure.Color = S.FigureBackgroundColor;
            obj.hAxes.Color = S.AxesBackgroundColor;
            obj.hAxes.XAxis.Color = S.AxesForegroundColor;
            obj.hAxes.YAxis.Color = S.AxesForegroundColor;
            obj.hAxes.GridColor = S.AxesForegroundColor;
            obj.hAxes.GridAlpha = S.AxesGridAlpha;

            obj.hAxes.MinorGridColor = S.AxesForegroundColor;
            obj.hAxes.MinorGridAlpha = S.AxesGridAlpha / 2;

            % Change appearance of toolbar
            obj.Toolbar.BackgroundAlpha = S.ToolbarAlpha;
            obj.Toolbar.DarkMode = S.ToolbarDarkMode;

            obj.hSlider.TextColor = S.AxesForegroundColor;

            % Set color of data cursor
            hDataCursor = obj.pointerManager.Pointers.dataCursor;
            hDataCursor.CursorColor = S.AxesForegroundColor;

            % Set map region transparency and boundary color.
            if ~isempty(obj.hRegions)
                validRegions = obj.hRegions(isvalid(obj.hRegions));
                set(validRegions, 'FaceAlpha', S.MapAlpha)
            end
            if ~isempty(obj.hMapBoundary) && all(isvalid(obj.hMapBoundary))
                obj.hMapBoundary.FaceColor = S.AxesForegroundColor;
                obj.hMapBoundary.FaceAlpha = S.MapAlpha;
            end
        end

        function editSettings(obj)
            preferences = fovmanager.getpref();

            prompts = [ ...
                "Show grayscale images (0 or 1)"
                "Show injections (0 or 1)"
                "Label hemisphere (left or right)"
                "Ask before delete (0 or 1)"
            ];
            defaultAnswers = { ...
                num2str(preferences.ShowGrayscaleImages)
                num2str(preferences.ShowInjections)
                char(preferences.LabelHemisphere)
                num2str(preferences.AskBeforeDelete)
            };
            answers = inputdlg(prompts, "FovManager Settings", 1, defaultAnswers);

            if isempty(answers)
                return
            end

            newValues = struct( ...
                'ShowGrayscaleImages', logical(str2double(answers{1})), ...
                'ShowInjections', logical(str2double(answers{2})), ...
                'LabelHemisphere', validatestring(answers{3}, {'left', 'right'}), ...
                'AskBeforeDelete', logical(str2double(answers{4})));

            % The preference listeners apply the values that changed.
            preferenceNames = fieldnames(newValues);
            for i = 1:numel(preferenceNames)
                preferences.(preferenceNames{i}) = newValues.(preferenceNames{i});
            end
        end

% % % %  Methods for setting up the gui

        function initializeGui(obj)

            obj.createFigure()
            obj.createMenu()

            obj.createAxes()
            obj.plotMap()

            obj.createAnnotationAxes()

            % The app's own zoom, pan and cursor tools handle the mouse, so
            % the axes toolbar and default interactions are turned off.
            obj.hAxes.Toolbar.Visible = 'off';
            disableDefaultInteractivity(obj.hAxes)

            obj.msgBox = uim.widget.MessageBox(obj.hAxes, 'Units', 'pixel', ...
                            'MinSize', [300, 50]);

            % Define slider position and add slidebar
            sliderSize = [100, 15];
            sliderPosX = sum(obj.hAxes.Position([1,3])) - sliderSize(1) - 5;
            sliderPosY = sum(obj.hAxes.Position([2,4])) - sliderSize(2) - 20;

            obj.hSlider = uim.widget.Slider('Parent', obj.hFigure, 'Units', 'pixel');
            obj.hSlider.Position = [sliderPosX, sliderPosY, sliderSize];
            obj.hSlider.Visible = 'off';

            % Textbox for showing coordinates on map
            obj.textCoords = text(obj.hAxes, 0,0, '0, 0', 'BackgroundColor', 'w', 'EdgeColor', 'k');
            obj.textCoords.VerticalAlignment = 'bottom';
            obj.textCoords.FontSize = 14;
            obj.textCoords.Visible = 'off';

            % Textbox for showing object information when selected
            obj.hObjectInformation = text(obj.hAxes, 0,0, '');
            obj.hObjectInformation.BackgroundColor = 'w';
            obj.hObjectInformation.EdgeColor = ones(1,3)*0.2;
            obj.hObjectInformation.Visible = 'off';
            obj.hObjectInformation.Tag = 'Info Text';

        end

        function initializeGuiSimple(obj)

            [obj.hFigure, obj.hAxes] = fovmanager.view.showMap(Atlas=obj.Atlas);
            obj.hFigure.Name = 'Cortex Dorsal Map';
            obj.hFigure.MenuBar             = 'none';

            set(obj.hAxes.Children, 'HitTest', 'off', 'PickableParts', 'none')
            obj.hAxes.ButtonDownFcn = @obj.mousePressAxes;

            obj.hFigure.UserData.App = obj;

            % Textbox for showing object information when selected
            obj.hObjectInformation = text(obj.hAxes, 0,0, '');
            obj.hObjectInformation.BackgroundColor = 'w';
            obj.hObjectInformation.EdgeColor = ones(1,3)*0.2;
            obj.hObjectInformation.Visible = 'off';
            obj.hObjectInformation.Tag = 'Info Text';
        end

        function createFigure(obj)

            % Get position from the last session
            figureLocation = obj.getAppState("FigureLocation");
            figurePosition = [figureLocation, obj.figureSizeSmall];

            obj.hFigure = figure('Visible', 'off');
            obj.hFigure.MenuBar             = 'none';
            obj.hFigure.ToolBar             = 'none';
            obj.hFigure.Resize              = 'off';
            obj.hFigure.Position            = figurePosition;
            obj.hFigure.FileName            = '';
            obj.hFigure.NumberTitle         = 'off';
            obj.hFigure.Name                = 'FOV Manager';
            obj.hFigure.WindowKeyPressFcn   = @obj.keyPress;
            obj.hFigure.CloseRequestFcn     = @(src, event) obj.quit;
        end

        function createMenu(obj)

            mItem(1) = uimenu(obj.hFigure, 'Text', 'File');
            mSubItem(1) = uimenu(mItem(1), 'Text', 'Open Recent Fov Inventory');

            % todo update when new inventories are loaded, not just on
            % startup
            obj.setSubMenuRecentFiles(mSubItem(1))

            mSubItem(2) = uimenu(mItem(1), 'Text', 'Load Fov Inventory', 'Separator', 'on');
            mSubItem(2).Callback = @(src, evt) obj.loadFovDatabase;
            mSubItem(2).Accelerator = 'l';
            mSubItem(3) = uimenu(mItem(1), 'Text', 'Save Fov Inventory');
            mSubItem(3).Callback = @(src, evt) obj.saveFovDatabase;
            mSubItem(3).Accelerator = 's';
            mSubItem(4) = uimenu(mItem(1), 'Text', 'Export Map As...', 'Separator', 'on');

            mSubItem(5) = uimenu(mSubItem(4), 'Text', 'Image (Png)', 'Enable', 'off');
            mSubItem(6) = uimenu(mSubItem(4), 'Text', 'Image (Eps)', 'Enable', 'off');

            mItem(2) = uimenu(obj.hFigure, 'Text', 'Edit');
            mSubItem(3) = uimenu(mItem(2), 'Text', 'Undo', 'Enable', 'off');
            mSubItem(3).Accelerator = 'z';
            mSubItem(3) = uimenu(mItem(2), 'Text', 'Redo', 'Enable', 'off');
            mSubItem(3).Accelerator = 'y';
            mSubItem(4) = uimenu(mItem(2), 'Text', 'Copy', 'Separator', 'on', 'Enable', 'off');
            mSubItem(4).Accelerator = 'c';
            mSubItem(5) = uimenu(mItem(2), 'Text', 'Paste', 'Enable', 'off');
            mSubItem(5).Accelerator = 'v';
            mSubItem(6) = uimenu(mItem(2), 'Text', 'Delete', 'Separator', 'on', 'Enable', 'off');
            mSubItem(6).Accelerator = char(8);

            mItem(5) = uimenu(obj.hFigure, 'Text', 'Inventory');
            mSubItem(1) = uimenu(mItem(5), 'Text', 'Add New Subject');
            mSubItem(1).Callback = @obj.addSubject;
            mSubItem(1).Accelerator = 'n';
            mSubItem(2) = uimenu(mItem(5), 'Text', 'Edit Subject ID');
            mSubItem(2).Callback = @obj.editSubject;
            mSubItem(3) = uimenu(mItem(5), 'Text', 'Edit Label');
            mSubItem(3).Callback = @obj.editSubject;
            mSubItem(4) = uimenu(mItem(5), 'Text', 'Delete Subject', 'Separator', 'on');
            mSubItem(4).Callback = @obj.deleteSubject;
            mSubItem(5) = uimenu(mItem(5), 'Text', 'Sort Subjects by ID', 'Separator', 'on', 'Enable', 'off');
            mSubItem(5).Callback = [];

            mItem(6) = uimenu(obj.hFigure, 'Text', 'Map Objects');
            mSubItem(1) = uimenu(mItem(6), 'Text', 'Add Cranial Window');
            mSubItem(1).Callback = @(src, event) obj.addObjectToSubject('window');
            mSubItem(1).Accelerator = 'w';
            mSubItem(2) = uimenu(mItem(6), 'Text', 'Set Cranial Window Position', 'Enable', 'off');
            mSubItem(2).Callback = [];
            mSubItem(3) = uimenu(mItem(6), 'Text', 'Add Field of View');
            mSubItem(3).Separator = 'on';
            mSubItem(3).Callback = @(src, event) obj.addFov();
            mSubItem(3).Accelerator = 'f';
            mSubItem(4) = uimenu(mItem(6), 'Text', 'Add Session to Field of View', 'Enable', 'off');
            mSubItem(4).Callback = [];
            mSubItem(5) = uimenu(mItem(6), 'Text', 'Add RoIs to Session/FoV', 'Enable', 'off');
            mSubItem(5).Callback = [];

            mSubItem(6) = uimenu(mItem(6), 'Text', 'Add Injection(s)', 'Separator', 'on');
            mSubItem(6).Callback = @(src, event) obj.addObjectToSubject('injection');
            mSubItem(6).Accelerator = 'i';

            mSubItem(7) = uimenu(mItem(6), 'Text', 'Add Annotation(s)', 'Separator', 'on', 'Enable', 'off');
            mSubItem(7).Callback = @(src, event) obj.addObjectToSubject('annotation');

            mItem(3) = uimenu(obj.hFigure, 'Text', 'Show');
            mSubItem(2) = uimenu(mItem(3), 'Text', 'Show All FoVs');
            mSubItem(2).Callback = @obj.showAllFovs;
            mSubItem(3) = uimenu(mItem(3), 'Text', 'Show Map Labels');
            mSubItem(3).Callback = @obj.showMapLabels;
            mSubItem(4) = uimenu(mItem(3), 'Text', 'Show Fine Grid', 'Separator', 'on');
            mSubItem(4).Callback = @obj.showMinorGrid;
            mSubItem(4).Accelerator = 'g';
            mSubItem(5) = uimenu(mItem(3), 'Text', 'Show Transparency Slider');
            mSubItem(5).Callback = @obj.showTransparencySlider;
            mSubItem(5).Accelerator = 't';

            mItem(7) = uimenu(obj.hFigure, 'Text', 'Atlas', 'Tag', 'Atlas Menu');
            obj.updateAtlasMenu()

            mItem(4) = uimenu(obj.hFigure, 'Text', 'More');
            % Enabled once the inventory has a file, see setCurrentFile.
            obj.hSetDefaultMenuItem = uimenu(mItem(4), 'Text', 'Set Current Inventory as Default', ...
                'Enable', 'off', 'Callback', @(~, ~) obj.setCurrentInventoryAsDefault());

            mSubItem(1) = uimenu(mItem(4), 'Text', 'Set Appeareance');
            mSubItem(2) = uimenu(mSubItem(1), 'Text', 'Light');
            mSubItem(2).Callback = @(s,e,a) obj.setAppearance('light');
            mSubItem(3) = uimenu(mSubItem(1), 'Text', 'Dark');
            mSubItem(3).Callback = @(s,e,a) obj.setAppearance('dark');
        end

        function setSubMenuRecentFiles(obj, hMenu)
        %setSubMenuRecentFiles List recent files in submenu

            if nargin < 2
                hMenu = findobj(obj.hFigure, 'Text', 'Open Recent Fov Inventory');
            end

            if ~isempty(hMenu.Children)
                delete(hMenu.Children)
            end

            recentFiles = cellstr(obj.getAppState("RecentInventoryFiles"));
            for i = 1:numel(recentFiles)

                filePath = recentFiles{i};
                if isempty(filePath); continue; end

                [~, fileName] = fileparts(filePath);

                mSubItemTmp = uimenu(hMenu, 'Text', fileName);
                mSubItemTmp.Callback = @(src, evt, p) obj.loadFovDatabase(filePath);
                mSubItemTmp.Accelerator = num2str(i);
            end
        end

        function createAxes(obj)
        %createAxes Create and configure axes for plotting map and objects

            obj.hAxes = axes();
            obj.hAxes.Units = 'pixel';
            obj.setAxesPosition()

            hold(obj.hAxes, 'on')

            % Axis frame is defined by the selected atlas.
            limits = obj.Atlas.getAxisLimits();
            xLim = limits(1:2);
            yLim = limits(3:4);

            setappdata(obj.hAxes, 'XLimOrig', xLim)
            setappdata(obj.hAxes, 'YLimOrig', yLim)

            obj.hAxes(1).XLim = xLim;
            obj.hAxes(1).YLim = yLim;
            obj.hAxes(1).XTick = ceil(xLim(1)):floor(xLim(2));
            obj.hAxes(1).YTick = ceil(yLim(1)):floor(yLim(2));
            obj.hAxes(1).DataAspectRatio = [1 1 1];
            obj.hAxes(1).DataAspectRatioMode = 'manual';

            obj.hAxes.GridLineStyle = '-';
            obj.hAxes.MinorGridLineStyle = '-';

            obj.hAxes.XGrid = 'on';
            obj.hAxes.YGrid = 'on';
            obj.hAxes.XMinorTick = 'on';
            obj.hAxes.YMinorTick = 'on';
            obj.hAxes.Box = 'on';

            obj.hAxes.ButtonDownFcn = @obj.mousePressAxes;
        end

        function setAxesPosition(obj)
        %setAxesPosition Set axes position based on figure height & map AR

            figurePosition = getpixelposition(obj.hFigure);

            % Calculate axes size and set position. Width follows the map
            % aspect ratio (x range / y range) of the selected atlas.
            limits = obj.Atlas.getAxisLimits();
            mapAspectRatio = (limits(2) - limits(1)) / (limits(4) - limits(3));
            axesHeight = figurePosition(4) - sum(obj.figureMargins([2,4]));
            axesWidth = axesHeight .* mapAspectRatio;
            axesLocation = obj.figureMargins(1:2);
            obj.hAxes.Units = 'pixel';
            obj.hAxes.Position = [axesLocation, axesWidth, axesHeight];

            % Adjust figure width so that figure wraps around axes.
            figureWidth = axesWidth + sum(obj.figureMargins([1,3]));
            obj.hFigure.Position(3) = figureWidth;
        end

        function plotMap(obj)
        %plotMap Plot the dorsal surface map for the selected atlas

            hRegions = fovmanager.view.plotAtlasMap(obj.hAxes, obj.Atlas);
            obj.hRegions = hRegions;

            % A region with an empty tag is the map boundary; keep a handle
            % so its color can be set with the appearance.
            isBoundary = cellfun(@isempty, {hRegions.Tag});
            if any(isBoundary)
                obj.hMapBoundary = hRegions(isBoundary);
            end
        end

        function redrawMap(obj)
        %redrawMap Replace the map graphics with the current atlas.
        %   Placed map objects (windows, FoVs, injections) are left intact
        %   since they share the bregma-relative coordinate frame.

            % Remove the existing map graphics.
            delete(obj.hRegions(isvalid(obj.hRegions)))
            obj.hRegions = [];
            if ~isempty(obj.hMapBoundary)
                delete(obj.hMapBoundary(isvalid(obj.hMapBoundary)))
                obj.hMapBoundary = [];
            end
            if ~isempty(obj.hMapLabels)
                delete(obj.hMapLabels(isvalid(obj.hMapLabels)))
                obj.hMapLabels = [];
            end
            if ~isempty(obj.hHighlightedRegion) && isvalid(obj.hHighlightedRegion)
                obj.hHighlightedRegion.Vertices = ones(1,2);
                obj.hHighlightedRegion.Faces = 1;
            end

            % Update the axis frame to the new atlas.
            limits = obj.Atlas.getAxisLimits();
            xLim = limits(1:2);
            yLim = limits(3:4);
            setappdata(obj.hAxes, 'XLimOrig', xLim)
            setappdata(obj.hAxes, 'YLimOrig', yLim)
            obj.hAxes.XLim = xLim;
            obj.hAxes.YLim = yLim;
            obj.hAxes.XTick = ceil(xLim(1)):floor(xLim(2));
            obj.hAxes.YTick = ceil(yLim(1)):floor(yLim(2));
            obj.setAxesPosition()

            % Draw the new map and push it beneath the placed map objects.
            % hRegions already includes the boundary region, if any.
            obj.plotMap()
            if ~isempty(obj.hRegions)
                uistack(obj.hRegions(:), 'bottom')
            end

            % Re-apply appearance so boundary color and transparency match.
            obj.setAppearance()
        end

        function updateAtlasMenu(obj)
        %updateAtlasMenu List the atlases in the Atlas menu and check the active one.
        %   The menu lists the bundled atlases, the BrainGlobe atlases whose
        %   map has been built, and the active atlas, followed by an item
        %   that selects another BrainGlobe atlas.

            hMenu = findobj(obj.hFigure, 'Tag', 'Atlas Menu');
            delete(hMenu.Children)

            bundledNames = fovmanager.atlas.Atlas.available();
            brainGlobeNames = "brainglobe:" + fovmanager.brainglobe.listPreparedAtlases();
            if startsWith(obj.Atlas.Name, "brainglobe:")
                brainGlobeNames = unique([brainGlobeNames; obj.Atlas.Name]);
            end

            atlasNames = [bundledNames(:); brainGlobeNames(:)];
            for i = 1:numel(atlasNames)
                atlasName = atlasNames(i);
                if startsWith(atlasName, "brainglobe:")
                    label = "BrainGlobe: " + extractAfter(atlasName, "brainglobe:");
                else
                    label = fovmanager.atlas.Atlas.fromName(atlasName).DisplayName;
                end
                hAtlasItem = uimenu(hMenu, 'Text', char(label), 'Tag', char("atlas:" + atlasName));
                hAtlasItem.Checked = matlab.lang.OnOffSwitchState(atlasName == obj.Atlas.Name);
                hAtlasItem.Separator = matlab.lang.OnOffSwitchState(i == numel(bundledNames) + 1);
                hAtlasItem.Callback = @(s, e) obj.switchAtlas(atlasName);
            end

            uimenu(hMenu, 'Text', 'Other BrainGlobe Atlas...', 'Separator', 'on', ...
                'Callback', @(s, e) obj.selectBrainGlobeAtlas());
        end

        function selectBrainGlobeAtlas(obj)
        %selectBrainGlobeAtlas Pick an atlas of the BrainGlobe archive and show it.
        %   Lists the atlases of the BrainGlobe archive, or, without a
        %   connection to it, the atlases already downloaded, and switches
        %   to the one picked. Using an atlas the first time downloads it
        %   and builds its map.

            try
                atlasNames = fovmanager.brainglobe.listAtlases().Name;
            catch ME
                if ~startsWith(ME.identifier, ["MATLAB:webservices", "fovmanager:brainglobe:NoAtlasesFound"])
                    rethrow(ME)
                end
                cachedFolders = dir(fullfile(fovmanager.brainglobe.getCacheDirectory(), "*_v*"));
                atlasNames = unique(regexprep(string({cachedFolders([cachedFolders.isdir]).name}), ...
                    "_v[\d.]+$", ""));
                obj.msgBox.displayMessage(['The BrainGlobe archive could not be reached. ', ...
                    'Showing downloaded atlases.'], 3)
            end
            if isempty(atlasNames)
                errordlg('No BrainGlobe atlases are available.', 'BrainGlobe Atlas')
                return
            end

            [index, isSelected] = listdlg('PromptString', 'Select a BrainGlobe atlas:', ...
                'SelectionMode', 'single', 'ListString', cellstr(atlasNames), ...
                'ListSize', [300, 300], 'Name', 'BrainGlobe Atlas');
            if ~isSelected
                return
            end

            obj.msgBox.displayMessage(['Preparing the atlas. Downloading it ', ...
                'the first time can take several minutes...'])
            drawnow
            clearMessage = onCleanup(@() obj.msgBox.clearMessage());
            try
                obj.switchAtlas("brainglobe:" + atlasNames(index))
            catch ME
                errordlg(sprintf('The atlas could not be shown: %s', ME.message), 'BrainGlobe Atlas')
            end
        end

        function addToolbar(obj)
        %ADDTOOLBAR Add toolbar with tools to the map axes

            % Calculate the position of the toolbar.
            toolbarHeight = 30;

            uicc = getappdata(obj.hFigure, 'UIComponentCanvas');

            padX = sum(obj.subjectDropdownMenu.Position([1,3])) + 8;

            % Create toolbar
            hToolbar = uim.widget.Toolbar(uicc, ...
                'Margin', [0,0,0,0],      'ComponentAlignment', 'left', ...
                'BackgroundAlpha', 0.7,     'DarkMode', 'off', ...
                'BackgroundColor', 'k',     'BackgroundMode', 'full', ...
                'Padding', [padX,4,8,4],       'NewButtonSize', 22, ...
                'Spacing', 8);

            hToolbar.addSeparator()
            hToolbar.addButton('Icon', obj.ICONS.zoomIn, 'Mode', 'togglebutton', 'Tag', 'zoomIn', 'Tooltip', 'Zoom In (q)', 'Style', uim.style.ButtonDarkMode)%, 'CornerRadius', 0, 'Style', uim.style.ButtonLightMode')
            hToolbar.addButton('Icon', obj.ICONS.zoomOut, 'Mode', 'togglebutton', 'Tag', 'zoomOut', 'Tooltip', 'Zoom Out (w)', 'Style', uim.style.ButtonDarkMode)%, 'Style', uim.style.ButtonLightMode2)
            hToolbar.addButton('Icon', obj.ICONS.hand4, 'Mode', 'togglebutton', 'Tag', 'pan', 'Tooltip', 'Pan (y)')
            hToolbar.addButton('Icon', obj.ICONS.cursor, 'Mode', 'togglebutton', 'Tag', 'dataCursor', 'Tooltip', 'Info Cursor (x)')

            hToolbar.addSeparator()
            hToolbar.addButton('Icon', obj.ICONS.grid, 'Mode', 'togglebutton', 'Tag', 'grid', 'Tooltip', 'Show Grid', 'Callback', @obj.showGrid)
            hToolbar.addButton('Icon', obj.ICONS.maximize, 'Mode', 'pushbutton', 'Tag', 'maximize', 'Tooltip', 'Maximize Figure', 'Callback', @obj.toggleResize)
            hToolbar.addSeparator()
            hToolbar.addButton('Icon', obj.ICONS.preferences, 'Mode', 'pushbutton', 'Tag', 'Settings', 'Tooltip', 'Preferences (cmd-p)', 'Callback', @(~, ~) obj.editSettings)
            hToolbar.addButton('Icon', obj.ICONS.question, 'Mode', 'pushbutton', 'Tag', 'Help', 'Tooltip', 'Help (shift-h)', 'Callback', @(~, ~) obj.showHelp)

            obj.Toolbar = hToolbar;

            % Get handle for pointerManager interface
            hPm = obj.pointerManager;

            % Add listeners for toggling of modes from the pointertools to the
            % buttons. Also connect to buttonDown to toggling of the pointer
            % tools.
            pointerModes = {'zoomIn', 'zoomOut', 'pan', 'dataCursor'};

            for i = 1:numel(pointerModes)
                pointerMode = pointerModes{i};
                hBtn = hToolbar.getHandle(pointerMode);
                hBtn.Callback = @(~,~) togglePointerMode(hPm, pointerMode);
                hBtn.addToggleListener(hPm.Pointers.(pointerMode), 'ToggledPointerTool')
            end

        end

        function addComponents(obj)

            xPosition = 5;
            yPosition = obj.hFigure.Position(4) - 25 - 5;

           % Create the subject selection menu
            obj.subjectDropdownMenu = uicontrol('Parent', obj.hFigure);
            obj.subjectDropdownMenu.Style = 'popup';
            obj.subjectDropdownMenu.String = {'No Selection'};
            obj.subjectDropdownMenu.Callback = @(src, event) obj.hFigure;
            obj.subjectDropdownMenu.Position = [xPosition, yPosition 135 25];
            obj.subjectDropdownMenu.Callback = @obj.onSubjectSelectionChanged;
            obj.subjectDropdownMenu.FontSize = 13;

            happy = false;
            while ~happy
                if obj.subjectDropdownMenu.Extent(4) > 23
                    obj.subjectDropdownMenu.FontSize = obj.subjectDropdownMenu.FontSize - 1;
                else
                    happy = true;
                end
            end

            obj.setSubjectSelectorPosition()
        end

        function setSubjectSelectorPosition(obj)

            componentHeight = obj.subjectDropdownMenu.Extent(4);
            obj.subjectDropdownMenu.Position(4) = componentHeight;
            obj.subjectDropdownMenu.Position(2) = obj.hFigure.Position(4) - ...
                componentHeight - 3;

            obj.subjectDropdownMenu.TooltipString = 'Subject Selection';
        end

        function createAxesContextMenu(obj)

            m = uicontextmenu(obj.hFigure);

            mitem = uimenu(m, 'Text', 'Add Cranial Window...');
            mitem.Callback = @(src, event) obj.addObjectToSubject('window');

            mitem = uimenu(m, 'Text', 'Add Injections Spots...');
            mitem.Callback = @(src, event) obj.addObjectToSubject('injection');

            mitem = uimenu(m, 'Text', 'Add Annotation...');
            mitem.Callback = @(src, event) obj.addObjectToSubject('annotation');

            obj.hAxes.UIContextMenu = m;
        end
    end

    methods

        function switchAtlas(obj, atlasName)
        %switchAtlas Change the active brain atlas while the app is running.
        %
        %   app.switchAtlas("allen") replaces the map with the given atlas,
        %   updates the axis frame and the Atlas menu, and leaves placed map
        %   objects intact. No-op if the atlas is already active.

            atlasName = string(atlasName);
            if atlasName == obj.Atlas.Name
                return
            end

            % Load the new atlas before replacing the current one, so that an
            % atlas that cannot be downloaded or built leaves the app as it was.
            newAtlas = fovmanager.atlas.Atlas.fromName(atlasName);
            newAtlas.getAxisLimits();

            obj.Atlas = newAtlas;
            fovmanager.setpref(Atlas=atlasName)

            obj.redrawMap()
            obj.updateAtlasMenu()
        end

        function orientation = getFovOrientation(~)
            % The orientation of the images of new FoVs, which the
            % microscope of the setup gives.
            setup = fovmanager.setup.Configuration.current();
            orientation = fovmanager.model.Orientation( ...
                FlipHorizontal=setup.ImageFlipHorizontal, ...
                FlipVertical=setup.ImageFlipVertical, ...
                RotationAngle=setup.ImageRotationAngle);
        end

        function createAnnotationAxes(obj)

            %Todo: Remove this. Move some things as widget to ui component
            %axes. Ie, the tooltip/datacursor info textbox

            obj.hAnnotationAxes = axes(obj.hFigure);
            obj.hAnnotationAxes.Units = 'pixel';
            obj.hAnnotationAxes.Position = obj.hAxes.Position;
            obj.hAnnotationAxes.XLim = [1, obj.hAnnotationAxes.Position(3)];
            obj.hAnnotationAxes.YLim = [1, obj.hAnnotationAxes.Position(4)];
            obj.hAnnotationAxes.Tag = 'Annotation Axes';

            hLink = linkprop([obj.hAxes, obj.hAnnotationAxes], 'Position');
            setappdata(obj.hAnnotationAxes, 'LinkObject', hLink)

            obj.hAnnotationAxes.Visible = 'off';
            obj.hAnnotationAxes.HandleVisibility = 'off';

            % This is a display-only overlay sitting on top of the map axes.
            % Make it transparent to mouse picking so clicks reach the map
            % axes below; otherwise it swallows the button-down events the
            % zoom/pan pointer tools rely on (R2025a+ no longer lets clicks
            % pass through an invisible axes automatically).
            obj.hAnnotationAxes.PickableParts = 'none';
            obj.hAnnotationAxes.HitTest = 'off';

            obj.plotInfoBox()

            obj.hHighlightedRegion = patch([1,1,1,1], [1,1,1,1], 'c', 'Parent', obj.hAxes);
            obj.hHighlightedRegion.PickableParts = 'none';
            obj.hHighlightedRegion.HitTest = 'off';
        end

        function plotInfoBox(obj)

            obj.hInfoBox = text(obj.hAnnotationAxes, 0,0, '');

            obj.hInfoBox(1).Color = ones(1,3)*0.9;
            obj.hInfoBox(1).VerticalAlignment = 'bottom';
            obj.hInfoBox(1).Margin = 5;
            obj.hInfoBox(1).FontSize = 12;
            x = obj.hInfoBox(1).Extent([1,1,3,3]);
            y = obj.hInfoBox(1).Extent([1,4,4,1]);

            obj.hInfoBox(2) = patch(obj.hAnnotationAxes, x, y, 'k', 'FaceAlpha', 0.5);
            obj.hInfoBox(2).Clipping = 'off';
            uistack(obj.hInfoBox(1), 'up')
            set(obj.hInfoBox, 'Visible', 'off');
        end

        function updateInfoBox(obj, msg)

            if isempty(obj.hInfoBox); return; end

            coords = get(obj.hAnnotationAxes, 'CurrentPoint');

            obj.hInfoBox(1).String = msg;
            obj.hInfoBox(1).Position(1:2) = coords(1, 1:2) + [10, 10];

            % todo: update size only when text changes. otherwise, just
            % apply shift.

            x = obj.hInfoBox(1).Extent([1,1,1,1]) + obj.hInfoBox(1).Extent([3,3,3,3]) .* [0,0,1,1] + [-1,-1,1,1].*2.5;
            y = obj.hInfoBox(1).Extent([2,2,2,2]) + obj.hInfoBox(1).Extent([4,4,4,4]) .* [0,1,1,0] + [-1,1,1,-1].*2.5;

            obj.hInfoBox(2).XData = x;
            obj.hInfoBox(2).YData = y;
        end

        function showGraphicalHandle(~, handle)
            if ~isempty(handle) && isequal( handle(1).Visible, 'off')
                set(handle, 'Visible', 'on')
            end
        end

        function hideGraphicalHandle(~, handle)
            if ~isempty(handle) && isequal( handle(1).Visible, 'on')
                set(handle, 'Visible', 'off')
            end
        end

        function saveFovDatabase(obj, savePath, forceSave)

            if nargin < 2
                savePath = '';
            end

            if nargin < 3
                forceSave = false;
            end

            preferences = fovmanager.getpref();
            defaultFilePath = char(preferences.DefaultInventoryFile);

            % Determine which path is starting point
            if isempty(obj.currentFile)
                initPath = defaultFilePath;
            else
                initPath = obj.currentFile;
            end

            % Determine if default path should be used for saving
            if isempty(savePath)
                if preferences.UseDefaultInventoryFile && ~isempty(obj.currentFile)
                    if strcmp(defaultFilePath, obj.currentFile)
                        savePath = defaultFilePath;
                    else
                        answer = questdlg('It seems like you are trying to overwrite the default fov database file with another file. Is this what you want to do?');
                        switch lower(answer)
                            case 'yes'
                                savePath = defaultFilePath;
                            otherwise
                                % Continue to next if block
                        end
                    end
                end
            end

            % Get savePath from user if the default is not to be used.
            if ~exist('savePath', 'var') || isempty(savePath)
                [filename, folder] = uiputfile({'*.mat'}, '', initPath);
                savePath = fullfile(folder, filename);
                if isempty(filename) || isequal(filename, 0)
                    return
                end
            end

            savePath = obj.writeInventoryFile(obj.Inventory, savePath);
            if isempty(savePath); return; end
            obj.isSaved = true;

            obj.setCurrentFile(savePath)
            obj.updateRecentFilesList(savePath)

            % Its a little bit funny if something like this does not
            % already exist for printing output on 80 chars per line.
            msg = sprintf('FoV Inventory saved to "%s"', savePath);
            newStr = '';
            lineLength = 78;
            for ii = 1:lineLength:numel(msg)
                ie = ii+lineLength-1;
                if ie > numel(msg); ie = numel(msg); end
                newStr = sprintf('%s%s\n', newStr, msg(ii:ie) );
            end
            fprintf('%s', newStr)
        end

        function setCurrentFile(obj, filePath)
        %setCurrentFile Remember the file the inventory was loaded from or saved to
        %
        %   The file name is shown in the title bar, and the file can be
        %   made the default inventory file from the More menu.

            obj.currentFile = filePath;
            [~, fileName] = fileparts(filePath);
            obj.hFigure.Name = sprintf('FOV Manager (%s)', fileName);

            if ~isempty(obj.hSetDefaultMenuItem) && isvalid(obj.hSetDefaultMenuItem)
                obj.hSetDefaultMenuItem.Enable = 'on';
            end
        end

        function setCurrentInventoryAsDefault(obj)
        %setCurrentInventoryAsDefault Make the current file the default inventory file
        %
        %   The default inventory file is the one that
        %   fovmanager.Inventory.loadDefault loads, and that the app loads
        %   and saves without asking when UseDefaultInventoryFile is true.

            if isempty(obj.currentFile)
                obj.msgBox.displayMessage('Hint: Load or save the inventory to a file first', 2)
                return
            end

            fovmanager.setpref(DefaultInventoryFile=obj.currentFile)
            [~, fileName, extension] = fileparts(obj.currentFile);
            obj.msgBox.displayMessage(sprintf('The default inventory file is now "%s"', ...
                [fileName, extension]), 2)
        end

        function savePath = writeInventoryFile(obj, inventory, savePath)
        %writeInventoryFile Save the inventory, asking before replacing a file of an earlier version
        %
        %   savePath = writeInventoryFile(obj, inventory, savePath) saves
        %   the inventory to savePath and returns the path it was saved
        %   to, or '' if the user cancelled. Earlier versions of the FOV
        %   Manager, such as the one bundled with NANSEN, cannot read the
        %   format saved now, so a file they saved is replaced only when
        %   the user chooses to. The default is to save to a new file, and
        %   if the earlier file was the default inventory file, the new
        %   file becomes the default.

            isVersionOneFile = isfile(savePath) && ...
                ismember('fovDb', {whos('-file', savePath).name});
            if ~isVersionOneFile
                inventory.save(savePath)
                return
            end

            [folder, fileName, extension] = fileparts(savePath);
            question = sprintf(['"%s" was saved by an earlier version of the FOV Manager, ', ...
                'which cannot open the format saved now. Save to a new file, or replace it?'], ...
                [fileName, extension]);
            answer = questdlg(question, 'Save Inventory', ...
                'Save as New File', 'Replace', 'Cancel', 'Save as New File');

            switch answer
                case 'Save as New File'
                    suggestedPath = fullfile(folder, [fileName, '-v2', extension]);
                    [newFileName, newFolder] = uiputfile({'*.mat'}, 'Save Inventory As', suggestedPath);
                    if isequal(newFileName, 0)
                        savePath = '';
                        return
                    end
                    newPath = fullfile(newFolder, newFileName);

                    % uiputfile has asked before replacing a file that exists.
                    inventory.save(newPath, OverwriteVersion1=true)

                    if strcmp(savePath, fovmanager.getpref("DefaultInventoryFile"))
                        fovmanager.setpref(DefaultInventoryFile=newPath)
                        obj.msgBox.displayMessage(sprintf( ...
                            'The default inventory file is now "%s"', newFileName), 3)
                    end
                    savePath = newPath;

                case 'Replace'
                    inventory.save(savePath, OverwriteVersion1=true)

                otherwise
                    savePath = '';
            end
        end

        function loadFovDatabase(obj, loadPath)

            % Todo: Add or replace subjects in list and plot windows, fovs etc.
            if ~isempty(obj.Inventory.Subjects)
                answer = questdlg('This will remove all the existing entries. Do you want to continue?');
                if isempty(answer); answer = 'cancel'; end

                switch lower(answer)
                    case 'yes'
                        obj.resetGui()
                    case {'no', 'cancel'}
                        return
                end
            end

            % Get file to load, from preferences or user input
            preferences = fovmanager.getpref();
            defaultFilePath = char(preferences.DefaultInventoryFile);
            if isempty(obj.currentFile)
                initPath = defaultFilePath;
            else
                initPath = obj.currentFile;
            end

            if nargin < 2 || isempty(loadPath)

                if preferences.UseDefaultInventoryFile
                    loadPath = defaultFilePath;
                else
                    obj.msgBox.displayMessage('Pick a file with a FoV Inventory...')
                    pause(0.7)
                    [filename, folder] = uigetfile({'*.mat'}, '', initPath);
                    loadPath = fullfile(folder, filename);
                    if isempty(filename) || isequal(filename, 0); obj.msgBox.clearMessage();  return; end
                end

            else
                if ~isfile(loadPath)
                    obj.msgBox.displayMessage('File does not exist, removing from list.', 2)
                    obj.updateRecentFilesList(loadPath, 'remove')
                    return
                end
            end

            obj.msgBox.displayMessage('Please wait while loading file...')
            C = onCleanup(@() obj.msgBox.clearMessage);

            obj.Inventory = fovmanager.Inventory.load(loadPath);
            obj.setCurrentFile(loadPath)

            subjects = obj.Inventory.Subjects;

            % Add the subjects to the selection menu.
            for i = 1:numel(subjects)
                obj.subjectDropdownMenu.String{i+1} = obj.getSubjectLabel(subjects(i));
            end

            % Reset the subject selection to default (i.e No Selection)
            obj.changeSelectedSubject(0)

            % Todo: Make method for plotting entry on request. I.e first
            % time a subject is selected...
            for i = 1:numel(subjects)
                subjectId = subjects(i).SubjectId;
                obj.mapObjects(i) = obj.createMapObjectEntry(subjectId);

                obj.changeSelectedSubject(i)

                for window = obj.Inventory.getWindows(subjectId)
                    hWindow = fovmanager.mapobject.CranialWindow(obj, window);
                    obj.addObjectToSubject(hWindow)
                    obj.selectedObject = hWindow;

                    for fov = obj.Inventory.getFovs(window.WindowId)
                        hFov = fovmanager.mapobject.FoV(obj, fov);
                        obj.addFov(hFov)
                    end
                end

                for injection = obj.Inventory.getInjections(subjectId)
                    hInjection = fovmanager.mapobject.InjectionSpot(obj, injection);
                    obj.addObjectToSubject(hInjection)
                end

                for annotation = obj.Inventory.getAnnotations(subjectId)
                    hAnnotation = fovmanager.mapobject.Annotation(obj, annotation);
                    obj.addObjectToSubject(hAnnotation)
                end
            end

            % Set the subject selection to "No Selection" (index 0). Each
            % window was the selected object while its FoVs were added, so
            % clear the selection too.
            obj.changeSelectedSubject(0)
            obj.selectedObject = [];
            obj.isSaved = true;

            uistack(obj.hObjectInformation, 'top')

            obj.updateRecentFilesList(loadPath)
        end

        function updateRecentFilesList(obj, newPath, action)
        %updateRecentFilesList Update list of recent files.

            if nargin < 3; action = 'add'; end

            % The File menu gives each recent file an accelerator key from
            % 1 to 9.
            maxNumRecentFiles = 9;

            recentFiles = cellstr(obj.getAppState("RecentInventoryFiles"));
            recentFiles = recentFiles(~strcmp(recentFiles, newPath));

            if strcmp(action, 'add')
                % Place current file at the beginning of list of recent files
                recentFiles = cat(1, {newPath}, recentFiles(:));
                recentFiles = recentFiles(1:min(end, maxNumRecentFiles));
            end

            obj.setAppState("RecentInventoryFiles", string(recentFiles))

            obj.setSubMenuRecentFiles()
        end

% % % % Method for saving current view of map to file

        function saveCurrentDisplay(obj)

            % Get filepath to folder with gui files
            path = mfilename('fullpath');

            % Create a folder for saving screendumps
            saveDir = fullfile(fileparts(path), 'screendump');
            if ~isfolder(saveDir); mkdir(saveDir); end

            % Set axes units to pixels and get pixel size
            axUnits = obj.hAxes.Units;
            obj.hAxes.Units = 'pixel';
            axPos = obj.hAxes.Position;

            % Define a rectangular box around the axes.
            margll = 15;
            margur = 5;
            rect = [-margll, -margll, axPos(3)+margll+margur, axPos(4)+margll+margur];

            % Set background color temporarily to white.
            defColor = obj.hFigure.Color;
            obj.hFigure.Color = 'w';

            % Get the image
            im = frame2im(getframe(obj.hAxes, rect));

            % Reset axes units and figure color
            obj.hAxes.Units = axUnits;
            obj.hFigure.Color = defColor;

            % Create a filename for the image
            subjectName = obj.subjectDropdownMenu.String{obj.subjectDropdownMenu.Value};
            if strcmp(subjectName, 'No Selection')
                subjectName = 'fov';
            end
            fileName = sprintf('%s_%s_%s.png', ...
                                    char(datetime('now'), 'yyyy_MM_dd_HHmmss'), ...
                                        subjectName, ...
                                           'brainMap' );

            imwrite(im, fullfile(saveDir, fileName), 'PNG')
        end

% % % % Mouse and keyboard callbacks

        function onDataCursorToggled(obj, ~, evtData)
            if evtData.Value
                obj.showGraphicalHandle(obj.hInfoBox)
            else
                obj.hideGraphicalHandle(obj.hInfoBox)
                obj.hHighlightedRegion.Vertices = ones(1,2);
                obj.hHighlightedRegion.Faces = 1;
            end
        end

        function onMouseOver(obj, ~, ~)

            % Todo: Debug, updating of textbox size might be a bit slow.

            pointerCoords = get(obj.hAxes, 'CurrentPoint');

            if obj.isPointerOnAxes(pointerCoords(1, 1:2))

                [~, regionName] = obj.Atlas.getRegionAtPoint(pointerCoords(1, 1:2));

                info = sprintf('x = %.2f, y = %.2f', pointerCoords(1,1), pointerCoords(1,2) );

                % Find the plotted region with a matching tag to highlight.
                hRegion = [];
                if regionName ~= "" && regionName ~= "n/a" && ~isempty(obj.hRegions)
                    hRegion = findobj(obj.hRegions, 'flat', 'Tag', char(regionName));
                end

                if ~isempty(hRegion)

                    vertices = hRegion(1).Shape.Vertices;

                    % Highlight the first boundary loop (holes and separate
                    % hemisphere parts are delimited by NaN rows).
                    firstNan = find(isnan(vertices(:,1)), 1, 'first');
                    if ~isempty(firstNan)
                        vertices = vertices(1:firstNan-1, :);
                    end
                    f = 1:size(vertices, 1);

                    % Update the patch to lay on top of the region which is
                    % currently under the mouse pointer and make it
                    % white and semi-transparent

                    obj.hHighlightedRegion.Vertices = vertices;
                    obj.hHighlightedRegion.Faces = f;

                    obj.hHighlightedRegion.EdgeColor = 'none';
                    obj.hHighlightedRegion.FaceColor = 'w';
                    obj.hHighlightedRegion.FaceAlpha = 0.3;

                    info = sprintf('%s\nRegion: %s', info, regionName);
                else
                    obj.hHighlightedRegion.Vertices = ones(1,2);
                    obj.hHighlightedRegion.Faces = 1;
                end

                obj.updateInfoBox(info)
                obj.showGraphicalHandle(obj.hInfoBox)

            else
                obj.hideGraphicalHandle(obj.hInfoBox)
            end

            drawnow limitrate
        end

        function tf = isPointerOnAxes(obj, coords)

            tf = false;
            xLim = obj.hAxes.XLim; yLim = obj.hAxes.YLim;

            if coords(1) > xLim(1) && coords(1) < xLim(2)
                if coords(2) > yLim(1) && coords(2) < yLim(2)
                    tf = true;
                end
            end
        end

        function mousePressAxes(obj, ~, ~)

            if ~isempty(obj.pointerManager.CurrentPointerTool)
                return
            end

            if ~isempty(obj.selectedObject)
                obj.unselectObject()

                obj.hSlider.Visible = 'off';
                obj.hSlider.Callback = [];
            end
        end

        function keyPress(obj, ~, event)

            wasCaptured = obj.pointerManager.onKeyPress([], event);

            switch event.Key

                case 's'
                    if isempty(event.Modifier)
                        obj.saveCurrentDisplay()
                    end

                case 'h'
                    if any(contains(event.Modifier, {'shift'}))
                        obj.showHelp()
                    end

                case 'p'
                    if any(contains(event.Modifier, {'command', 'control'}))
                        obj.editSettings()
                    end

                case {'uparrow', 'downarrow'}
                    if any(contains(event.Modifier, {'alt'}))
                        if strcmp(event.Key, 'uparrow')
                            obj.changeSelectedSubject('prev')
                        else
                            obj.changeSelectedSubject('next')
                        end
                    end

                case 'w'
                    if any(contains(event.Modifier, {'shift'}))
                        obj.resetZoom()
                    end
            end
        end

        function keyPressObject(obj, ~, event)

            wasCaptured = obj.pointerManager.onKeyPress([], event);

            tmpH = obj.selectedObject;
            if isempty(obj.selectedObject); return; end

            switch event.Key
                case 'h'
                    try
                        tmpH.fliplr();
                        obj.isSaved = false;
                    catch ME
                        obj.msgBox.displayMessage(ME.message, 3)
                    end

                case 'v'
                    try
                        tmpH.flipud();
                        obj.isSaved = false;
                    catch ME
                        obj.msgBox.displayMessage(ME.message, 3)
                    end

                case 'r'
                    theta = 90; % Cw rotation

                    if contains({'control'}, event.Modifier)
                        theta = theta/90;
                    end

                    if contains({'shift'}, event.Modifier)
                        theta = -1*theta;
                    end

                    tmpH.rotate(theta)

                    obj.isSaved = false;

                case {'uparrow', 'downarrow', 'leftarrow', 'rightarrow'}  % Move object...

                    switch event.Key

                       case 'uparrow'
                            shift = [0, 0.01];
                       case 'downarrow'
                            shift = [0, -0.01];
                       case 'leftarrow'
                            shift = [-0.01, 0];
                       case 'rightarrow'
                            shift = [0.01, 0];
                    end

                    if contains({'shift'}, event.Modifier)
                        shift = shift*10;
                    end

                    obj.selectedObject.move(shift);
                    obj.showMapCoordinates('centerPoint')
                    obj.updateMapCoordinates([], [])
                    obj.textCoords.Visible = 'on';
                    pause(0.5)
                    obj.hideMapCoordinates('centerPoint')
                    obj.isSaved = false;

                case 's'
                    if isempty(event.Modifier)
                        obj.saveCurrentDisplay()
                    end

                case 'return'
                    if isa(tmpH, 'fovmanager.mapobject.FoV') && ~isempty(obj.resizeRectHandle)
                        obj.finishResizeFov()
                    end

                case 'backspace'
                    if fovmanager.getpref("AskBeforeDelete")
                        obj.selectedObject.requestdelete()
                    else
                        obj.selectedObject.remove()
                    end

                case 'w'
                    if any(contains(event.Modifier, {'shift'}))
                        obj.resetZoom()
                    end
            end
        end

% % % % Methods for requesting user input

        function pos = selectMapPosition(obj)
            % Interactive selection of position in map (x, y)

            pos = [];

            obj.showMapCoordinates('mousePoint')

            hImpoint = impoint(obj.hAxes);
            if ~isempty(hImpoint)
                pos = getPosition(hImpoint);
                delete(hImpoint)
            end

            pos = round(pos, 1);

            obj.hideMapCoordinates('mousePoint')
        end

        function sessionIDs = requestSessionIds(obj)

            answer = inputdlg('Enter one or more session IDs, separated by commas or spaces');
            if isempty(answer)
                sessionIDs = {};
                return
            end
            sessionIDs = fovmanager.utility.parseSessionIds(answer{1});

            setup = fovmanager.setup.Configuration.current();
            isValid = cellfun(@(sid) setup.isValidSessionId(sid), sessionIDs);

            if any(~isValid)
                msg = sprintf( ['%d/%d of the sessionIDs were not \n',...
                        'valid and will be ignored'], sum(~isValid), numel(isValid));
                obj.msgBox.displayMessage(msg, 2)
            end

            sessionIDs = sessionIDs(isValid);
        end

        function [subjectId, label] = requestSubjectInfo(obj, token)
        %requestSubjectInfo Ask for the ID and label of a subject
        %
        %   token is 'Subject ID', 'Label' or 'Subject ID + Label', and
        %   says what is asked for. An output that is not asked for, or
        %   that is not valid, is ''.

            % todo: take current values as input and add as default values
            % in inputdlg.

            subjectId = '';
            label = '';

            % Use input dlg to get info from user
            switch token
                case 'Subject ID'
                    answer = inputdlg('Enter subject ID');
                    if isempty(answer); return; end
                    subjectId = answer{1};
                case 'Label'
                    answer = inputdlg('Enter label, for example of the head bar');
                    if isempty(answer); return; end
                    label = answer{1};
                case 'Subject ID + Label'
                    answer = inputdlg({'Enter subject ID', 'Enter label, for example of the head bar (optional)'});
                    if isempty(answer); return; end
                    subjectId = answer{1};
                    label = answer{2};
            end

            % Accept only IDs that follow the setup's convention.
            if ~isempty(subjectId)
                setup = fovmanager.setup.Configuration.current();
                if ~setup.isValidSubjectId(subjectId)
                    msg = sprintf('Error: Subject ID "%s" does not match \nthe pattern %s of the setup "%s"', ...
                        subjectId, setup.SubjectIdPattern, setup.Name);
                    obj.msgBox.displayMessage(msg, 2)
                    subjectId = '';
                    return
                end

                % Inventory records refer to their subject by its ID, so the
                % ID must be unique.
                if ~isempty(obj.Inventory.getSubject(subjectId))
                    obj.msgBox.displayMessage(sprintf('Error: Subject ID "%s" is already in use', subjectId), 2)
                    subjectId = '';
                    return
                end
            end
        end

% % % % Database / FOV List methods

        function addSubject(obj, ~, ~)

            [subjectId, label] = obj.requestSubjectInfo('Subject ID + Label');

            if isempty(subjectId); return; end

            % Add the subject to the inventory
            subject = obj.Inventory.add(fovmanager.model.Subject(subjectId, Label=label));
            obj.mapObjects(end+1) = obj.createMapObjectEntry(subject.SubjectId);
            obj.isSaved = false;

            obj.subjectDropdownMenu.String{end+1} = obj.getSubjectLabel(subject);

            % Select the newly created subject. The dropdown menu list
            % has n+1 entries so subtract 1.
            newSubjectIndex = numel(obj.subjectDropdownMenu.String) - 1;
            obj.changeSelectedSubject(newSubjectIndex)
        end

        function menuLabel = getSubjectLabel(~, subject)
        %getSubjectLabel The text of a subject in the selection menu: its ID and label
            menuLabel = char(subject.SubjectId);

            if subject.Label ~= ""
                menuLabel = sprintf('%s (%s)', menuLabel, subject.Label);
            end
        end

        function entry = createMapObjectEntry(~, subjectId)
        %createMapObjectEntry An element of mapObjects for a subject without map objects
            entry = struct('SubjectId', subjectId, ...
                'Windows', fovmanager.mapobject.CranialWindow.empty, ...
                'Injections', fovmanager.mapobject.InjectionSpot.empty, ...
                'Annotations', fovmanager.mapobject.Annotation.empty);
        end

        function subject = getSelectedSubject(obj)
        %getSelectedSubject The subject record selected in the menu, or empty
            subject = fovmanager.model.Subject.empty;
            subjectIndex = obj.getCurrentSubjectSelection();
            if ~isempty(subjectIndex) && subjectIndex > 0
                subject = obj.Inventory.getSubject(obj.mapObjects(subjectIndex).SubjectId);
            end
        end

        function editSubject(obj, src, ~)

            subjectIndex = obj.getCurrentSubjectSelection();
            if subjectIndex == 0
                obj.msgBox.displayMessage('Hint: No subject is selected', 1)
                return
            end

            subject = obj.getSelectedSubject();

            switch src.Text
                case 'Edit Subject ID'
                    [newSubjectId, ~] = obj.requestSubjectInfo('Subject ID');
                    if isempty(newSubjectId); return; end
                    obj.Inventory.renameSubject(subject.SubjectId, newSubjectId);
                    obj.mapObjects(subjectIndex).SubjectId = subject.SubjectId;

                case 'Edit Label'
                    [~, label] = obj.requestSubjectInfo('Label');
                    if isempty(label); return; end
                    subject.Label = label;
            end
            obj.isSaved = false;

            % Note: +1 because dropdown menu items is length numSubjects + 1
            obj.subjectDropdownMenu.String{ subjectIndex+1 } = obj.getSubjectLabel(subject);
        end

        function deleteSubject(obj, ~, ~)
            subjectIndex = obj.getCurrentSubjectSelection();
            if subjectIndex == 0
                obj.msgBox.displayMessage('Hint: No subject is selected', 1)
                return
            end

            answer = questdlg('Are you sure? There is no way back...');
            switch answer
                case 'Yes'
                    obj.deleteMapObjects(subjectIndex)
                    obj.Inventory.remove(obj.getSelectedSubject())
                    obj.mapObjects(subjectIndex) = [];
                    obj.isSaved = false;
                    obj.subjectDropdownMenu.String(subjectIndex+1) = [];
                    obj.changeSelectedSubject(0) % Reset selection
            end
        end

        function addObjectToSubject(obj, objectOrType)

            subjectIndex = obj.getCurrentSubjectSelection();

            if subjectIndex == 0
                obj.msgBox.displayMessage('Hint: No subject is selected', 1)
                return
            end

            if isa(objectOrType, 'char')
                switch objectOrType
                    case 'window'
                        hObject = createWindow(obj);
                    case 'injection'
                        hObject = createInjectionSpots(obj);
                    case 'annotation'
                        hObject = createAnnotation(obj);
                end
            elseif isa(objectOrType, 'fovmanager.mapobject.BaseObject')
                hObject = objectOrType;
            else
                error('Unknown input')
            end

            if isempty(hObject); return; end

            switch class(hObject)
                case 'fovmanager.mapobject.CranialWindow'
                    dbField = 'Windows';
                case 'fovmanager.mapobject.InjectionSpot'
                    dbField = 'Injections';
                case 'fovmanager.mapobject.Annotation'
                    dbField = 'Annotations';
            end

            % Add callbacks on selection of the window in the gui
            % Should add newWindow as input here.. Then I can avoid putting
            % the windowHandle in the UserData of the plotHandle.
            for i = 1:numel(hObject)
                obj.mapObjects(subjectIndex).(dbField)(end+1) = hObject(i);
                hObject(i).guiHandle.ButtonDownFcn = {@obj.selectObject, hObject(i)};

                if isa(hObject(i), 'fovmanager.mapobject.CranialWindow') && ...
                        fovmanager.getpref("ShowGrayscaleImages")
                    hObject(i).setGrayscaleImage(true)
                end

                clearFun = @(src,evt) cleanDatabase(obj, class(hObject(i)));
                addlistener(hObject(i), 'ObjectBeingDestroyed', clearFun );
            end

            obj.isSaved = false;

            uistack(obj.textCoords, 'top') % NB: Can this be done easier?
        end

        function newWindow = createWindow(obj)

            newWindow = [];

            % Check that a subject is selected
            subjectIndex = obj.getCurrentSubjectSelection;
            if isempty(subjectIndex) || subjectIndex == 0; errordlg('No subject is selected'); return; end

            % Request window shape and position from user
            windowShape = fovmanager.mapobject.CranialWindow.requestShape();
            if isempty(windowShape); return; end

            pos = obj.selectMapPosition();
            if isempty(pos); return; end

            % Create a new window handle object
            record = obj.Inventory.add(fovmanager.model.CranialWindow( ...
                obj.getSelectedSubject().SubjectId, Shape=windowShape, Center=pos, ...
                Outline=fovmanager.mapobject.CranialWindow.getDefaultOutline(windowShape, pos)));
            newWindow = fovmanager.mapobject.CranialWindow(obj, record);
        end

        function newInjections = createInjectionSpots(obj)

            newInjections = [];
            answers = fovmanager.mapobject.InjectionSpot.requestVirusInfo();

            if isempty(answers); return; end

            nInjections = str2double(answers{1});
            virusName = answers{2};
            volume = str2double(answers{3});
            depth = str2double(answers{4});
            spread = str2double(answers{5});

            % The depth and spread are optional, and the spread is
            % estimated from the volume when it is not given.
            isGiven = reshape(~cellfun(@isempty, strtrim(answers(4:5))), 1, []);
            if isnan(nInjections) || isnan(volume) || any(isnan([depth, spread]) & isGiven)
                obj.msgBox.displayMessage(['Error: The number of injections, the volume, ', ...
                    'and a depth or spread that is given, must be numbers'], 3)
                return
            end
            if isnan(spread)
                spread = fovmanager.mapobject.InjectionSpot.estimateSpread(volume);
            end

            newInjections = fovmanager.mapobject.InjectionSpot.empty;
            subjectId = obj.getSelectedSubject().SubjectId;

            for i = 1:nInjections
                pos = obj.selectMapPosition();
                if isempty(pos); return; end

                % Create a new injection handle object
                record = obj.Inventory.add(fovmanager.model.InjectionSite(subjectId, ...
                    Substance=virusName, Center=pos, VolumeNl=volume, DepthUm=depth, SpreadUm=spread));
                newInjections(end+1) = fovmanager.mapobject.InjectionSpot(obj, record); %#ok<AGROW>
                uistack(obj.textCoords, 'top')
            end
        end

        function newAnnotation = createAnnotation(obj)
            newAnnotation = [];

            S = fovmanager.mapobject.Annotation.interactiveDialog();
            if isempty(S)
                return
            end

            pos = obj.selectMapPosition();
            if isempty(pos); return; end

            % The radius of the dialog is in micrometers.
            record = obj.Inventory.add(fovmanager.model.Annotation( ...
                obj.getSelectedSubject().SubjectId, Name=S.name, Shape=S.shape, ...
                Color=S.color, Center=pos, ...
                Outline=fovmanager.mapobject.Annotation.createOutline(S.shape, pos, S.radius / 1000)));

            newAnnotation = fovmanager.mapobject.Annotation(obj, record);
        end

        function addInjections(obj, hInjection)

            subjectIndex = obj.getCurrentSubjectSelection();
            if subjectIndex == 0
                obj.msgBox.displayMessage('Hint: No subject is selected', 1)
                return
            end

            if nargin < 2
                hInjection = createInjectionSpots(obj);
                if isempty(hInjection); return; end
            end

            % Add to database
            subjectIndex = obj.getCurrentSubjectSelection();
            obj.mapObjects(subjectIndex).Injections(end+1:end+numel(hInjection)) = hInjection;

            % Add callbacks on selection of the window in the gui
            % Should add newWindow as input here.. Then I can avoid putting
            % the windowHandle in the UserData of the plotHandle.
            for i = 1:numel(hInjection)
                hInjection(i).guiHandle.ButtonDownFcn = {@obj.selectObject, hInjection(i)};
                addlistener(hInjection(i), 'ObjectBeingDestroyed', @(src,evt) cleanDatabase(obj, 'injection'));
            end

            obj.isSaved = false;

            % NB: Can this be done easier?
            uistack(obj.textCoords, 'top')
        end

        function newFoV = createFov(obj)

            newFoV = [];

            % Request window shape and position from user
            fovSize = fovmanager.mapobject.FoV.getSize();
            if isempty(fovSize); return; end
            fovCenter = obj.selectMapPosition();
            if isempty(fovCenter); return; end

            % Create a new window handle object. The size is in um.
            newFoV = obj.createFovObject(fovCenter, fovSize/1000);

            % Ask for the imaging depth, which gives the structure at that
            % depth for atlases with a depth volume. Without an answer the
            % FoV has no depth, which can be set later from its menu.
            newFoV.setDepth()

            % NB: Can this be done easier?
            uistack(obj.textCoords, 'top')
        end

        function newFoV = createFovFromSession(obj, sessionID)
            % Todo: Combine this with create Fov

            newFoV = [];

            if nargin < 2
                sessionID = obj.requestSessionIds();
                if isempty(sessionID); return; end
                sessionID = sessionID{1};
            end

            obj.msgBox.displayMessage('Loading data for session')
            data = fovmanager.fileio.getdata(sessionID, ...
                {'fovImage', 'roiArray', 'fovDepth', 'fovSize'});
            obj.msgBox.clearMessage()

            fovCenter = obj.selectMapPosition();
            if isempty(fovCenter); return; end

            % Create a new window handle object
            newFoV = obj.createFovObject(fovCenter, data.fovSize);
            if isempty(newFoV); return; end

            sessionObject = struct;
            sessionObject.sessionID = sessionID;
            sessionObject.depth = data.fovDepth;
            sessionObject.nRois = numel(data.roiArray);
            sessionObject.fovImage = data.fovImage;

            newFoV.addSessionObject(sessionObject)
            newFoV.changeSession(sessionID)

            obj.addFov(newFoV)
        end

        function newFoV = createFovObject(obj, fovCenter, fovSize)
        %createFovObject Add a FoV to the selected window, and return its map object
        %
        %   newFoV = createFovObject(obj, fovCenter, fovSize) adds a square
        %   FoV of fovSize, [width, height] or one value for both, in mm,
        %   centered on fovCenter. It returns [] if no window is selected.

            newFoV = [];
            if ~isa(obj.selectedObject, 'fovmanager.mapobject.CranialWindow')
                obj.msgBox.displayMessage('Please select a window to add the FOV to', 2)
                return
            end

            if isscalar(fovSize)
                fovSize = repmat(fovSize, 1, 2);
            end

            % Outline vertices, starting upper left and ccw (x, y).
            outline = [ [-1;-1;1;1] * fovSize(1)/2,  ...
                        [1;-1;-1;1] * fovSize(2)/2 ] + fovCenter;

            record = obj.Inventory.add(fovmanager.model.FieldOfView( ...
                obj.selectedObject.Record.WindowId, Shape="square", Center=fovCenter, ...
                Outline=outline, Orientation=obj.getFovOrientation()));
            newFoV = fovmanager.mapobject.FoV(obj, record);
        end

        function addFov(obj, hFov)

            % Add to current window.
            if isempty(obj.selectedObject) || ~isa(obj.selectedObject, 'fovmanager.mapobject.CranialWindow')
                msgStr = 'Please select a window to add the FOV to';
                obj.msgBox.displayMessage(msgStr, 2)
                return
            end

            if nargin < 2
                hFov = createFov(obj);
                if isempty(hFov); return; end
            end

            currentWindow = obj.selectedObject;

            hFov.guiHandle.Parent = currentWindow.guiHandle;
            hFov.guiHandle.ButtonDownFcn = {@obj.selectObject, hFov};

            if isempty(currentWindow.fovArray)
                hTmp = findobj(currentWindow.guiHandle.UIContextMenu, 'Text', 'Hide Fovs In Window');
                if ~isempty(hTmp)
                    hTmp.Enable = 'on';
                end
            end
            currentWindow.fovArray(end+1) = hFov;

            addlistener(hFov, 'ObjectBeingDestroyed', @(src,evt) cleanDatabase(obj, 'fov'));
            obj.isSaved = false;
        end

        function sessionObjects = createSessionObjects(obj, sessionIDs)
            %The idea of having this as a separate method is that some time
            %I want to replace it with the real session object...

            sessionObjects = struct.empty;

            % Add sessionID, fovImage, roiArray and depth to session struct
            for i = 1:numel(sessionIDs)

                sessionObjects(end+1).sessionID = sessionIDs{i};
                try
                    data = fovmanager.fileio.getdata(sessionIDs{i}, {'roiArray', 'fovDepth', 'fovImage'});
                    sessionObjects(end).nRois = numel(data.roiArray);
                    sessionObjects(end).depth = data.fovDepth;
                    sessionObjects(end).fovImage = data.fovImage;
                catch
                    sessionObjects(end).nRois = [];
                    sessionObjects(end).depth = [];
                    sessionObjects(end).fovImage = obj.selectedObject.image;
                end
            end
        end

        function addSession(obj, sessionIDs)
            % Todo: Do I need the same method in the FoV Class?

            if nargin < 2
                sessionIDs = obj.requestSessionIds();
            end

            if isempty(sessionIDs); return; end

            % Add to current Fov.
            currentFov = obj.selectedObject;
            assert(isa(currentFov, 'fovmanager.mapobject.FoV'), 'Cannot add sessions to the selected object, because it is not a FoV')

            % Ignore sessions that are already part of the FoV
            ignore = currentFov.containsSession(sessionIDs);
            sessionIDs = sessionIDs(~ignore);
            if isempty(sessionIDs)
                obj.msgBox.displayMessage('The FoV already has every session entered', 2)
                return
            end

            obj.msgBox.displayMessage('Loading data for session(s)')
            sessionObjects = obj.createSessionObjects(sessionIDs);
            obj.msgBox.clearMessage()

            currentFov.addSessionObject(sessionObjects)
            currentFov.changeSession(sessionIDs{end})
        end

        function removeSession(obj, sessionIDs)

            % Sessions are removed from the selected FoV.
            currentFov = obj.selectedObject;
            assert(isa(currentFov, 'fovmanager.mapobject.FoV'), ...
                'Cannot remove sessions from the selected object, because it is not a FoV')

            % Request sessionIDs from user if no sessionID is provided.
            if nargin < 2
                currentSessionIDs = {currentFov.listOfSessions.sessionID};

                [IND, ~] = listdlg('ListString', currentSessionIDs, ...
                                    'SelectionMode', 'multi', ...
                                    'ListSize', [250, 200], ...
                                    'Name', 'Select Sessions');

                if isempty(IND); return; end
                sessionIDs = currentSessionIDs(IND);
            end

            currentFov.removeSession(sessionIDs)
        end

        function cleanDatabase(obj, objectClass)
            % Remove elements from database when they are deleted from gui.

            % Assuming the deleted object is always the selected one.
            % NB! This could change in the future
            if ~isvalid(obj); return; end

            if ~isempty(obj.selectedObject) && ~isvalid(obj.selectedObject)
                obj.selectedObject = [];
            end

            subjectIndex = obj.getCurrentSubjectSelection();
            if subjectIndex == 0; return; end

            switch objectClass
                case {'window', 'fovmanager.mapobject.CranialWindow'}
                    isDeletedWindow = ~isvalid(obj.mapObjects(subjectIndex).Windows);
                    obj.mapObjects(subjectIndex).Windows(isDeletedWindow) = [];
                case {'fov', 'fovmanager.mapobject.FoV'}
                    for i = 1:numel(obj.mapObjects(subjectIndex).Windows)
                        isDeletedFov = ~isvalid(obj.mapObjects(subjectIndex).Windows(i).fovArray);
                        if any(isDeletedFov)
                            obj.mapObjects(subjectIndex).Windows(i).fovArray(isDeletedFov) = [];
                        end
                    end
                case {'injection', 'fovmanager.mapobject.InjectionSpot'}
                    isDeletedInjection = ~isvalid(obj.mapObjects(subjectIndex).Injections);
                    obj.mapObjects(subjectIndex).Injections(isDeletedInjection) = [];
                case {'annotation', 'fovmanager.mapobject.Annotation'}
                    isDeletedAnnot = ~isvalid(obj.mapObjects(subjectIndex).Annotations);
                    obj.mapObjects(subjectIndex).Annotations(isDeletedAnnot) = [];
            end

            obj.isSaved = false;
        end

        function clearDatabase(obj)

            for i = 1:numel(obj.mapObjects)
                obj.deleteMapObjects(i)
            end

            obj.mapObjects(:) = [];
            obj.Inventory = fovmanager.Inventory();
        end

        function resetGui(obj)
        %resetGui Reset app by clearing database, subject list and plot handles

            obj.clearDatabase()
            obj.changeSelectedSubject(0) % Reset subject selection
            obj.subjectDropdownMenu.String(2:end) = [];
            delete(obj.tempFovHandles); obj.tempFovHandles = [];

            if ~isempty(obj.resizeRectHandle)
                finishResizeFov(obj)
            end
        end

% % % % Display coordinates of map position

        function showMapCoordinates(obj, pointToDisplay)
            obj.textCoords.Visible = 'on';
            obj.mapCoordinatesMode = pointToDisplay;

            % WindowMouseMotionListener holds a single listener. While an
            % object is being dragged it holds startDrag's moveObject
            % listener, and moveObject updates the coordinates itself, so a
            % listener is only needed when the property is empty.
            if isempty(obj.WindowMouseMotionListener)
                el = listener(obj.hFigure, 'WindowMouseMotion', @obj.updateMapCoordinates);
                obj.WindowMouseMotionListener = el(1);
            end

            if strcmp(pointToDisplay, 'centerPoint')
                h = findobj(obj.selectedObject.guiHandle, 'Tag', 'CenterPoint', '-depth', 1);
                h.Visible = 'on';
            end
        end

        function hideMapCoordinates(obj, point)
            obj.textCoords.Visible = 'off';
            obj.mapCoordinatesMode = 'none';

            if ~isempty(obj.WindowMouseMotionListener)
                delete(obj.WindowMouseMotionListener)
                obj.WindowMouseMotionListener = [];
            end

            if strcmp(point, 'centerPoint')
                h = findobj(obj.selectedObject.guiHandle, 'Tag', 'CenterPoint', '-depth', 1);
                h.Visible = 'off';
            end
        end

        function updateMapCoordinates(obj, ~, ~)

            mousePoint = obj.hAxes.CurrentPoint(1, 1:2);
            x = round(mousePoint(1), 2);
            y = round(mousePoint(2), 2);

            xLim = obj.hAxes.XLim; yLim = obj.hAxes.YLim;
            axLim = [xLim(1), yLim(1), xLim(2), yLim(2)];

            % Check if mousepoint is within axes limits.
            if ~any(any(diff([axLim(1:2); [x, y]; axLim(3:4)]) < 0))

                switch obj.mapCoordinatesMode
                    case 'mousePoint'
                        obj.textCoords.Position(1:2) = [x,y] + [0.2, 0.2];
                        obj.textCoords.String = sprintf('x=%.1f, y=%.1f', x, y);

                    case 'centerPoint' % Plot coordinates of center point of object.
                        x = obj.selectedObject.center(1);
                        y = obj.selectedObject.center(2);
                        obj.textCoords.Position(1:2) = [x, y] + [0.3, 0.3];
                        obj.textCoords.String = sprintf('x=%.2f, y=%.2f', x, y);
                end

            else
                obj.textCoords.Visible = 'off';
            end
        end

% % % % Callbacks for interaction with objects (fov and window)

        function selectObject(obj, src, event, object)

            % adaptstion to easily use pointertools without major
            % modifications
            if ~isempty(obj.pointerManager.CurrentPointerTool)
                obj.pointerManager.CurrentPointerTool.onButtonDown(src, event)
                return
            end

            % Zoom in or out of object on doubleclick.
            if strcmp(obj.hFigure.SelectionType, 'open') && event.Button == 1
                obj.zoomOnDoubleClick(src, object)
                return
            end

            % Unselect old handle
            if ~isequal(obj.selectedObject, object)
                if ~isempty(obj.selectedObject)
                    obj.unselectObject()
                end
            end

            % Make Outline White
            hTmp = findobj(src, '-regexp', 'Tag', 'Outline', '-depth', 1);

            if isa(hTmp, 'matlab.graphics.chart.primitive.Line')
                hTmp.Color = obj.PLOTCOLORS.EdgeColorSelected;
            else
                hTmp.EdgeColor = obj.PLOTCOLORS.EdgeColorSelected;
            end

            if isa(object, 'fovmanager.mapobject.BaseObject') && ~isa(object, 'fovmanager.mapobject.CranialWindow')
                object.showInfo()
            end

            obj.selectedObject = object;

            obj.startDrag(src, event, object)

            if isa(object, 'fovmanager.mapobject.BaseObject')
                obj.hFigure.WindowKeyPressFcn = @obj.keyPressObject;
            end

            % Add object to transparency slider callback
            if isa(object, 'fovmanager.mapobject.CranialWindow') || isa(object, 'fovmanager.mapobject.FoV') || isa(object, 'fovmanager.mapobject.Annotation')
                obj.hSlider.Callback = @object.setImageAlpha;
            end
        end

        function unselectObject(obj)

            if isa(obj.selectedObject, 'fovmanager.mapobject.BaseObject') && ~isa(obj.selectedObject, 'fovmanager.mapobject.CranialWindow')
                obj.selectedObject.hideInfo()
            end

            hTmp = findobj(obj.selectedObject.guiHandle, '-regexp', 'Tag', 'Outline', '-depth', 1);
            if isa(hTmp, 'matlab.graphics.chart.primitive.Line')
                hTmp.Color = 'none';
            else
                hTmp.EdgeColor = obj.PLOTCOLORS.EdgeColor;
                hTmp.EdgeColor = obj.selectedObject.boundaryColor;
            end

            obj.selectedObject=[];
            obj.hFigure.WindowKeyPressFcn = @obj.keyPress;

            obj.hSlider.Value = 0.5;
        end

        function startDrag(obj, ~, event, object)

            % NB: Call this before assigning moveObject callback. Update
            % coordinates callback is activated in the moveObject
            % function..

            el(1) = listener(obj.hFigure, 'WindowMouseMotion', @(src, event) obj.moveObject(object));
            el(2) = listener(obj.hFigure, 'WindowMouseRelease', @(src, event) obj.stopDrag);
            obj.WindowMouseMotionListener = el(1);
            obj.WindowMouseReleaseListener = el(2);

            x = event.IntersectionPoint(1);
            y = event.IntersectionPoint(2);
            obj.prevMousePointAx = [x, y];
        end

        function moveObject(obj, h)
        %moveObject Execute when mouse is dragging a selected object

            % Update center coords
            if strcmp(obj.textCoords.Visible, 'off')
                obj.showMapCoordinates('centerPoint')
            end

            obj.updateMapCoordinates()

            obj.isSaved = false;

            newMousePointAx = obj.hAxes.CurrentPoint(1, 1:2);
            shift = newMousePointAx - obj.prevMousePointAx;

            % Selected object. Force move if shift-click
            h.move(shift, strcmp(obj.hFigure.SelectionType, 'extend'));

            obj.prevMousePointAx = newMousePointAx;
        end

        function stopDrag(obj)
        %stopDrag Execute when mouse is released from a selected object

            delete(obj.WindowMouseMotionListener)
            delete(obj.WindowMouseReleaseListener)
            obj.WindowMouseMotionListener = [];
            obj.WindowMouseReleaseListener = [];

            obj.hideMapCoordinates('centerPoint')
        end

        function startResizeFov(obj, ~, ~)

            if ~isempty(obj.resizeRectHandle)
                msg = sprintf('You have to finish the \n current resize operation.');
                obj.msgBox.displayMessage(msg, 3)
                return
            end

            thisFov = obj.selectedObject;
            assert(isa(thisFov, 'fovmanager.mapobject.FoV') || isa(thisFov, 'fovmanager.mapobject.Annotation'), 'Object to resize is not a FoV. Something has gone wrong.')

            % Create an imrect object

            % Find coordinates from the plotted outline, since this can
            % vary from the actual coordinates. Why the fuck...
            h = findobj(thisFov.guiHandle, '-regexp', 'Tag', 'Outline');
            xCoords = h.XData; yCoords = h.YData;
            objPosition = [min(xCoords), min(yCoords), uim.utility.range(xCoords), uim.utility.range(yCoords)];

            obj.resizeRectHandle = imrect(obj.hAxes, objPosition);
            obj.resizeRectHandle.addNewPositionCallback(@(pos) thisFov.resize(pos));

            % Edit the context menu of the rectangle. TODO: Add customs..
            hComp = findobj(obj.resizeRectHandle, 'Type', 'line', '-or', 'Type', 'patch');
            hCMenu = hComp(1).UIContextMenu;

            delete(hCMenu.Children([1,3,4])) % Delete items from the menu, but keep the option to fix aspect ratio.

            mitem = uimenu(hCMenu,'Label', 'Finish');
            mitem.Callback = {@(src, event) obj.finishResizeFov};
        end

        function finishResizeFov(obj)
            delete(obj.resizeRectHandle);
            obj.resizeRectHandle = [];
        end

        function zoomOnDoubleClick(obj, plotHandle, object)

                % Find the objects outline.
                hTmp = findobj(plotHandle, 'Type', 'Patch', '-depth', 1);

                % Simple version...

                % Get axes limits
                xLim = obj.hAxes.XLim;
                yLim = obj.hAxes.YLim;

                % Calculate aspect ratio of axes and object
                arAxes = uim.utility.range(xLim) / uim.utility.range(yLim);
                arObject = uim.utility.range(hTmp.XData) / uim.utility.range(hTmp.YData);

                % Get center of object
                centerX = min(hTmp.XData) + uim.utility.range(hTmp.XData)/2;
                centerY = min(hTmp.YData) + uim.utility.range(hTmp.YData)/2;

                % Zoom Factor. @ 1, the object will occupy the whole zoomed
                % in view. @ 2, the object will occupy the half of the
                % zoomed in view.
                zF = 1.1; zF = zF/2;

                objectZoomXLim = centerX + [-zF, zF] .* uim.utility.range(hTmp.XData);
                objectZoomYLim = centerY + [-zF, zF] .* uim.utility.range(hTmp.YData);

                % Reset instead of zooming when the object's zoom box
                % extends beyond the y limits of the selected atlas' map.
                mapLimits = obj.Atlas.getAxisLimits();
                mapYLim = mapLimits(3:4);
                if objectZoomYLim(1) < mapYLim(1) || objectZoomYLim(2) > mapYLim(2)
                    obj.resetZoom()
                    return
                end

                if arAxes < arObject % Width of x-axis is limiting factor
                    if isequal(xLim, objectZoomXLim) % zoom out
                        if isa(object, 'fovmanager.mapobject.CranialWindow') || ...
                                isa(object, 'fovmanager.mapobject.InjectionSpot') || ...
                                    isa(object, 'fovmanager.mapobject.Annotation') % Show whole map
                            obj.resetZoom()

                        elseif isa(object, 'fovmanager.mapobject.FoV') % Show window
                            % Find parent plot handle
                            pTmp = findobj(plotHandle.Parent, 'Type', 'Patch', '-depth', 1);
                            if ~isempty(pTmp)
                                obj.zoomOnDoubleClick(pTmp, fovmanager.mapobject.CranialWindow.empty)
                            else
                                obj.resetZoom()
                            end
                        end
                    else % zoom in

                        obj.hAxes.XLim = objectZoomXLim; % [min(hTmp.XData), max(hTmp.XData)].*1.5;
                        newYrange = uim.utility.range(objectZoomXLim)./arAxes;
                        obj.hAxes.YLim = centerY + [-0.5, 0.5] .* newYrange;
                        obj.hAxes.Layer = 'top';
                    end

                else % Width of y-axis is limiting factor
                    if isequal(yLim, objectZoomYLim) % zoom out
                        if isa(object, 'fovmanager.mapobject.CranialWindow') || isa(object, 'fovmanager.mapobject.InjectionSpot') % Show whole map
                            obj.resetZoom()
                        elseif isa(object, 'fovmanager.mapobject.FoV') % Show window
                            % Find parent plot handle
                            pTmp = findobj(plotHandle.Parent, 'Type', 'Patch', '-depth', 1);
                            obj.zoomOnDoubleClick(pTmp, fovmanager.mapobject.CranialWindow.empty)
                        end
                    else % zoom in
                        obj.hAxes.YLim = objectZoomYLim;
                        newXrange = uim.utility.range(objectZoomYLim).*arAxes;
                        obj.hAxes.XLim = centerX + [-0.5, 0.5] .* newXrange;
                        obj.hAxes.Layer = 'top';
                    end
                end
                drawnow
        end

        function resetZoom(obj, ~, ~)

            limits = obj.Atlas.getAxisLimits();
            obj.hAxes.XLim = limits(1:2);
            obj.hAxes.YLim = limits(3:4);
        end

% % % % Callback Methods

        function onSubjectSelectionChanged(obj, src, ~)
        %onSubjectSelectionChanged Callback on listbox/popupmenu selection
            % NB! To make life easy, I added an element to the top of the
            % list called None. The actual subject index is therefore the
            % listbox value - 1.

            newSubjectIndex = src.Value-1;
            obj.changeSelectedSubject(newSubjectIndex)
        end

        function subjectIndex = getCurrentSubjectSelection(obj)
        %getCurrentSubjectSelection Get current subject selection
        %
        %   Note: This method corrects for the fact that the subject
        %   selection control contains one more entry then the number of
        %   subjects (i.e the No Selection option)
            if isvalid(obj.subjectDropdownMenu)
                subjectIndex = obj.subjectDropdownMenu.Value-1;
            else
                subjectIndex = [];
            end
        end

        function setCurrentSubjectSelection(obj, subjectIndex)
            % Make sure value of dropdown selection menu is updated.
            if subjectIndex ~= obj.subjectDropdownMenu.Value + 1
                obj.subjectDropdownMenu.Value = subjectIndex + 1;
            end
        end

        function changeSelectedSubject(obj, subjectIndex)

            % Hide windows for other subjects and show window for this subject

            % Todo: Generalize, so that I can add more fovmanager.mapobject.BaseObjects and have
            % this code take care of that automatically. i.e loop over
            % fields in mapObjects....

            % If no number is supplied, just run a refresh on the current
            % selection.
            if nargin < 2
                subjectIndex = obj.getCurrentSubjectSelection();
            end

            if isa(subjectIndex, 'char')
                switch subjectIndex
                    case 'prev'
                        subjectIndex = obj.getCurrentSubjectSelection();
                        subjectIndex = subjectIndex - 1;

                    case 'next'
                        subjectIndex = obj.getCurrentSubjectSelection();
                        subjectIndex = subjectIndex + 1;
                end
            end

            % Return if subject selection is outside of selection range
            if subjectIndex < 0 || subjectIndex > numel(obj.mapObjects)
                return
            end

            for i = 1:numel(obj.mapObjects)
                if ~isempty(obj.mapObjects(i).Windows)
                    tmpH = [obj.mapObjects(i).Windows(:).guiHandle];

                    if i == subjectIndex
                        set(tmpH, 'Visible', 'on')
                        set(tmpH, 'HandleVisibility', 'on')
                    else
                        set(tmpH, 'Visible', 'off')
                        set(tmpH, 'HandleVisibility', 'off')
                    end
                end

                if ~isempty(obj.mapObjects(i).Injections)
                    tmpH = [obj.mapObjects(i).Injections(:).guiHandle];

                    if i == subjectIndex && fovmanager.getpref("ShowInjections")
                        set(tmpH, 'Visible', 'on')
                        set(tmpH, 'HandleVisibility', 'on')
                    else
                        set(tmpH, 'Visible', 'off')
                        set(tmpH, 'HandleVisibility', 'off')
                    end
                end

                if ~isempty(obj.mapObjects(i).Annotations)
                    tmpH = [obj.mapObjects(i).Annotations(:).guiHandle];

                    if i == subjectIndex
                        set(tmpH, 'Visible', 'on')
                        set(tmpH, 'HandleVisibility', 'on')
                    else
                        set(tmpH, 'Visible', 'off')
                        set(tmpH, 'HandleVisibility', 'off')

                        for j = 1:numel(tmpH)
                            if isfield(tmpH(j).UserData, 'isPersistent') && tmpH(j).UserData.isPersistent
                                set(tmpH(j), 'Visible', 'on')
                                set(tmpH(j), 'HandleVisibility', 'on')
                            end
                        end
                    end
                end
            end

            % Make sure value of dropdown selection menu is updated.
            obj.setCurrentSubjectSelection(subjectIndex)

            obj.makeBackgroundOpaque()
        end

        function showTransparencySlider(obj, ~, ~)
            obj.hSlider.Visible = 'on';
        end

        function showFovsInWindow(obj, src, ~)

            switch src.Text
                case 'Hide Fovs In Window'
                    src.Text = 'Show Fovs In Window';
                    visibleState = 'off';
                case 'Show Fovs In Window'
                    src.Text = 'Hide Fovs In Window';
                    visibleState = 'on';
            end

            subjectIndex = obj.getCurrentSubjectSelection();
            windowH = obj.mapObjects(subjectIndex).Windows(1);

            tmpH = findobj(windowH.guiHandle, 'DisplayName', 'FoV');
            set(tmpH, 'Visible', visibleState)
        end

% % % % Methods for displaying

        function showAllFovs(obj, src, ~)

            if strcmp(src.Text, 'Show All FoVs')

                nFovs = numel(findall(obj.hAxes, 'DisplayName', 'FoV'));
                nFovs = nFovs / 2; % If fovs are already copied to axes,
                                                % there are twice as many

                % Set the subject selection to no selection (index 0)
                obj.changeSelectedSubject(0)

                if isempty(obj.tempFovHandles) || nFovs ~= numel(obj.tempFovHandles)

                    obj.msgBox.displayMessage('Please wait, this may take a minute...')
                    drawnow

                    if ~isempty(obj.tempFovHandles)
                        delete(obj.tempFovHandles)
                    end

                    % "Turn off" edge color of selected fovs
                    if isa(obj.selectedObject, 'fovmanager.mapobject.FoV')
                        hTmp = findobj(obj.selectedObject.guiHandle, 'Type', 'Patch', '-depth', 1);
                        hTmp.EdgeColor = obj.PLOTCOLORS.EdgeColor;
                    end

                    fovH = findall(obj.hAxes, 'DisplayName', 'FoV');
                    obj.tempFovHandles = copyobj(fovH, obj.hAxes);

                    for i = 1:numel(obj.tempFovHandles)
                        h = findobj(obj.tempFovHandles(i), 'Tag', 'Roi Centers');
                        if ~isempty(h); delete(h); end
                    end

                    % Recolor selected fov.
                    if exist('hTmp', 'var')
                        hTmp.EdgeColor = obj.PLOTCOLORS.EdgeColorSelected;
                    end

                    obj.msgBox.clearMessage()
                end
            end

            switch src.Text

                case 'Show All FoVs'
                    set(obj.tempFovHandles, 'Visible', 'on')
                    src.Text = 'Hide All FoVs';
                case 'Hide All FoVs'
                    set(obj.tempFovHandles, 'Visible', 'off')
                    src.Text = 'Show All FoVs';
            end
        end

        function showGrid(obj, src, ~)

            S = obj.getAppearance();

            if src.Value
                obj.hAxes.Layer = 'top';
                src.Tooltip = 'Hide Grid';
                obj.hAxes.GridAlpha = S.AxesGridAlpha;
                obj.hAxes.MinorGridAlpha = S.AxesGridAlpha/2;
            else
                obj.hAxes.Layer = 'bottom';
                src.Tooltip = 'Show Grid';
                obj.hAxes.GridAlpha = 0;
                obj.hAxes.MinorGridAlpha = 0;
            end

            if isa(src, 'struct')

                btnH = findobj(obj.hFigure, 'Tag', 'Show Grid');
                if ~isempty(btnH)
                    btnH.String = src.String;
                end
            end
        end

        function showMinorGrid(obj, src, ~)
            % Todo...

            switch src.Text
                case 'Show Fine Grid'
                    src.Text = 'Hide Fine Grid';
                    obj.hAxes.XMinorGrid = 'on';
                    obj.hAxes.YMinorGrid = 'on';

                case 'Hide Fine Grid'
                    src.Text = 'Show Fine Grid';
                    obj.hAxes.XMinorGrid = 'off';
                    obj.hAxes.YMinorGrid = 'off';
            end
        end

        function showMapLabels(obj, src, ~)

            switch src.Text
                case 'Show Map Labels'
                    if isempty(obj.hMapLabels)
                        obj.msgBox.displayMessage('Just a second...')

                        leftOrRight = char(fovmanager.getpref("LabelHemisphere"));
                        obj.hMapLabels = fovmanager.utility.atlas.showBrainMapLabels(obj.hAxes, leftOrRight);

                        obj.msgBox.clearMessage()

                    else
                        set(obj.hMapLabels, 'Visible', 'on')
                    end
                    src.Text = 'Hide Map Labels';

                case 'Hide Map Labels'
                    set(obj.hMapLabels, 'Visible', 'off')
                    src.Text = 'Show Map Labels';
            end
        end

% % % % Plot methods

        function makeBackgroundOpaque(obj)

            obj.resetBackground()

            if ~fovmanager.getpref("OpaqueBackground"); return; end

            subjectIndex = obj.getCurrentSubjectSelection(); %NB: First element of lb is none
            if subjectIndex == 0; return; end

            if ~isempty(obj.mapObjects(subjectIndex).Windows)
                winH = findobj(obj.mapObjects(subjectIndex).Windows(:).guiHandle, 'Tag', 'Window Outline');
                windowOutlines = arrayfun(@(h) [h.XData, h.YData], winH, 'UniformOutput', false);
                obj.hBg = fovmanager.view.makeMapOpaque(obj.hAxes, windowOutlines);
            end
        end

        function resetBackground(obj)
            if ~isempty(obj.hBg) && isvalid(obj.hBg)
                delete(obj.hBg)
            end
        end
    end

    methods (Access = private)

        function deleteMapObjects(obj, subjectIndex)
        %deleteMapObjects Delete the windows, injections and annotations of a subject
        %   Deleting a map object deletes its graphics. The graphics of the
        %   FoVs in a window are children of the window's graphics, so they
        %   are deleted with the window.

            delete(obj.mapObjects(subjectIndex).Windows)
            delete(obj.mapObjects(subjectIndex).Injections)
            delete(obj.mapObjects(subjectIndex).Annotations)
        end

        function value = getAppState(~, settingName)
        %getAppState Value of a hidden setting the app keeps between sessions
            value = fovmanager.utility.Preferences.getSetting(settingName).ActiveValue;
        end

        function setAppState(~, settingName, value)
        %setAppState Save a hidden setting the app keeps between sessions
            setting = fovmanager.utility.Preferences.getSetting(settingName);
            setting.PersonalValue = value;
        end
    end

    methods (Static)
        function tf = isOpen()
            openFigures = findall(0, 'Type', 'Figure');
            if isempty(openFigures)
                tf = false;
            else
                figMatch = strcmp({openFigures.Name}, 'FOV Manager');
                if any(figMatch)
                    figure(openFigures(figMatch))
                    tf = true;
                else
                    tf = false;
                end
            end
        end

        function pathStr = getIconPath()
            % Set system dependent absolute path for icons.

            pathStr = fovmanager.localpath('toolbar_icons');
        end

        function S = getAppearance(appearanceName)

            if nargin < 1
                appearanceName = fovmanager.getpref("Appearance");
            end

            lightMode = struct();
            lightMode.FigureBackgroundColor = ones(1,3)*0.94;
            lightMode.AxesBackgroundColor = [1, 1, 1];
            lightMode.AxesForegroundColor = ones(1,3) .* 0.15;
            lightMode.AxesGridAlpha = 0.15;
            lightMode.MapAlpha = 1;
            lightMode.ToolbarAlpha = 0.7;
            lightMode.ToolbarDarkMode = 'off';
            lightMode.SliderTextColor = ones(1,3) .* 0.15;

            darkMode = struct();
            darkMode.FigureBackgroundColor = ones(1,3)*0.12;
            darkMode.AxesBackgroundColor = ones(1,3) .* 0.15;
            darkMode.AxesForegroundColor = ones(1,3) .* 0.85;
            darkMode.AxesGridAlpha = 0.5;
            darkMode.MapAlpha = 0.8;
            darkMode.ToolbarAlpha = 0.2;
            darkMode.ToolbarDarkMode = 'on';

            switch lower(appearanceName)
                case 'light'
                    S = lightMode;

                case 'dark'
                    S = darkMode;
            end
        end

        function setDefaultDatabase(pathStr)
            arguments
                pathStr (1,1) string
            end

            fovmanager.internal.warnDeprecated("fovmanager.App.setDefaultDatabase", ...
                "fovmanager.setpref(DefaultInventoryFile=filePath)")
            fovmanager.setpref(DefaultInventoryFile=pathStr)
        end

        % % % Methods to get things out of the default database

        function Db = getDefaultDatabase()
            fovmanager.internal.warnDeprecated("fovmanager.App.getDefaultDatabase", ...
                "fovmanager.Inventory.loadDefault")
            Db = fovmanager.App.legacyGetDefaultDatabase();
        end

        function Db = getDatabase(dbPath)
            fovmanager.internal.warnDeprecated("fovmanager.App.getDatabase", ...
                "fovmanager.Inventory.load")
            Db = fovmanager.App.legacyGetDatabase(dbPath);
        end

        function fovArray = findFovFromSession(sessionIDs, database)
            fovmanager.internal.warnDeprecated("fovmanager.App.findFovFromSession", ...
                "the findSession or sessionTable method of fovmanager.Inventory")
            if nargin < 2
                database = [];
            end
            fovArray = fovmanager.App.legacyFindFovFromSession(sessionIDs, database);
        end

        function mapCoords = getRoiMapCoordinates(sessionID, fovDb)
            fovmanager.internal.warnDeprecated("fovmanager.App.getRoiMapCoordinates", ...
                "the getRoiMapCoordinates method of fovmanager.model.FieldOfView")

            thisFov = fovmanager.App.legacyFindFovFromSession(sessionID(1:end-4), fovDb);

            % The FoV of the version 1 struct as a record, in an inventory
            % of its own.
            inventory = fovmanager.internal.readInventoryV1(struct('MouseId', 'legacy', ...
                'Windows', struct('fovArray', thisFov)));

            roiArray = fovmanager.fileio.getrois(sessionID);
            mapCoords = inventory.Fovs(1).getRoiMapCoordinates( ...
                vertcat(roiArray.center), roiArray(1).imagesize);
        end

        function fovCenter = getFovCenter(sessionID)
            fovmanager.internal.warnDeprecated("fovmanager.App.getFovCenter", ...
                "the sessionTable method of fovmanager.Inventory")

            numSessions = numel(sessionID);

            fovCenter = nan(numSessions, 2);

            thisFov = fovmanager.App.legacyFindFovFromSession(sessionID);
            if isempty(thisFov); return; end

            fovCenter = cat(1, thisFov.center);
        end

        function fovLabel = getFovLabel(sessionID)
            fovmanager.internal.warnDeprecated("fovmanager.App.getFovLabel", ...
                "fovmanager.atlas.getFovRegions")

            % Todo: Merge this with another function.

            numSessions = numel(sessionID);

            fovLabel = cell(numSessions, 1);

            allFovs = fovmanager.App.legacyFindFovFromSession(sessionID);
            if isempty(allFovs); return; end

            tmpFig = fovmanager.view.openAtlas("paxinos", "Visibility", "invisible");

            h = findobj(tmpFig, 'Type', 'Polygon');
            h(31) = [];

            ax = findobj(tmpFig, 'type', 'Axes');
            xMin = ax.XLim(1);
            yMin = ax.YLim(1);
            xRange = uim.utility.range(ax.XLim);
            yRange = uim.utility.range(ax.YLim);
            m = 100;

            for iSession = 1:numSessions

                thisFov = allFovs(iSession);

                % Make masks to find overlap
                fovX = (thisFov.edge(:,1) - xMin) .* 100;
                fovY = (thisFov.edge(:,2) - yMin) .* 100;
                fovMask = poly2mask(fovX, fovY, yRange*m, xRange*m);
                fovArea = bwarea(fovMask);

                overlap = zeros(numel(h), 1);

                for i = 1:numel(h)
                    % Find center of mass for placement of text.
                   edge = h(i).Shape.Vertices;
                   x = (edge(:,1) - xMin)*m;
                   y = (edge(:,2) - yMin)*m;

                   x(isnan(x))=[];
                   y(isnan(y))=[];

                   BW = poly2mask(x, y, yRange*m, xRange*m);

                   overlap(i) = bwarea(BW & fovMask) / fovArea;
                end

                [sorted, sInds] = sort(overlap, 'descend');

                keep = sorted > 0.1;

                sInds = sInds(keep);
                if numel(sInds) > 2; sInds = sInds(1:2); end

                areaLabels = {h(sInds).Tag};
                areaLabels = areaLabels(~isempty(areaLabels));

                thisFovLabel = strjoin(areaLabels, ' - ');
                thisFovLabel = sprintf('%s (AP: %.2fmm, ML: %.2fmm)', thisFovLabel, thisFov.center(2), thisFov.center(1));

                fovLabel{iSession} = thisFovLabel;
            end

            if numSessions == 1
                fovLabel = fovLabel{1};
            end
        end

        function thisWindow = getWindow(sessionID, varargin)
            fovmanager.internal.warnDeprecated("fovmanager.App.getWindow", ...
                "the findSession method of fovmanager.Inventory")
            thisWindow = fovmanager.App.legacyGetWindow(sessionID, varargin{:});
        end

        function windowCoords = getWindowCoords(sessionID)
            fovmanager.internal.warnDeprecated("fovmanager.App.getWindowCoords", ...
                "the findSession method of fovmanager.Inventory")
            thisWindow = fovmanager.App.legacyGetWindow(sessionID);
            windowCoords = thisWindow.edge;
        end

        function showHelp()

            S = fovmanager.App.getAppearance();

            % Create a figure for showing help text
            helpfig = figure('Position', [100,200,500,500], 'Visible', 'off');
            helpfig.Resize = 'off';
            helpfig.Color = S.FigureBackgroundColor;
            helpfig.MenuBar = 'none';
            helpfig.NumberTitle = 'off';
            helpfig.Name = 'Help for FovManager';

            % Create an axes to plot text in
            ax = axes('Parent', helpfig, 'Position', [0,0,1,1]);
            ax.Visible = 'off';
            hold on

            % Specify messages. \b is custom formatting for bold text
            messages = {...
                'Click >here< to open the FovManager repository\n', ...
                ...
                '\bGet Started', ...
                [char(1161), '   Add new subjects from the Inventory menu'], ...
                [char(1161), '   Add new cranial windows or injections spots by right clicking the map'], ...
                [char(1161), '   Add FoVs by right clicking an existing window'], ...
                [char(1161), '   Right click objects for additional options'], ...
                ...
                '\n\bKey Shortcuts' ...
                's : Save a snapshot of the brainmap to\n "..fovmanager/screendump"', ...
                ['\nThe following keys work if an object is selected \n', ...
                 'and the position of that object is unlocked\n'], ...
                 'arrowkeys : Move an object in 0.01 mm (10 um) steps', ...
                 'shift + arrowkeys : Move an object in 0.1 mm (100 um) steps', ...
                 'r / shift-r : Rotate an object 90 degrees CW / CCW', ...
                 'ctrl-r / ctrl-shift-r : Rotate an object 1 degree CW / CCW', ...
                 'v : Flip image vertically', ...
                 'h : Flip image horizontally', ...
                 'x : Toggle (on/off) coordinate cursor point'};

            % Plot messages from bottom top. split messages by colon and
            % put in different xpositions.
            hTxt = gobjects(0, 1);
            y = 0.1;
            x1 = 0.05;
            x2 = 0.3;

            for i = numel(messages):-1:1
                nLines = numel(strfind(messages{i}, '\n'));
                y = y + nLines*0.03;

                makeBold = contains(messages{i}, '\b');
                messages{i} = strrep(messages{i}, '\b', '');

                if contains(messages{i}, ':')
                    msgSplit = strsplit(messages{i}, ':');
                    hTxt(end+1) = text(x1, y, sprintf(msgSplit{1}));
                    hTxt(end+1) = text(x2, y, sprintf([': ', msgSplit{2}]));
                else
                    hTxt(end+1) = text(0.05, y, sprintf(messages{i}));
                end

                if makeBold; hTxt(end).FontWeight = 'bold'; end

                y = y + 0.05;
            end

            set(hTxt, 'FontSize', 14, 'Color', S.AxesForegroundColor, 'VerticalAlignment', 'top')

            hTxt(end).ButtonDownFcn = @(s,e) fovmanager.App.openWiki;

            % Adjust size of figure to wrap around text.
            set(hTxt, 'Units', 'pixel')
            extent = cell2mat(get(hTxt, 'Extent'));

            maxWidth = max(sum(extent(:, [1,3]),2));
            helpfig.Position(3) = maxWidth./0.9; %helpfig.Position(3)*0.1 + maxWidth;
            helpfig.Position(4) = helpfig.Position(4) - (1-y)*helpfig.Position(4);
            helpfig.Visible = 'on';

        end

        function openWiki()
        % openWiki - Open the FovManager repository on GitHub in the system browser
            web('https://github.com/VervaekeLab/FovManager', '-browser')
        end

        % Methods to plot the brain map and

        function [fig, ax] = showMap(varargin)
        % showMap - Plot the paxinos dorsal surface map
        %
        %   fovmanager.App.showMap() open a new figure with the dorsal brain
        %   surface map.
        %
        %   fovmanager.App.showMap(ax) creates the map in the in the axes
        %   specified by ax
        %
        %   fovmanager.App.showMap(ax, Name, Value, ...) creates the map with
        %   additional name value pair arguments:
        %
        %   Name, Value pair arguments:
        %
        %       'Grayscale'  (logical)    : Show map in grayscale or color
        %       'ShowLabels' (logical)    : Show region text labels on the map
        %       'LabelHemisphere' (char)  : 'left' | 'right' Hemisphere to label

            fovmanager.internal.warnDeprecated("fovmanager.App.showMap", ...
                "fovmanager.view.showMap")

            def = struct(...
                'Grayscale', false, ...
                'ShowLabels', false, ...
                'LabelHemisphere', 'right' );

            % Open the figure with the brain map
            fig = fovmanager.view.openAtlas("paxinos", "Visibility", "invisible");
            ax = findobj(fig, 'Type', 'axes');

            % Check if axes is given as input and make figure and axes if not.
            if ~isempty(varargin) && isa(varargin{1}, 'matlab.graphics.axis.Axes')
                axIn = varargin{1};

                % Copy the map regions to the input axes.
                for i = 1:numel(ax.Children)
                    copyobj(ax.Children(i), axIn)
                end

                % Configure axis.
                axis(axIn, 'equal')
                axIn.XLim = ax.XLim;
                axIn.YLim = ax.YLim;

                close(fig)

                ax = axIn;
                varargin = varargin(2:end);

            else
                fig.Color = [1,1,1];
                ax.Position(1) = 0.115;
                fig.Visible = 'on';
            end

            % Get parameters given as input
            opt = uim.utility.parseNameValue(def, varargin{:});

            ax.GridAlpha = 0.15;
            ax.Layer = 'top';

            % Make black and white
            if opt.Grayscale
                hPoly = findobj(ax, 'Type', 'Polygon');
                for i = 1:numel(hPoly)
                    newC = repmat(mean(hPoly(i).FaceColor), 1, 3)*1.2;
                    newC(newC<0) = 0;
                    newC(newC>1) = 1;
                    hPoly(i).FaceColor = newC;
                end
            end

            % Add labels for regions
            if opt.ShowLabels
                fovmanager.utility.atlas.showBrainMapLabels(ax, opt.LabelHemisphere);
            end

            if ~nargout
                clear fig ax
            end
        end

        function hWin = plotWindow(ax, sessionID, varargin)
            fovmanager.internal.warnDeprecated("fovmanager.App.plotWindow", ...
                "fovmanager.view.plotWindow with a window from the findSession method of fovmanager.Inventory")

            def = struct('MakeMapOpaque', false, 'Opaqueness', 0, 'ShowImage', false);
            opt = uim.utility.parseNameValue(def, varargin{:});

            % Plot the window of the version 1 struct as a record, in an
            % inventory of its own.
            thisWindow = fovmanager.App.legacyGetWindow(sessionID);
            inventory = fovmanager.internal.readInventoryV1(struct('MouseId', 'legacy', ...
                'Windows', thisWindow));

            hWin = fovmanager.view.plotWindow(ax, inventory.Windows(1), ShowImage=opt.ShowImage);

        end

        function h = plotFov(ax, sessionID, varargin)
            fovmanager.internal.warnDeprecated("fovmanager.App.plotFov", ...
                "fovmanager.view.plotFovs with FoVs from the findSession method of fovmanager.Inventory")

            def = struct('FovShape', 'square');
            opt = uim.utility.parseNameValue(def, varargin{:});

            % Plot window
            if isa(sessionID, 'char')
                sessionID = {sessionID};
            end

            assert(isa(sessionID, 'cell'), 'Invalid 2nd argument. Should be a sessionID or a cell array of sessionIDs')

            numSessions = numel(sessionID);

            h = gobjects(numSessions, 1);

            for i = 1:numSessions

                thisFov = fovmanager.App.legacyFindFovFromSession(sessionID{i}(1:end-4)); % Todo: might exclude last part of sessionID

                xCoords = thisFov.edge(:, 1);
                yCoords = thisFov.edge(:, 2);

                if strcmp( opt.FovShape, 'circle' )
                    rho = mean([uim.utility.range(xCoords), uim.utility.range(yCoords) ]) ./ 2;
                    theta = deg2rad(1:360);
                    rho = ones(size(theta)) * rho;
                    [xCoords, yCoords] = pol2cart(theta, rho);
                    xCoords = xCoords + thisFov.center(1);
                    yCoords = yCoords + thisFov.center(2);
                end

                hold(ax, 'on')
                h(i) = patch(ax, xCoords, yCoords, ones(1,3)*0.5);
            end

            set(h, 'FaceAlpha', 0.7, 'EdgeColor', ones(1,3)*0.3, ...
                   'LineWidth', 1 )
        end

        function hBg = makeMapOpaque(ax, winH, varargin)
            fovmanager.internal.warnDeprecated("fovmanager.App.makeMapOpaque", ...
                "fovmanager.view.makeMapOpaque")

            windowOutlines = arrayfun(@(w) [w.XData, w.YData], winH, 'UniformOutput', false);
            hBg = fovmanager.view.makeMapOpaque(ax, windowOutlines);
        end
    end

    methods (Static, Access = private)
        function Db = legacyGetDefaultDatabase()
            Db = fovmanager.internal.inventoryToVersionOneStruct( ...
                fovmanager.Inventory.loadDefault());
        end

        function Db = legacyGetDatabase(dbPath)
            Db = fovmanager.internal.inventoryToVersionOneStruct( ...
                fovmanager.Inventory.load(dbPath));
        end

        function fovArray = legacyFindFovFromSession(sessionIDs, database)

            fovArray = [];
            % Load settings file and get default fov database
            if nargin < 2 || isempty(database)
                database = fovmanager.App.legacyGetDefaultDatabase();
            end

            if isa(database, 'struct'); database = {database}; end
            if isa(sessionIDs, 'char'); sessionIDs = {sessionIDs}; end %ad hoc to accept char and cell array of sessionIDs

            for iSession = 1:numel(sessionIDs)

                sessionID = sessionIDs{iSession};

                for iDb = 1:numel(database)
                    fovDb = database{iDb};

                    currentMId = sessionID(2:5);

                    miceIDs = cellfun(@(s) sprintf('%04d', str2double(s)), {fovDb.MouseId}, 'uni', 0);
                    mInd = contains(miceIDs, currentMId);

                    if sum(mInd)==0; continue; end

                    wInd = 1; % Assume there is only one window (NB!)

                    fInd = [];
                    for iFov = 1:numel(fovDb(mInd).Windows(wInd).fovArray)
                        sList = fovDb(mInd).Windows(wInd).fovArray(iFov).listOfSessions;
                        if isempty(sList)
                            continue
                        else
                            tf = any(contains({sList.sessionID}, sessionID));
                            if tf
                                fInd = iFov;
                                break
                            end
                        end
                    end

                    if ~isempty(fInd)
                        % Find mouse and fov from sessionID
                        thisFov = fovDb(mInd).Windows(wInd).fovArray(fInd);
                        fovArray = cat(2, fovArray, thisFov);
                    end
                end
            end
        end

        function thisWindow = legacyGetWindow(sessionID, varargin)

            param = struct('dbPath', 'default');
            param = uim.utility.parseNameValue(param, varargin{:});

            if strcmp(param.dbPath, 'default')
                fovDb = fovmanager.App.legacyGetDefaultDatabase();
            else
                fovDb = fovmanager.App.legacyGetDatabase(param.dbPath);
            end

            currentMId = sessionID(2:5);

            miceIDs = cellfun(@(s) sprintf('%04d', str2double(s)), {fovDb.MouseId}, 'uni', 0);
            mInd = contains(miceIDs, currentMId);

            % Load settings file and get default fov database
            wInd = 1; % Assume there is only one window (NB!)
            thisWindow = fovDb(mInd).Windows(wInd);
        end
    end
end
