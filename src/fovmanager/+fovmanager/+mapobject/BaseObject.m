classdef (Abstract) BaseObject < handle
%BaseObject - An object on the map that shows a record of the inventory
%   A map object draws a record of a fovmanager.Inventory on the map and
%   lets the user move, rotate and edit it. The record holds the data:
%   center, shape, edge, image and orientation read and write the record,
%   in the forms the drawing code uses. Subclasses map their own data
%   properties to the record in the same way.
%
%   A map object is created from a record and the app whose inventory
%   holds it. A map object created from a struct of the format of earlier
%   versions, or loaded from a file that saved one, has its record in an
%   inventory of its own.

    properties (SetAccess = protected, Transient)
        Record      % fovmanager.model.Record shown on the map
        Inventory   % fovmanager.Inventory that holds the record
    end

    properties (Dependent)
        center       % Center on the map, in mm
        shape        % Shape of the outline, as character vector
        edge         % Outline vertices before rotation, in mm
        image        % Image shown inside the outline
        orientation  % Struct with the fields isMirroredX, isMirroredY and theta
    end

    % Properties that should not be saved when object is saved.
    properties (Transient = true)
        guiHandle
        isMovable = false
    end

    properties (Abstract, Transient, Dependent)
       boundaryWidth
       boundaryColor
    end

    methods (Abstract)
        createContextMenu(obj, fmHandle)
    end

    methods (Abstract, Access = protected)
        %createStandaloneRecord A record of the kind the object shows, in an inventory of its own
        [record, inventory] = createStandaloneRecord(obj)
    end

    methods

% % % % Functions for deletion

        function requestdelete(obj, ~, ~)
           answer = questdlg('Are you sure? There is no way back...');
           switch answer
               case 'Yes'
                   obj.remove()
           end
        end

        function remove(obj)
        %remove Remove the record from the inventory and delete the object
        %
        %   Deleting the object only deletes its graphics, as when the app
        %   closes or shows another inventory. Removing it also removes
        %   its record, and the records below it, from the inventory.

            obj.Inventory.remove(obj.Record)
            delete(obj)
        end

        function delete(obj)
            if ~isempty(obj.guiHandle) && isvalid(obj.guiHandle)
                delete(obj.guiHandle)
            end
        end

% % % %  Set/get methods...

        function value = get.center(obj)
            value = obj.getRecord().Center;
        end

        function set.center(obj, value)
            record = obj.getRecord();
            record.Center = value;
        end

        function value = get.shape(obj)
            value = obj.readShape();
        end

        function set.shape(obj, value)
            obj.writeShape(value)
        end

        function value = get.edge(obj)
            value = obj.readEdge();
        end

        function set.edge(obj, value)
            obj.writeEdge(value)
        end

        function value = get.image(obj)
            value = obj.readImage();
        end

        function set.image(obj, value)
            obj.writeImage(value)
        end

        function value = get.orientation(obj)
            recordOrientation = obj.readOrientation();
            value = struct('isMirroredX', recordOrientation.FlipHorizontal, ...
                'isMirroredY', recordOrientation.FlipVertical, ...
                'theta', recordOrientation.RotationAngle);
        end

        function set.orientation(obj, value)
            obj.writeOrientation(fovmanager.model.Orientation( ...
                FlipHorizontal=logical(value.isMirroredX), ...
                FlipVertical=logical(value.isMirroredY), ...
                RotationAngle=double(value.theta)))
        end

% % % % Default methods for getting display information.

        function displayName = getDisplayName(obj, keyword)
        %getDisplayName Get a displayname to tag handles with...

            % Todo: Make this easier... Should not rely on displaynames in
            % different places. Totally random....

            if nargin < 2; keyword = ''; end

            switch keyword
                case {'class', ''}
                    % Callers build graphics tags by concatenating the name
                    % with char vectors, which requires a char name.
                    displayName = char(fovmanager.utility.varname2label(class(obj)));
            end
        end

        function infoText = getInfoText(obj) %#ok<MANU>
            infoText = '';
        end

        function pos = getInfoPosition(obj)
            rad = uim.utility.range(obj.edge) / 2;
            yRange = uim.utility.range(obj.guiHandle.Parent.Parent.YLim);
            pos(1) = obj.center(1);
            pos(2) = obj.center(2) + rad(2) + 0.07*yRange;
        end

