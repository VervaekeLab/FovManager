classdef AtlasCoordinateTransform
%AtlasCoordinateTransform Convert between map-mm and CCF voxel coordinates.
%
%   Owns every conversion between the app's bregma-relative millimeter frame
%   and a BrainGlobe "asr" atlas voxel space, so the sign and axis
%   conventions live in exactly one place.
%
%   Coordinate conventions
%   ----------------------
%   Map point (bregma-relative mm): [x, y] or [x, y, z]
%       x : mediolateral, increases toward the left hemisphere (matches how
%           the dorsal map is generated), bregma at 0.
%       y : anteroposterior, increases toward anterior, bregma at 0.
%       z : dorsoventral depth, increases ventrally (into the brain), 0 at
%           the bregma dorsoventral level. Optional; defaults to 0.
%
%   Voxel (0-based): [ap, dv, ml], matching the "asr" axis order
%   (AP x DV x ML) of the BrainGlobe annotation volume.
%
%   All conversions are affine; voxels are returned as fractional values
%   (the caller rounds when indexing a volume).

    properties (SetAccess = immutable)
        ResolutionMm (1,1) double            % Isotropic voxel size in mm
        BregmaVoxel (1,3) double             % [ap, dv, ml] bregma, 0-based
        VolumeShape (1,3) double             % [ap, dv, ml] voxels, or NaNs
    end

    methods
        function obj = AtlasCoordinateTransform(resolutionMm, bregmaVoxel, options)
            arguments
                resolutionMm (1,1) double {mustBePositive}
                bregmaVoxel (1,3) double
                options.VolumeShape (1,3) double = [NaN NaN NaN]
            end
            obj.ResolutionMm = resolutionMm;
            obj.BregmaVoxel = bregmaVoxel;
            obj.VolumeShape = options.VolumeShape;
        end

        function voxel = mapToVoxel(obj, mapPoint)
        %mapToVoxel Convert a bregma-relative map point to an [ap dv ml] voxel.
            arguments
                obj
                mapPoint (1,:) double {mustBeMapPoint}
            end

            x = mapPoint(1);
            y = mapPoint(2);
            if numel(mapPoint) >= 3
                z = mapPoint(3);
            else
                z = 0;
            end

            ap = obj.BregmaVoxel(1) - y / obj.ResolutionMm;
            dv = obj.BregmaVoxel(2) + z / obj.ResolutionMm;
            ml = obj.BregmaVoxel(3) + x / obj.ResolutionMm;
            voxel = [ap, dv, ml];
        end

        function mapPoint = voxelToMap(obj, voxel)
        %voxelToMap Convert an [ap dv ml] voxel to a bregma-relative [x y z].
            arguments
                obj
                voxel (1,3) double
            end

            x = (voxel(3) - obj.BregmaVoxel(3)) * obj.ResolutionMm;
            y = (obj.BregmaVoxel(1) - voxel(1)) * obj.ResolutionMm;
            z = (voxel(2) - obj.BregmaVoxel(2)) * obj.ResolutionMm;
            mapPoint = [x, y, z];
        end

        function tf = isVoxelInBounds(obj, voxel)
        %isVoxelInBounds True if the [ap dv ml] voxel is inside the volume.
            arguments
                obj
                voxel (1,3) double
            end

            if any(isnan(obj.VolumeShape))
                error("fovmanager:atlas:VolumeShapeUnknown", ...
                    "VolumeShape was not provided to this transform.")
            end
            tf = all(voxel >= 0) && all(voxel <= obj.VolumeShape - 1);
        end
    end
end

function mustBeMapPoint(value)
    if ~(numel(value) == 2 || numel(value) == 3)
        error("fovmanager:atlas:InvalidMapPoint", ...
            "A map point must have 2 or 3 elements ([x y] or [x y z]).")
    end
end
