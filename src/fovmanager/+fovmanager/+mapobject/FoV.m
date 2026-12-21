classdef FoV < fovmanager.mapobject.BaseObject
%FoV is a class for registering field of view on a brain surface map

% Save roi coordinates in this database? Why not. Match with uids then...
% Save current session as sessionID, number or duplicate of struct from
% list of sessions?

% Resolve this...
% Also, should roi coordinates be saved back to roiarray/sdata when
% assigned here....?

% Add displaymessage when adding sessions...
% Should the add session be a method of the gui???
% yes and no... Benefit of having it on the Fov is that it automatically
% ends up in the right fov.... But anyway, the fov has to be selected, and
% that happens in the gui....

% Yes, add session should be a fovmanager method...

% Add fovRegionMajor
% Add fovRegionMinor

    properties (Dependent)
        depth           % Imaging depth below the surface in um, or [] if not known
        currentSession  % ID of the session whose image is shown
        listOfSessions  % Struct array with the fields sessionID, nRois, depth and fovImage
    end

    properties (Dependent, Transient)
        nRois           % Number of ROIs of the session shown, or [] if not known
    end

    properties (Transient)
       boundaryWidth = 1;
       boundaryColor = 'k';
    end

    methods

% % % % Functions for adding fov image

        function obj = FoV(varargin)
        % Initialize FoV
        %
        %   FoV(app, record) shows record, a fovmanager.model.FieldOfView in
        %   the inventory of the app.
        %
        %   FoV(hAxes, S) plots the outline of the FoV that S, a struct of
        %   FoV properties of earlier versions, describes.
        %
        %   FoV(S) creates a FoV object, but does not do any plotting.

            hParent = obj.initialize(varargin{:});

            % Plot fov edges and show image if present.
            if isa(hParent, 'fovmanager.App')
                obj.displayObject(hParent)

            elseif ~isempty(hParent)
                obj.guiHandle = hggroup(hParent);
                obj.plotBoundary()
            end
        end

        function value = get.depth(obj)
            value = emptyIfNaN(obj.getRecord().DepthUm);
        end

        function set.depth(obj, value)
            record = obj.getRecord();
            record.DepthUm = meanOrNaN(value);
        end

        function value = get.currentSession(obj)
            value = char(obj.getRecord().DisplayedSessionId);
        end

        function set.currentSession(obj, value)
            record = obj.getRecord();
            record.DisplayedSessionId = string(value);
        end

        function value = get.nRois(obj)
            value = [];
            session = obj.getSessionRecords(obj.currentSession);
            if isscalar(session)
                value = emptyIfNaN(session.RoiCount);
            end
        end

        function value = get.listOfSessions(obj)
            sessions = obj.getSessionRecords();
            value = struct('sessionID', {}, 'nRois', {}, 'depth', {}, 'fovImage', {});
            for i = 1:numel(sessions)
                value(i) = struct('sessionID', char(sessions(i).SessionId), ...
                    'nRois', emptyIfNaN(sessions(i).RoiCount), ...
                    'depth', emptyIfNaN(sessions(i).DepthUm), ...
                    'fovImage', sessions(i).Image);
            end
        end

        function set.listOfSessions(obj, sessionList)
            % Replaces the sessions. Earlier versions saved the list as a
            % cell array of session IDs.
            if iscell(sessionList)
                sessionList = struct('sessionID', reshape(sessionList, 1, []));
            end

            sessions = obj.getSessionRecords();
            for i = 1:numel(sessions)
                obj.Inventory.remove(sessions(i))
            end
            obj.addSessionRecords(sessionList)
        end

        function displayName = getDisplayName(obj, keyword) %#ok<MANU>

            if nargin < 2; keyword = ''; end

            switch keyword
                case 'class'
                    displayName = class(obj);
                    displayName = strrep(displayName, 'fovmanager.mapobject.', '');
                otherwise
                    displayName = 'Fov';
            end
        end

        function infoText = getInfoText(obj)

            infoText = '';

            if ~isempty(obj.currentSession)
                infoText = sprintf('Session ID: %s\n', strrep(obj.currentSession, '_', '-'));
            end

            % Region is read from the atlas that is currently selected, so
            % the label follows the active atlas rather than being fixed to
            % one map.
            atlas = fovmanager.atlas.Atlas.current();
            [~, regionName] = atlas.getRegionAtPoint(obj.center);
            infoText = sprintf('%sFov Region: %s\n', infoText, regionName);

            if ~isempty(obj.depth)
                depthInMicron = round(mean(obj.depth));
                infoText = sprintf('%sFov Depth: %d um\n', infoText, depthInMicron);

                % Depth-aware (2.5D) structure, when the atlas has a volume.
                if atlas.hasDepthVolume()
                    structureName = atlas.getRegionAtDepth(obj.center, ...
                        depthInMicron / 1000);
                    infoText = sprintf('%sStructure at depth: %s\n', ...
                        infoText, structureName);
                end
            end

            if ~isempty(obj.nRois)
                infoText = sprintf('%snRois: %d', infoText, round(mean(obj.nRois)));
            end

            if ~isempty(infoText) && isequal(double(infoText(end)), 10) % 10 is the newline character
                infoText = infoText(1:end-1);
            end