% % % % Functions for converting to/from struct

        function propList = getNonTransientProperties(obj)  % getPersistentProperties
        %getNonTransientProperties Get properties that are not transient

            propList = properties(obj);
            tranientProperties = uim.utility.findProperties(obj, 'Transient');
            propList = setdiff(propList, tranientProperties);
        end

        function S = toStruct(obj)

            propertyList = obj.getNonTransientProperties();

            % Initialize an empty struct array
            S = struct(propertyList{1}, {});

            % Loop (supports object array)
            for i = 1:numel(obj)
                for j = 1:numel(propertyList)
                    S(i).(propertyList{j}) = obj(i).(propertyList{j});
                end
            end
        end

        function fromStruct(obj, S)

            fields = fieldnames(S);
            propertyList = getNonTransientProperties(obj);
            propertyList = intersect(propertyList, fields);

            for i = 1:numel(propertyList)
                obj.(propertyList{i}) = S.(propertyList{i});
            end
        end

% % % % Function for turning on/off the isMovable property

        function togglePositionLock(obj, src, ~)
            switch src.Text
                case 'Lock Position'
                    obj.isMovable = false;
                    src.Text = 'Unlock Position';
                case 'Unlock Position'
                    obj.isMovable = true;
                    src.Text = 'Lock Position';
            end
        end

