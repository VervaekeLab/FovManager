classdef RecordEventData < event.EventData
%RecordEventData - Event data naming the record an inventory event is about
%
%   See also fovmanager.Inventory

    properties (SetAccess = immutable)
        Record  % The fovmanager.model.Record that was added or removed
    end

    methods
        function obj = RecordEventData(record)
            obj.Record = record;
        end
    end
end