%             hTxt.String = infoText;
        end

        function setDepth(obj)
        %setDepth Prompt for the imaging depth below the cortical surface.
        %
        %   The depth is stored in micrometers and is used to look up the
        %   structure at that depth in atlases that provide a volume.

            if isempty(obj.depth)
                currentValue = '';
            else
                currentValue = num2str(round(mean(obj.depth)));
            end

            answer = inputdlg("Imaging depth below the surface (um):", ...
                "Set FoV Depth", 1, {currentValue});
            if isempty(answer)
                return
            end

            if strlength(strtrim(answer{1})) == 0
                obj.depth = [];
            else
                newDepth = str2double(answer{1});
                if isnan(newDepth) || newDepth < 0
                    errordlg("Depth must be a non-negative number in um.", ...
                        "Invalid depth")
                    return
                end
                obj.depth = newDepth;
            end

            obj.updateInfo()
        end

        function fromStruct(obj, S)
            fromStruct@fovmanager.mapobject.BaseObject(obj, S)

            % Fix some unexpected name changes....
            if isfield(S, 'fovImage')
                obj.image = S.fovImage;
            end

            % Earlier versions showed the first session of a list saved as
            % session IDs.
            if isfield(S, 'listOfSessions') && iscell(S.listOfSessions) ...
                    && ~isempty(S.listOfSessions) && isempty(obj.currentSession)
                obj.currentSession = S.listOfSessions{1};
            end
        end

        function set.boundaryColor(obj, color)
            h = findobj(obj.guiHandle, '-regexp', 'Tag', 'Outline');
            h.EdgeColor = color;
            obj.boundaryColor = color;
        end

        function set.boundaryWidth(obj, width)
            h = findobj(obj.guiHandle, '-regexp', 'Tag', 'Outline');
            h.LineWidth = width;
            obj.boundaryWidth = width;
        end

        function hIm = showImage(obj)
            hIm = obj.updateImage();
            if ~nargout; clear hIm; end
        end