% % % % Functions for moving or reshaping the object

        function move(obj, shift, forceMove)

            if nargin < 3; forceMove = false; end
            if ~obj.isMovable && ~forceMove; return; end

            for i = 1:numel(obj.guiHandle.Children)

                if isa(obj.guiHandle.Children(i), 'matlab.graphics.primitive.Group') && ...
                    strcmp(obj.guiHandle.Children(i).DisplayName, 'FoV') % do i need FoV test. shouldn't this be general?
                    continue

                elseif isa(obj.guiHandle.Children(i), 'matlab.graphics.primitive.Text')
                    obj.guiHandle.Children(i).Position(1) = ...
                        obj.guiHandle.Children(i).Position(1) + shift(1);
                    obj.guiHandle.Children(i).Position(2) = ...
                        obj.guiHandle.Children(i).Position(2) + shift(2);

                else
                    obj.guiHandle.Children(i).XData = ...
                        obj.guiHandle.Children(i).XData + shift(1);
                    obj.guiHandle.Children(i).YData = ...
                        obj.guiHandle.Children(i).YData + shift(2);
                end
            end

            obj.center = obj.center + shift;
            obj.edge = obj.edge + shift;
        end

        function rotate(obj, theta)

            if ~obj.isMovable; return; end

            obj.orientation.theta = obj.orientation.theta + theta;
            obj.orientation.theta = mod(obj.orientation.theta, 360);

            % Rotate edges and image.
            obj.rotateBoundary()
            obj.updateImage()
        end

        function fliplr(obj)

            if ~obj.isMovable; return; end

            obj.orientation.isMirroredX = ~obj.orientation.isMirroredX;

            % Update displayed image
            obj.updateImage()
        end

        function flipud(obj)

            if ~obj.isMovable; return; end

            obj.orientation.isMirroredY = ~obj.orientation.isMirroredY;

            % Update displayed image
            obj.updateImage()
        end

        function displayObject(obj, hParent, varargin)

            if isa(hParent, 'fovmanager.App')
                hAx = hParent.hAxes;
            end

            % Create guiHandle. This is a hggroup that's should contain all
            % handles that are part of this fovmanager.mapobject.BaseObject.
            obj.guiHandle = hggroup(hAx);

            % Set a displayname for the guiHandle
            displayName = obj.getDisplayName('class');

            obj.guiHandle.DisplayName = displayName; % e.g 'Cranial Window';

            obj.plotBoundary() % This method can be overwritten in subclass
            obj.plotCenterPoint()
            obj.plotInfo()

            obj.createContextMenu(hParent) % This method can be overwritten in subclass

            if ~isempty(obj.image)
                obj.updateImage() % This method can be overwritten in subclass
            end
        end

        function toggleShowHideImage(obj, src, ~)

            imageTag = [obj.getDisplayName('image'), ' ', 'Image'];
            hIm = findobj(obj.guiHandle, 'Tag', imageTag);

            switch src.Text
                case sprintf('Show %s', imageTag)
                    hIm.Visible = 'on';
                    src.Text = sprintf('Hide %s', imageTag);
                case sprintf('Hide %s', imageTag)
                    hIm.Visible = 'off';
                    src.Text = sprintf('Show %s', imageTag);
            end
        end

        function showInfo(obj)
            hTxt = findobj(obj.guiHandle, 'Tag', 'Info Text');
            infoText = obj.getInfoText();
            if ~isempty(infoText)
                hTxt.String = infoText;
                radius = uim.utility.range(obj.edge) / 2;
                hAx = ancestor(obj.guiHandle, 'Axes');
                yRange = uim.utility.range(hAx.YLim);
                hTxt.Position(2) = obj.center(2) + radius(2) + 0.07*yRange;
                hTxt.Visible = 'on';
            end
        end

        function updateInfo(obj)
            hTxt = findobj(obj.guiHandle, 'Tag', 'Info Text');
            infoText = obj.getInfoText();
            if ~isempty(infoText)
                hTxt.String = infoText;
            end
        end

        function hideInfo(obj)
            hTxt = findobj(obj.guiHandle, 'Tag', 'Info Text');
            hTxt.Visible = 'off';
        end

        function addImage(obj)

            loadedImage = fovmanager.fileio.openimg();
            if isempty(loadedImage); return; end

            obj.image = loadedImage;

            if numel(obj.guiHandle.Children) > 0 % If initialized...?
                obj.updateImage()
            end

            if isa(obj, 'FoV') % Stupid coding ftw.
                textLabel = 'Fov Image';
            else
                textLabel = 'Image';
            end

            mh = findobj(obj.guiHandle.UIContextMenu, 'Text', sprintf('Add %s...', textLabel));

            if ~isempty(mh)
                mh.Text = sprintf('Replace %s...', textLabel);
            end

            mh = findobj(obj.guiHandle.UIContextMenu, 'Text', 'Set Image Transparency');
            mh.Enable = 'on';
        end

% % % % Functions for changing FOV position

        function resize(obj, newPos)
        % Will resize/reposition fov according to rectangle coordinates
        % newPos.

            % Todo: Should this be a superclass method?

            % Save state of isMovable
            isMovableState = obj.isMovable;
            obj.isMovable = true;

            % Calculate new position and shift of FoV
            oldCenter = obj.center;
            objectSize = newPos(3:4);
            newCenter = newPos(1:2) + objectSize/2;
            shift = newCenter-oldCenter;

            obj.move(shift)

            % Take care of images that are rotated. Depending on the angle,
            % x and y units will flip...
            if mod( obj.orientation.theta, 180 ) > 45
                objectSize = fliplr( newPos(3:4) );
            else
                objectSize = newPos(3:4);
            end

            % Update edge coordinates.
            obj.edge = [ [-1;-1;1;1] * objectSize(1)/2,  ...
                         [1;-1;-1;1] * objectSize(2)/2 ] + obj.center;

% %             h = findobj(obj.guiHandle, 'Tag', 'Fov Outline');
% %             xCoords = obj.edge(:, 1); yCoords = obj.edge(:, 2);
% %             set(h, 'XData', xCoords, 'YData', yCoords)

            obj.rotateBoundary() % Todo: This should be called updateBoundary...
            obj.updateImage()

