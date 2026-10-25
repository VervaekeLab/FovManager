classdef InjectionSpot < fovmanager.mapobject.BaseObject

%     injectionVolume in nanoliters
%     r = nthroot(injectionVolume * 1e6 * 3/(4*pi), 3); r in um.

properties (Constant, Transient)
    virusGDocId = '1te_CKmnTH1naKTsiM0BYB0ivZ7mzZkFBiFj6EELgiqI'
end

properties (Dependent)
    name    % Name of the virus or other substance
    color   % Color shown on the map

    spread  % Radius of the spread in micrometers, or [] if not known
    volume  % Volume in nanoliters, or [] if not known

    depth   % Depth in micrometers, as text, or '' if not known
end

properties (Transient)
   boundaryWidth = 1;
   boundaryColor = 'none';
end

methods

    function obj = InjectionSpot(varargin)
    % Initialize InjectionSpot
    %
    %   InjectionSpot(app, record) shows record, a
    %   fovmanager.model.InjectionSite in the inventory of the app.
    %
    %   InjectionSpot(S) creates an InjectionSpot object from S, a struct
    %   of injection properties of earlier versions, without plotting.

        hParent = obj.initialize(varargin{:});

        if isa(hParent, 'fovmanager.App')
            obj.displayObject(hParent)
        end
    end

    function value = get.name(obj)
        value = char(obj.getRecord().Substance);
    end

    function set.name(obj, value)
        record = obj.getRecord();
        record.Substance = value;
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

    function value = get.spread(obj)
        value = emptyIfNaN(obj.getRecord().SpreadUm);
    end

    function set.spread(obj, value)
        record = obj.getRecord();
        record.SpreadUm = numberOrNaN(value);
    end

    function value = get.volume(obj)
        value = emptyIfNaN(obj.getRecord().VolumeNl);
    end

    function set.volume(obj, value)
        record = obj.getRecord();
        record.VolumeNl = numberOrNaN(value);
    end

    function value = get.depth(obj)
        value = '';
        if ~isnan(obj.getRecord().DepthUm)
            value = num2str(obj.getRecord().DepthUm);
        end
    end

    function set.depth(obj, value)
        record = obj.getRecord();
        record.DepthUm = numberOrNaN(value);
    end

    function displayName = getDisplayName(obj, keyword) %#ok<MANU>

        if nargin < 2; keyword = ''; end

        switch keyword
            case 'class'
                displayName = fovmanager.utility.varname2label(class(obj));
                displayName = strrep(displayName, 'fovmanager.mapobject.', '');
            otherwise
                displayName = 'Injection';
        end
    end

% % Context menu on the gui object in fov manager

    function createContextMenu(obj, fmHandle)

        m = uicontextmenu;

        mitem = uimenu(m, 'Text', 'Set Color');

        alternatives = {'Red', 'Green', 'Blue', 'Yellow'};
        for i = 1:numel(alternatives)
            tmpItem = uimenu(mitem, 'Text', alternatives{i});
            tmpItem.Callback = {@obj.changeColor, alternatives{i}};
        end

        mitem = uimenu(m, 'Text', 'Edit Injection Volume');
        mitem.Callback = {@obj.requestPropertyChange, 'volume'};

        mitem = uimenu(m, 'Text', 'Edit Estimated Spread');
        mitem.Callback = {@obj.requestPropertyChange, 'spread'};

        mitem = uimenu(m, 'Text', 'Edit Injection Depth');
        mitem.Callback = {@obj.requestPropertyChange, 'depth'};

        if obj.isMovable
            mitem = uimenu(m, 'Text', 'Lock Position', 'Separator', 'on');
        else
            mitem = uimenu(m, 'Text', 'Unlock Position', 'Separator', 'on');
        end
        mitem.Callback = @obj.togglePositionLock;

        mitem = uimenu(m, 'Text', 'Delete Injection');
        mitem.Callback = @obj.requestdelete;

        obj.guiHandle.UIContextMenu = m;
    end

    function requestPropertyChange(obj, ~, ~, propertyName)

        requestMsg = sprintf('Enter new value for %s', propertyName);
        answer = inputdlg(requestMsg);
        if isempty(answer); return; end

        if isnan(str2double(answer{1}))
            errordlg(sprintf('The %s must be a number.', propertyName), 'Invalid value')
            return
        end

        switch propertyName
            case 'volume'
                obj.volume = str2double(answer{1});
            case 'depth'
                obj.depth = answer{1};
            case 'spread'
                obj.spread = str2double(answer{1});
                obj.plotBoundary()
        end
    end