% % % % Methods for adding sessions to FoV

        function addSessionObject(obj, sessionObjects)
        %addSessionObject Add sessions, given as structs, to the FoV
        %
        %   addSessionObject(obj, sessionObjects) adds a session record to
        %   the inventory for each element of sessionObjects, a struct
        %   array with the field sessionID and optionally the fields
        %   nRois, depth and fovImage. A session the FoV has is skipped.

            obj.addSessionRecords(sessionObjects)

            mh = findobj(obj.guiHandle.UIContextMenu, 'Text', 'Show Rois');
            if ~isempty(mh)
                mh.Enable = 'on';
            end

            % Update menu...
            obj.updateSessionContextSubmenu()
        end

        function addSession(obj, sessionIDs)

            % Request sessionID from user if no sessionID is provided.
            if nargin < 2
                answer = inputdlg('Enter one or more session IDs, separated by commas or spaces');
                if isempty(answer); return; end
                sessionIDs = fovmanager.utility.parseSessionIds(answer{1});
            end

            setup = fovmanager.setup.Configuration.current();
            sessionObjects = struct('sessionID', {}, 'nRois', {}, 'depth', {}, 'fovImage', {});

            % Add sessionID, fovImage, roiArray and depth to session struct
            for i = 1:numel(sessionIDs)

                % Skip session if it is already in the list
                if obj.containsSession(sessionIDs{i})
                    continue
                end

                % Skip session if its ID does not follow the setup's convention
                if ~setup.isValidSessionId(sessionIDs{i})
                    warning('Invalid sessionID; %s. Session not added.', sessionIDs{i});
                    continue;
                end

                data = fovmanager.fileio.getdata(sessionIDs{i}, {'roiArray', 'fovDepth', 'fovImage'});
                sessionObjects(end+1) = struct('sessionID', sessionIDs{i}, ...
                    'nRois', numel(data.roiArray), 'depth', data.fovDepth, ...
                    'fovImage', data.fovImage); %#ok<AGROW>
            end

            obj.addSessionObject(sessionObjects)
        end

        function removeSession(obj, sessionIDs)

            % Request sessionIDs from user if no sessionID is provided.
            if nargin < 2
                currentSessionIDs = {obj.listOfSessions.sessionID};

                [IND, ~] = listdlg('ListString', currentSessionIDs, ...
                                    'SelectionMode', 'multi', ...
                                    'ListSize', [250, 200], ...
                                    'Name', 'Select Sessions');

                if isempty(IND); return; end
                sessionIDs = currentSessionIDs(IND);
            end

            sessions = obj.getSessionRecords();
            sessions = sessions(ismember(getSessionIds(sessions), string(sessionIDs)));
            for i = 1:numel(sessions)
                obj.Inventory.remove(sessions(i))
            end

            % Update menu...
            obj.updateSessionContextSubmenu()
        end

        function tf = containsSession(obj, sessionID)
            sessions = obj.getSessionRecords();
            tf = ismember(string(sessionID), getSessionIds(sessions));
        end

        function changeSession(obj, sessionID)

            sInd = find(strcmp({obj.listOfSessions.sessionID}, sessionID));

            currentSessionStruct = obj.listOfSessions(sInd);

            % The FoV shows the image of the session, so it keeps none of
            % its own.
            obj.image = [];
            obj.depth = currentSessionStruct.depth;
            obj.currentSession = currentSessionStruct.sessionID;

            % Update Fov Image
            obj.updateImage()

            % Update roi plot...
            hRois = findobj(obj.guiHandle, 'Tag', 'Roi Centers');

            if isempty(hRois)
                % Skip for now...
%                 obj.plotRois();
            else
                mapCoords = getRoiMapCoordinates(obj, sInd);
                set(hRois, 'XData', mapCoords(:,1), 'YData', mapCoords(:,2))
            end

            % Update menu...
            obj.updateSessionContextSubmenu()

            % Update info
            obj.showInfo()
        end

        function updateSessionContextSubmenu(obj, menuHandle)

            if nargin < 2
                menuHandle = findobj(obj.guiHandle.UIContextMenu, 'Text', 'Set Current Session');
            end

            delete(menuHandle.Children)

            alternatives = {obj.listOfSessions.sessionID};
            alternatives = sort(alternatives);

            for i = 1:numel(alternatives)
                tmpItem = uimenu(menuHandle, 'Text', alternatives{i});
                if i == 1 && isempty(obj.currentSession)
                    tmpItem.Checked = 'on'; % Change session...
                elseif strcmp(alternatives{i}, obj.currentSession)
                    tmpItem.Checked = 'on';
                end
                tmpItem.Callback = @(s, e) obj.changeSession(alternatives{i});
            end

            menuHandle.Enable = 'on';

            if isempty(obj.listOfSessions)
                tmpHandle = findobj(obj.guiHandle.UIContextMenu, 'Text', 'Show Rois');
                set(tmpHandle, 'Enable', 'off')
            end
        end