% %             hImage = findobj(obj.guiHandle, 'Type', 'Image');
% %             hImage.AlphaData = imresize(hImage.AlphaData, fovSize*1000);

            obj.isMovable = isMovableState;
        end

        function setImageAlpha(obj, ~, alphaValue)

            if isempty(obj.image)

                hEdge = findobj(obj.guiHandle, '-regexp', 'Tag', 'Outline');
                hEdge.FaceAlpha = alphaValue;

            else

                if alphaValue == 0
                    alphaValue = 0.01;
                end

                hIm = findobj(obj.guiHandle, '-regexp', 'Tag', 'Image');

                alphaData = hIm.AlphaData;
                alphaData(alphaData ~= 0) = alphaValue;

                hIm.AlphaData = alphaData;
            end
        end
    end

    methods (Access = protected)

        function hParent = initialize(obj, varargin)
        %initialize Set the record from the constructor inputs, and return the parent
        %
        %   hParent = initialize(obj, hParent, record) shows record. When
        %   hParent is the app, the record is in its inventory. When
        %   hParent is an axes, the object only draws the record, and has
        %   no inventory.
        %
        %   hParent = initialize(obj, [hParent], S) sets the properties
        %   from S, a struct of the format of earlier versions or a map
        %   object, which gives the object a record of its own. hParent is
        %   the app, an axes, or not given.

            hParent = [];
            if isa(varargin{1}, 'fovmanager.App') || isa(varargin{1}, 'matlab.graphics.axis.Axes')
                hParent = varargin{1};
                varargin = varargin(2:end);
            end

            source = varargin{1};
            if isa(source, 'fovmanager.model.Record')
                if isempty(hParent)
                    error('fovmanager:mapobject:RecordWithoutParent', ...
                        'A map object shows a record in the app or in an axes.')
                end
                obj.Record = source;
                if isa(hParent, 'fovmanager.App')
                    obj.Inventory = hParent.Inventory;
                end
            else
                obj.fromStruct(source)
            end
        end

        function record = getRecord(obj)
        %getRecord The record of the object, created on first use if there is none
        %
        %   An object built from a struct, or loaded from a file of an
        %   earlier version, gets its record when its first property is
        %   set.

            if isempty(obj.Record)
                [obj.Record, obj.Inventory] = obj.createStandaloneRecord();
            end
            record = obj.Record;
        end

        % The following methods map the data properties to the record. A
        % subclass whose record keeps a property under another name, or
        % does not keep it, overrides them.

        function value = readShape(obj)
            value = char(obj.getRecord().Shape);
        end

        function writeShape(obj, value)
            record = obj.getRecord();
            record.Shape = value;
        end

        function value = readEdge(obj)
            value = obj.getRecord().Outline;
        end

        function writeEdge(obj, value)
            record = obj.getRecord();
            record.Outline = value;
        end

        function value = readImage(obj)
            value = obj.getRecord().Image;
        end

        function writeImage(obj, value)
            record = obj.getRecord();
            record.Image = value;
        end

        function recordOrientation = readOrientation(obj)
            recordOrientation = obj.getRecord().Orientation;
        end

        function writeOrientation(obj, recordOrientation)
            record = obj.getRecord();
            record.Orientation = recordOrientation;
        end

        function [xCoords, yCoords] = getBoundaryCoords(obj)
            xCoords = obj.edge(:, 1); yCoords = obj.edge(:, 2);
        end

