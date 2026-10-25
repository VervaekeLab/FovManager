classdef Annotation < fovmanager.mapobject.BaseObject

    % What style should this thing be, and how should style be applied?
    % Local methods, abstract properties?
    %
    % Should be possible to add image to an annotation. Then image can be
    % added without first adding a window, and then a fov.

    properties (Dependent)
        name   % Text shown for the annotation
        color  % Color of the outline
    end

    properties
        radius % Half the width and height of the outline, in micrometers
    end

    properties (Transient)
        boundaryWidth = 2;
        boundaryColor = 'k'
    end

    methods

        function obj = Annotation(varargin)
        % Initialize Annotation
        %
        %   Annotation(app, record) shows record, a
        %   fovmanager.model.Annotation in the inventory of the app.
        %
        %   Annotation(S) creates an Annotation object from S, a struct of
        %   annotation properties of earlier versions or an annotation
        %   saved as an object, without plotting.

            hParent = obj.initialize(varargin{:});

            obj.boundaryColor = obj.color;

            if isempty(obj.radius) && ~isempty(obj.edge)
                obj.radius = uim.utility.range(obj.edge) / 2 * 1000;
            end

            [x, y] = obj.getBoundaryCoords();
            obj.edge = [x, y];

            if isa(hParent, 'fovmanager.App')
                obj.displayObject(hParent)
                setLineStyle(obj)

                if obj.Record.AlwaysShow
                    obj.guiHandle.UserData.isPersistent = true;
                    hMenuItem = findobj(obj.guiHandle.UIContextMenu, 'Text', 'Always Show');
                    hMenuItem.Text = 'Show on Selection';
                end
            end
        end

        function value = get.name(obj)
            value = char(obj.getRecord().Name);
        end

        function set.name(obj, value)
            record = obj.getRecord();
            record.Name = value;
        end

        function value = get.color(obj)
            value = obj.getRecord().Color;
            if isstring(value)
                value = char(value);
            end
        end

        function set.color(obj, value)
            record = obj.getRecord();
            record.Color = value;
        end

        function infoText = getInfoText(obj)

            infoText = '';

            if ~isempty(obj.name)
                infoText = sprintf('%s', obj.name);
            end
        end

        function createContextMenu(obj, fmHandle)

            m = uicontextmenu;

            if ~isempty(obj.image)
                mitem = uimenu(m, 'Text', 'Replace Image...');
            else
                mitem = uimenu(m, 'Text', 'Add Image...');
            end
            mitem.Callback = @(src, event) obj.addImage();

            mitem = uimenu(m, 'Text', 'Set Image Transparency');
            mitem.Callback = @fmHandle.showTransparencySlider;
            if isempty(obj.image); mitem.Enable = 'off'; end

            mitem = uimenu(m, 'Text', 'Set Color');

            alternatives = {'Red', 'Green', 'Blue', 'Yellow'};
            for i = 1:numel(alternatives)
                tmpItem = uimenu(mitem, 'Text', alternatives{i});
                tmpItem.Callback = {@obj.changeColor, alternatives{i}};
            end

            mitem = uimenu(m, 'Text', 'Always Show');
            mitem.Callback = @obj.togglePersistentState;

            if obj.isMovable
                mitem = uimenu(m, 'Text', 'Lock Position', 'Separator', 'on');
            else
                mitem = uimenu(m, 'Text', 'Unlock Position', 'Separator', 'on');
            end

            mitem.Callback = @obj.togglePositionLock;

            mitem = uimenu(m, 'Text', 'Resize Annotation');
            mitem.Callback = @fmHandle.startResizeFov;

            mitem = uimenu(m, 'Text', 'Delete Annotation', 'Separator', 'on');
            mitem.Callback = @obj.requestdelete;

            obj.guiHandle.UIContextMenu = m;
        end

        function changeColor(obj, ~, ~, color)

            obj.color = lower(color(1));
            obj.boundaryColor = obj.color;
            hTmp = findobj(obj.guiHandle, 'Tag', 'Map Annotation Outline');
            set(hTmp, 'EdgeColor', obj.color)
        end

        function setLineStyle(obj)
            hTmp = findobj(obj.guiHandle, 'Tag', 'Map Annotation Outline');
            set(hTmp, 'LineStyle', '-')
        end

        function addImage(obj)
            addImage@fovmanager.mapobject.BaseObject(obj)

            % Resize annotation to fit with image aspectRatio.
            imageSize = size(obj.image);
            imageAr = imageSize(2) / imageSize(1);

            obj.radius = [1, 1/imageAr] .* obj.radius;
            [xCoords, yCoords] = obj.getBoundaryCoords('resetEdge', true);
            newPos = [min(xCoords), min(yCoords), uim.utility.range(xCoords), uim.utility.range(yCoords)];
            obj.resize(newPos);
            obj.updateImage();
        end

        function resize(obj, newPos)

            resize@fovmanager.mapobject.BaseObject(obj, newPos);

            % Update edge coordinates. Omg, ffs...
            [xCoords, yCoords] = obj.getBoundaryCoords();

            % Radius is in micrometer, so multiply with 1000
            obj.radius = [uim.utility.range(xCoords)/2, uim.utility.range(yCoords)/2] * 1000;
        end

        function togglePersistentState(obj, src, ~)

            switch src.Text
                case 'Always Show'
                    obj.guiHandle.UserData.isPersistent = true;
                    obj.Record.AlwaysShow = true;
                    src.Text = 'Show on Selection';
                    uistack(obj.guiHandle, 'top')

                case 'Show on Selection'
                    obj.guiHandle.UserData.isPersistent = false;
                    obj.Record.AlwaysShow = false;
                    src.Text = 'Always Show';
            end
        end
    end

    methods (Access = protected)

        function [record, inventory] = createStandaloneRecord(~)
            inventory = fovmanager.mapobject.BaseObject.createStandaloneInventory();
            record = inventory.add(fovmanager.model.Annotation("standalone"));
        end

        function [x, y] = getBoundaryCoords(obj, varargin)

            % resetEdge is a temporary solution I hope. Sometimes, the edge
            % should be recalculated from the radius/size property. %Todo:
            % Should implement something more general across all objects...

            opt = struct('resetEdge', false);
            opt = uim.utility.parseNameValue(opt, varargin{:});

            if opt.resetEdge
                obj.edge = [];
            end

            % The radius is in micrometers, and map coordinates in mm.
            if isempty(obj.edge)
                radiusMapCoords = obj.radius / 1000;
            else
                radiusMapCoords = uim.utility.range(obj.edge) / 2;
            end

            outline = fovmanager.mapobject.Annotation.createOutline(obj.shape, obj.center, radiusMapCoords);
            x = outline(:, 1);
            y = outline(:, 2);
            obj.edge = outline;
        end
    end

    methods (Static)

        function outline = createOutline(shape, center, radius)
        %createOutline Outline of an annotation, in mm
        %
        %   outline = createOutline(shape, center, radius) returns the
        %   vertices, an N-by-2 array of (x, y), of an annotation of the
        %   shape centered on center. radius is in mm: the radius of a
        %   circle, disk or sphere, for which the mean of two values is
        %   used, or half the width and height of a rectangle.

            switch shape

                case {'circle', 'disk', 'sphere'}
                    theta = linspace(0,2*pi,200);
                    rho = ones(size(theta)) .* mean(radius);

                    [x, y] = pol2cart(theta, rho);

                    x(end+1)=x(1);
                    y(end+1)=y(1);

                    % Transpose to outpot column vectors.
                    x = x' + center(1);
                    y = y' + center(2);
                case 'rectangle'
                    if isscalar(radius)
                        radius = repmat(radius, 1, 2);
                    end

                    x = center(1) + [-1;-1;1;1] .* (radius(1));
                    y = center(2) + [1;-1;-1;1] .* (radius(2));

                otherwise
                    error('fovmanager:mapobject:UnknownAnnotationShape', ...
                        'The annotation shape "%s" is not one of the shapes getShapes returns.', shape)
            end

            outline = [x, y];
        end

        function S = interactiveDialog()

            shapes = fovmanager.mapobject.Annotation.getShapes();

            S = struct('name', '', 'shape_', {shapes.Alternatives}, ...
                'shape', shapes.Selection, 'color', 'k', 'radius', 0);
            S = tools.editStruct(S);
        end

        function shapes = getShapes()

            % Todo: implement point
%             availableShapes = {'circle', 'disk', 'sphere'};

            availableShapes = {'rectangle', 'circle', 'disk', 'sphere'};

            shapes = struct('Alternatives', {availableShapes}, ...
                            'Selection', 'circle');
        end
    end
end