% % % % Methods for plotting rois

        function toggleShowHideRois(obj, src, ~)

            hRois = findobj(obj.guiHandle, 'Tag', 'Roi Centers');
            if isempty(hRois); hRois = obj.plotRois(); end

            switch src.Text
                case 'Show Rois'
                    hRois.Visible = 'on';
                    src.Text = 'Hide Rois';
                case 'Hide Rois'
                    hRois.Visible = 'off';
                    src.Text = 'Show Rois';
            end
        end

        function mapCoords = getRoiMapCoordinates(obj, sInd, sId)

            % Todo: consider doing inputs differently here. Its not very
            % clean...

            if nargin < 2
                sInd = find(strcmp({obj.listOfSessions.sessionID}, obj.currentSession));
            end

            if nargin < 3
                sId = obj.listOfSessions(sInd).sessionID;
            end

            roiArray = fovmanager.fileio.getrois(sId);

            centerCoords = vertcat(roiArray.center);

            % Normalize coordinates between 0 and 1
            centerCoords = centerCoords ./ fliplr(roiArray(1).imagesize);

            % Center coordinates on image center
            centerCoords = centerCoords - [0.5, 0.5];

            % Scale coordinates to have same units as image.
            centerCoords = centerCoords .* [uim.utility.range(obj.edge(:,1)), uim.utility.range(obj.edge(:,2))];

            % Mirror and rotate if necessary
            if obj.orientation.isMirroredX
                centerCoords(:, 1) = -1*centerCoords(:,1);
            end

            if obj.orientation.isMirroredY
                centerCoords(:, 2) = -1*centerCoords(:,2);
            end

            if obj.orientation.theta ~= 0
                [theta, rho] = cart2pol(centerCoords(:, 1), centerCoords(:, 2));
                theta = theta - deg2rad(obj.orientation.theta);
                [xCoords, yCoords] = pol2cart(theta, rho);
            end

            xCoords = xCoords + obj.center(1);
            yCoords = yCoords + obj.center(2);

            mapCoords = [xCoords, yCoords];
        end

        function hRois = plotRois(obj)

            mapCoords = obj.getRoiMapCoordinates();
            xCoords = mapCoords(:, 1);
            yCoords = mapCoords(:, 2);

            hRois = plot(obj.guiHandle, xCoords, yCoords, 'o');
            hRois.Color = 'w';
            hRois.HitTest = 'off';
            hRois.PickableParts = 'none';
            hRois.Tag = 'Roi Centers';
        end