% % % % Plot Functions

        function plotBoundary(obj)

            [xCoords, yCoords] = obj.getBoundaryCoords();

            % Plot boundary
            h = patch(obj.guiHandle, xCoords, yCoords, 'b');

            h.LineWidth = obj.boundaryWidth;
            h.EdgeColor = obj.boundaryColor;
            h.FaceAlpha = 0.05;

            h.Tag = [obj.getDisplayName, ' ', 'Outline'];   % boundary/border/edge

            h.PickableParts = 'visible';
            h.HitTest = 'off';

            if obj.orientation.theta ~= 0
                obj.rotateBoundary()
            end
        end

        function hIm = updateImage(obj)

            if isa(obj, 'FoV') % Ugh, it hurts...
                imageName = 'Fov Image';
            else
                imageName = 'Image';
            end

            hIm = findobj(obj.guiHandle, 'Tag', imageName);

            displayIm = fovmanager.mapobject.BaseObject.toTrueColor(obj.image);

            if obj.orientation.isMirroredX
                displayIm = fliplr(displayIm);
            end

            if obj.orientation.isMirroredY
                displayIm = flipud(displayIm);
            end

            imSize = size(displayIm);
            if isa(hIm, 'matlab.graphics.primitive.Image')
                alphaValue = median(hIm.AlphaData(:));
            else
                alphaValue = 0.5;
            end

            alphaData = ones(imSize(1:2)) * alphaValue;

            xCoords = obj.edge(:, 1); yCoords = obj.edge(:, 2);

            if strcmp( obj.shape, 'circle' )
                % Define center coordinates and radius
                x = imSize(2)/2;
                y = imSize(1)/2;
                radius = min(imSize(1:2)/2);

                [xx, yy] = ndgrid((1:imSize(1)) - y, (1:imSize(2)) - x);
                mask = (xx.^2 + yy.^2) > radius^2;
                alphaData(mask) = 0;
            end

            xLims = [min(xCoords), max(xCoords)];
            yLims = [min(yCoords), max(yCoords)];

            if obj.orientation.theta ~= 0

                xExtent = uim.utility.range(xCoords); yExtent = uim.utility.range(yCoords);

                % Make sure image is same aspect ratio as edge coords
                % before rotating it... Otherwise it does not work to set
                % the image x and y-limits as done below.
                imAr = (xExtent/yExtent) / (imSize(2)/imSize(1));
                if imAr~=1 && ~isempty(displayIm)
                    displayIm = imresize(displayIm, [imSize(1), imSize(2)*imAr]);
                    alphaData = imresize(alphaData, [imSize(1), imSize(2)*imAr]);
                end

                % Specify corners coords, start upper left and go ccw
                imCornersX = [-0.5, -0.5, 0.5, 0.5] .* xExtent;
                imCornersY = [-0.5, 0.5, 0.5, -0.5] .* yExtent;

                [theta, rho] = cart2pol(imCornersX, imCornersY);
                theta = theta + deg2rad(obj.orientation.theta);

                [imCornersX, imCornersY] = pol2cart(theta, rho);
                imCornersX = imCornersX + obj.center(1);
                imCornersY = imCornersY + obj.center(2);

                xLims = [min(imCornersX), max(imCornersX)];
                yLims = [min(imCornersY), max(imCornersY)];

                displayIm = imrotate(displayIm, obj.orientation.theta, 'bicubic');
                alphaData = imrotate(alphaData, obj.orientation.theta, 'bicubic');
            end

            if isempty(hIm)
                hIm = image(obj.guiHandle, displayIm, 'XData', xLims, 'YData', yLims); %#ok<CPROP>
                %hIm.Parent = obj.guiHandle;
                hIm.AlphaData = alphaData;
                hIm.Tag = imageName;
                hIm.PickableParts = 'none';
                hIm.HitTest = 'off';
                uistack(hIm, 'down') % Edge should stay on top for visibility

                mTmp = findobj(obj.guiHandle.UIContextMenu, 'Text', sprintf('Show %s', imageName));
                mTmp2 = findobj(obj.guiHandle.UIContextMenu, 'Text', 'Set Image Transparency');

                if ~isempty(mTmp)
                    mTmp.Enable = 'on';
                    mTmp2.Enable = 'on';
                    mTmp.Text = sprintf('Hide %s', imageName);
                end

            else
                hIm.CData = displayIm;

                hIm.XData = xLims;
                hIm.YData = yLims;

                hIm.AlphaData = alphaData;
                hIm.Visible = 'on';
            end

            % Replace context menu text
            mh = findobj(obj.guiHandle.UIContextMenu, 'Text', sprintf('Add %s...', imageName));
            if ~isempty(mh)
                mh.Text = sprintf('Replace %s...', imageName);
            end

            if ~nargout
                clear hIm
            end
        end

        function plotCenterPoint(obj)

            xh = plot(obj.guiHandle, obj.center(1), obj.center(2), '+');
            xh.Color = 'k';
            xh.Visible = 'off';
            xh.Tag = 'CenterPoint';

            uistack(xh, 'top')
        end

        function rotateBoundary(obj)

            boundaryTag = [obj.getDisplayName, ' ', 'Outline'];
            h = findobj(obj.guiHandle, 'Tag', boundaryTag);

            [xCoords, yCoords] = obj.getBoundaryCoords();

            xCoords = xCoords - obj.center(1);
            yCoords = yCoords - obj.center(2);

            [theta, rho] = cart2pol(xCoords, yCoords);
            theta = theta - deg2rad(obj.orientation.theta);
            [xCoords, yCoords] = pol2cart(theta, rho);

            xCoords = xCoords + obj.center(1);
            yCoords = yCoords + obj.center(2);

            h.XData = xCoords;
            h.YData = yCoords;
        end

        function plotInfo(obj)
            rad = uim.utility.range(obj.edge) / 2;

            hTxt = text(obj.guiHandle, obj.center(1), obj.center(2)+rad(2)+0.1, '');

            hTxt.BackgroundColor = 'w';
            hTxt.EdgeColor = ones(1,3)*0.2;
            hTxt.Visible = 'off';
            hTxt.Tag = 'Info Text';
            hTxt.HitTest = 'off';
            hTxt.PickableParts = 'none';

            % Todo: consider a way to get this always on top. I.e should
            % not be part of the fov object, but just an object in
            % fovmanager. Why did I even do it like this...?
        end
    end

    methods (Static, Access = protected)
        function inventory = createStandaloneInventory()
        %createStandaloneInventory An inventory with one subject, for an object without an app
            inventory = fovmanager.Inventory();
            inventory.add(fovmanager.model.Subject("standalone"));
        end

        function trueColorImage = toTrueColor(image)
        %toTrueColor An image with three channels, as image() draws it in color
        %
        %   A grayscale image is repeated across three channels, since
        %   image() would otherwise index the colormap with it.

            trueColorImage = image;
            if ~isempty(image) && ismatrix(image)
                trueColorImage = repmat(image, 1, 1, 3);
            end
        end
    end