% % Plot methods

    function [x, y] = getBoundaryCoordinates(obj)

        % The record keeps NaN for a spread that is not known.
        spreadUm = obj.getRecord().SpreadUm;

        theta = linspace(0,2*pi,200);
        rho = ones(size(theta)) .* (spreadUm/1000);

        [x, y] = pol2cart(theta, rho);

        x(end+1)=x(1);
        y(end+1)=y(1);

        % Transpose to outpot column vectors.
        x = x' + obj.center(1);
        y = y' + obj.center(2);
    end

    function changeColor(obj, ~, ~, color)

        obj.color = lower(color(1));

        hTmp = findobj(obj.guiHandle, 'Tag', 'Injection Spot');
        set(hTmp, 'FaceColor', obj.color)
    end

    function infoText = getInfoText(obj)

        infoText = '';

        if ~isempty(obj.name)
            infoText = sprintf('Virus Name: %s\n', round(obj.name));
        end

        if ~isempty(obj.volume)
            infoText = sprintf('%sVolume: %d nL\n', infoText, obj.volume);
        end

        if ~isempty(obj.depth)
            infoText = sprintf('%sDepth: %sum', infoText, obj.depth);
        end

        if ~isempty(infoText) && isequal(double(infoText(end)), 10) % 10 is the newline character
            infoText = infoText(1:end-1);
        end

%         hTxt.String = infoText;
    end

    function fliplr(obj)
        % not implemented
    end

    function flipud(obj)
        % not implemented
    end

    function rotate(obj)
        % not implemented
    end
end

methods (Access = protected)

    function [record, inventory] = createStandaloneRecord(~)
        inventory = fovmanager.mapobject.BaseObject.createStandaloneInventory();
        record = inventory.add(fovmanager.model.InjectionSite("standalone"));
    end

    % An injection site is drawn as a sphere of the spread around its
    % center, so its record keeps no shape, outline, image or
    % orientation.

    function value = readShape(~)
        value = 'sphere';
    end

    function writeShape(~, ~)
    end

    function value = readEdge(obj)
        [x, y] = obj.getBoundaryCoordinates();
        value = [x, y];
    end

    function writeEdge(~, ~)
    end

    function value = readImage(~)
        value = [];
    end

    function writeImage(~, ~)
    end

    function orientation = readOrientation(~)
        orientation = fovmanager.model.Orientation();
    end

    function writeOrientation(~, ~)
    end

    % Todo: make refresh method.....

    function plotBoundary(obj)

        [x, y] = obj.getBoundaryCoordinates();

        h1 = findobj(obj.guiHandle, 'Tag', 'Injection Outline');

        if isempty(h1)
            h1 = plot(obj.guiHandle, x+obj.center(1), y+obj.center(2), 'k');
            h1.Color = 'none';
            h1.Tag = 'Injection Outline';
        else
            set(h1, 'XData', x+obj.center(1), 'YData', y+obj.center(2))
        end

        % Following requires row vectors where center is subtracted...
        x = transpose(x - obj.center(1));
        y = transpose(y - obj.center(2));

        x = cat(2, x, fliplr(x)*0) + obj.center(1);
        y = cat(2, y, fliplr(y)*0) + obj.center(2);

        alpha = zeros(size(x));
        alpha(ceil(numel(x)/2):end) = 0.8;
        if isempty(obj.color)
            obj.color = 'c';
        end

        h2 = findobj(obj.guiHandle, 'Tag', 'Injection Spot');

        if isempty(h2)
            h2 = patch(obj.guiHandle, x, y, obj.color);
            h2.FaceVertexAlphaData = alpha';
            h2.FaceAlpha = 'interp';
            h2.EdgeColor = 'none';

            h2.Tag = 'Injection Spot';
            h2.PickableParts = 'visible';
            h2.HitTest = 'off';
            uistack(h2, 'top')
        else
            set(h2, 'XData', x, 'YData', y)
        end
    end
end

methods (Static)

    function spread = estimateSpread(volume)
    %estimateSpread Radius in um of a sphere of a volume in nl
        spread = nthroot(volume * 1e6 * 3/(4*pi), 3);
    end

    function virusNames = retrieveVirusNames()
        virusNames = cell(0, 1);
    end

    function answers = requestVirusInfo()
        prompts = {'Enter Number of Injections', ...
            'Enter Name of Virus', ...
            'Enter Volume (nL, can change later)', ...
            'Enter Depth (um, optional)', ...
            'Spread (radius in um, optional)'};
        answers = inputdlg(prompts, "Add Injection Spots", 1, {"", "", "", "", ""});
    end
end
end

function value = emptyIfNaN(value)
% emptyIfNaN - [] for NaN, as the struct of earlier versions held a missing number
    if isnan(value)
        value = [];
    end
end

function value = numberOrNaN(value)
% numberOrNaN - A number given as a number or as text, or NaN for none
%   Earlier versions kept the depth as text. Text that is not a number
%   raises an error, so that the value is not lost without notice.
    if isempty(value)
        value = NaN;
    elseif ischar(value) || isstring(value)
        number = str2double(value);
        if isnan(number)
            error('fovmanager:mapobject:InvalidNumber', '"%s" is not a number.', value)
        end
        value = number;
    else
        value = mean(double(value(:)), 'omitnan');
    end
end