% % % % Context menu on the gui object in fov manager

        function createContextMenu(obj, fmHandle)

            %Make sure to create the context menu in the right figure. No
            %input creates in the current figure
            hFig = fmHandle.hFigure;
            m = uicontextmenu(hFig);

            if ~isempty(obj.image)
                mitem = uimenu(m, 'Text', 'Replace Fov Image...');
            else
                mitem = uimenu(m, 'Text', 'Add Fov Image...');
            end
            mitem.Callback = @(src, event) obj.addImage();

            mitem = uimenu(m, 'Text', 'Show Fov Image');
            mitem.Callback = @obj.toggleShowHideImage;
            mitem.Enable = 'off';

            mitem = uimenu(m, 'Text', 'Set Image Transparency');
            mitem.Callback = @fmHandle.showTransparencySlider;
            mitem.Enable = 'off';

            mitem = uimenu(m, 'Text', 'Add Session to FoV', 'Separator', 'on');
            mitem.Callback = @(src, event) fmHandle.addSession;

            mitem = uimenu(m, 'Text', 'Remove Session from FoV');
            mitem.Callback = @(src, event) fmHandle.removeSession;

            mitem = uimenu(m, 'Text', 'Set Current Session');

            if ~isempty(obj.listOfSessions)
                obj.updateSessionContextSubmenu(mitem)
            else
                mitem.Enable = 'off';
            end

            mitem = uimenu(m, 'Text', 'Show Rois', 'Separator', 'on');
            if isempty(obj.listOfSessions)
                mitem.Enable = 'off';
            end
            mitem.Callback = @obj.toggleShowHideRois;

            if obj.isMovable
                mitem = uimenu(m, 'Text', 'Lock Position', 'Separator', 'on');
            else
                mitem = uimenu(m, 'Text', 'Unlock Position', 'Separator', 'on');
            end
            mitem.Callback = @obj.togglePositionLock;

            mitem = uimenu(m, 'Text', 'Resize FoV');
            mitem.Callback = @fmHandle.startResizeFov;

            mitem = uimenu(m, 'Text', 'Set FoV Depth...');
            mitem.Callback = @(src, event) obj.setDepth();

            mitem = uimenu(m, 'Text', 'Delete FoV', 'Separator', 'on');
            mitem.Callback = @obj.requestdelete;

            obj.guiHandle.UIContextMenu = m;
        end

        function move(obj, shift, forceMove, updateInfo)
        %move Move a fov on the map.
        %
        %   move(obj, shift, forceMove, updateInfo) is used for moving a
        %   fov on the map. Obj refers to the fov object (self), shift is a
        %   2 element vector of shift in x and y and forceMove & updateInfo
        %   are optional boolean flags. Set forceMove to true to move fov
        %   even if the position of the fov is locked. Set updateInfo to
        %   false to skip updating of the FoV info. The latter is useful
        %   for example when the fov is moved because a window is being
        %   moved, and in this case the fov info is not being displayed.

            if nargin < 3; forceMove = false; end
            if nargin < 4; updateInfo = true; end

            move@fovmanager.mapobject.BaseObject(obj, shift, forceMove)
            if updateInfo
                obj.updateInfo()
            end
        end
    end

    methods (Access = protected)

        function [record, inventory] = createStandaloneRecord(~)
            inventory = fovmanager.mapobject.BaseObject.createStandaloneInventory();
            window = inventory.add(fovmanager.model.CranialWindow("standalone"));
            record = inventory.add(fovmanager.model.FieldOfView(window.WindowId));
        end

        function value = readImage(obj)
            % The image of the FoV, or of the session it shows. A FoV drawn
            % without an inventory has only its own image.
            record = obj.getRecord();
            if isempty(obj.Inventory)
                value = record.Image;
            else
                value = obj.Inventory.getFovImage(record);
            end
        end

        function sessions = getSessionRecords(obj, sessionId)
        %getSessionRecords The session records of the FoV, sorted by ID, or the one with an ID
            record = obj.getRecord();
            sessions = obj.Inventory.getSessions(record.FovId);
            if nargin >= 2
                sessions = sessions(getSessionIds(sessions) == string(sessionId));
            else
                [~, sortOrder] = sort(getSessionIds(sessions));
                sessions = sessions(sortOrder);
            end
        end

        function addSessionRecords(obj, sessionList)
        %addSessionRecords Add a session record for each element of a struct array
            record = obj.getRecord();
            for i = 1:numel(sessionList)
                session = sessionList(i);
                if obj.containsSession(session.sessionID)
                    continue
                end
                obj.Inventory.add(fovmanager.model.ImagingSession(string(session.sessionID), ...
                    record.FovId, DepthUm=meanOrNaN(getFieldValue(session, 'depth')), ...
                    RoiCount=meanOrNaN(getFieldValue(session, 'nRois')), ...
                    Image=getFieldValue(session, 'fovImage')));
            end
        end

        % % % % Plot Functions

        function [xCoords, yCoords] = getBoundaryCoords(obj)

            xCoords = obj.edge(:, 1); yCoords = obj.edge(:, 2);

            if strcmp( obj.shape, 'circle' )
                rho = min([uim.utility.range(xCoords), uim.utility.range(yCoords) ]) ./ 2;
                theta = deg2rad(1:360);
                rho = ones(size(theta)) * rho;
                [xCoords, yCoords] = pol2cart(theta, rho);
                xCoords = xCoords + obj.center(1);
                yCoords = yCoords + obj.center(2);

                obj.edge = [xCoords', yCoords'];
            end
        end
    end

    methods (Static)

        function fovSize = getSize()
            % Get fov size in micrometer based on user input.
            % Todo: Is the rule for dividing max fov size by zoom correct?
            % Should effect of destretching be added?
            % Add support for non-square FoVs?

            fovSize = [];

            % The zoom factors and the size at zoom 1 are those of the
            % microscope described in the setup file.
            setup = fovmanager.setup.Configuration.current();
            zoomFactors = setup.ZoomFactors;

            % Create options list
            options = arrayfun(@(z) num2str(z, '%.3f'), zoomFactors, 'uni', 0);
            options = cat(2, options, {'Read from Session...', 'Other Zoom', 'Custom Size'});

            % Prompt user to select among options
            [selectedInd, tf] = listdlg(...
                    'PromptString', 'Select Zoom Factor:', ...
                    'SelectionMode', 'single', ...
                    'ListString', options, ...
                    'ListSize', [150, 340]);
            if ~tf; return; end
            choice = options{selectedInd};

            % Find zoomfactor based on choice
            switch choice
                case 'Read from Session...'
                    answer = inputdlg("Enter the ID of a session to read the FoV size from");
                    if isempty(answer)
                        return
                    end
                    sessionID = strtrim(answer{1});
                    if isempty(sessionID)
                        return
                    end

                    try
                        fovSize = fovmanager.mapobject.FoV.readSizeFromSession(sessionID);
                    catch ME
                        errordlg(ME.message, "Could not read the FoV size")
                        return
                    end

                case 'Other Zoom'
                    input = inputdlg('Enter Zoom Factor');
                    if isempty(input); return; end
                    zoomFactor = str2double(input);
                case 'Custom Size'
                    input = inputdlg({'Enter Width in um', 'Enter Height in um'});
                    if isempty(input); return; end
                    fovSize = [str2double(input{1}), str2double(input{2})]; % X,Y
                otherwise
                    zoomFactor = str2double(choice);
            end

            if isempty(fovSize)
                % Calculate Fov size, [width, height] in micrometer
                fovSize = setup.FovSizeAtZoomOne / zoomFactor;
            end
        end

        function fovSize = readSizeFromSession(sessionID)
        %readSizeFromSession Read the FoV size of a session in micrometers.
        %
        %   fovSize = fovmanager.mapobject.FoV.readSizeFromSession(sessionID)
        %   loads the "fovSize" data of the session with
        %   fovmanager.fileio.getdata and returns it in micrometers.
        %
        %   Raises fovmanager:mapobject:EmptyFovSize when the data
        %   loader returns an empty fovSize. Errors raised by
        %   fovmanager.fileio.getdata are not caught.

            arguments
                sessionID (1,1) string
            end

            data = fovmanager.fileio.getdata(sessionID, "fovSize");
            if isempty(data.fovSize)
                error("fovmanager:mapobject:EmptyFovSize", ...
                    "The data loader gave no FoV size for session %s.", sessionID)
            end

            % The data loader gives the FoV size in mm.
            micrometersPerMillimeter = 1000;
            fovSize = data.fovSize * micrometersPerMillimeter;
        end
    end
end

function value = emptyIfNaN(value)
% emptyIfNaN - [] for NaN, as the struct of earlier versions held a missing number
    if isnan(value)
        value = [];
    end
end

function value = meanOrNaN(value)
% meanOrNaN - A number, the mean of several, or NaN for none
    if isempty(value)
        value = NaN;
    else
        value = mean(double(value(:)), 'omitnan');
    end
end

function sessionIds = getSessionIds(sessions)
% getSessionIds - The IDs of session records, as a string row
    sessionIds = strings(1, 0);
    if ~isempty(sessions)
        sessionIds = reshape([sessions.SessionId], 1, []);
    end
end

function value = getFieldValue(S, fieldName)
% getFieldValue - The value of a field of a struct, or [] if it has none
    value = [];
    if isfield(S, fieldName)
        value = S.(fieldName);
    end
end