end

% Potentially faster update when moving multiple objects, i.e window with fovs
% but should clean up code...

% % % % numChildren = numel(obj.guiHandle.Children);
% % % % classes = cell(numChildren,1);
% % % % for j = 1:numChildren
% % % %     classes{j} = class(obj.guiHandle.Children(j));
% % % % end
% % % % skip = strcmp(classes, 'matlab.graphics.primitive.Group');
% % % %
% % % % tmpH = obj.guiHandle.Children(~skip);
% % % % classes = classes(~skip);
% % % %
% % % %
% % % % isText = strcmp(classes, 'matlab.graphics.primitive.Text');
% % % % if sum(isText) == 1
% % % %     tmpH(isText).Position(1:2) = tmpH(isText).Position(1:2) + shift;
% % % % else
% % % %     oldPos = get(tmpH(isText), 'Position');
% % % %     newPos = cellfun(@(pos) pos + [shift, 0], oldPos, 'uni', 0);
% % % %     set(tmpH(isText), 'Position', newPos);
% % % % end
% % % %
% % % % if sum(~isText)==1
% % % %     tmpH(~isText).XData = tmpH(~isText).XData + shift(1);
% % % %     tmpH(~isText).YData = tmpH(~isText).YData + shift(2);
% % % % else
% % % %     oldXData = get(tmpH(~isText), 'XData');
% % % %     oldYData = get(tmpH(~isText), 'YData');
% % % %     newXData = cellfun(@(xdata) xdata + shift(1), oldXData, 'uni', 0);
% % % %     newYData = cellfun(@(ydata) ydata + shift(2), oldYData, 'uni', 0);
% % % %     set(tmpH(~isText), {'XData'}, newXData, {'YData'}, newYData);
% % % % end
