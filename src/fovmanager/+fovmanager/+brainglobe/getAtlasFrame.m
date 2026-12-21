function frame = getAtlasFrame(atlasFolder, options)
%GETATLASFRAME Return the map frame of a downloaded BrainGlobe atlas
%
%   frame = fovmanager.brainglobe.getAtlasFrame(atlasFolder) reads the
%   metadata of the unpacked BrainGlobe atlas in atlasFolder and returns
%   how its volume is read and placed on the map, as a struct with the
%   fields
%
%       step         - Stride with which the volume is read.
%       resolutionMm - Voxel size after the stride, in mm.
%       bregmaVoxel  - Bregma as [AP, DV, ML] in 0-based voxels after the
%                      stride.
%       sourceInfo   - Atlas name, version, citation, resolution, volume
%                      shape, bregma and where bregma comes from.
%
%   fovmanager.brainglobe.buildDorsalMap and buildDepthVolume use the same
%   frame, so a map and its depth volume line up.
%
%   Name-value arguments:
%       BregmaUm           - Bregma as [AP, DV, ML] in micrometres from the
%                            first voxel. By default the position known for
%                            the atlas (fovmanager.brainglobe.getBregmaAnchor),
%                            or else the centre of the volume.
%       TargetResolutionUm - Read the volume with a stride so that a voxel
%                            is at least this large. Default 25; 0 reads
%                            every voxel.
%
%   Only atlases in BrainGlobe's "asr" orientation are supported.

    arguments
        atlasFolder (1,1) string {mustBeFolder}
        options.BregmaUm (1,3) double = NaN(1, 3)
        options.TargetResolutionUm (1,1) double {mustBeNonnegative} = 25
    end

    metadata = jsondecode(fileread(fullfile(atlasFolder, "metadata.json")));
    if ~strcmpi(metadata.orientation, "asr")
        error("fovmanager:brainglobe:UnsupportedOrientation", ...
            "The atlas in ""%s"" is in ""%s"" orientation. Only ""asr"" atlases " + ...
            "can be shown as a dorsal map.", atlasFolder, metadata.orientation)
    end

    resolutionUm = metadata.resolution(1);
    step = max(1, floor(options.TargetResolutionUm / resolutionUm));
    atlasName = string(metadata.name) + "_" + num2str(resolutionUm) + "um";

    % metadata.shape is [AP, DV, ML]; a strided read keeps every step-th voxel.
    shapeUm = reshape(metadata.shape, 1, 3) * resolutionUm;
    volumeShape = ceil(reshape(metadata.shape, 1, 3) / step);

    if all(~isnan(options.BregmaUm))
        bregmaUm = options.BregmaUm;
        bregmaIsKnown = true;
        bregmaSource = "Given";
    else
        [bregmaUm, bregmaSource] = fovmanager.brainglobe.getBregmaAnchor(atlasName);
        bregmaIsKnown = ~isempty(bregmaUm);
        if ~bregmaIsKnown
            bregmaUm = [shapeUm(1) / 2, 0, shapeUm(3) / 2];
            bregmaSource = "Centre of the atlas volume; bregma is not known for this atlas";
        end
    end

    % Divided by the voxel size in micrometres, so that a bregma given as a
    % whole number of voxels stays exact.
    frame.step = step;
    frame.resolutionMm = resolutionUm * step / 1000;
    frame.bregmaVoxel = bregmaUm / (resolutionUm * step);
    frame.sourceInfo = struct( ...
        "atlas", char(atlasName), ...
        "source", "BrainGlobe atlas API", ...
        "citation", string(metadata.citation), ...
        "version", string(metadata.version), ...
        "resolutionMm", frame.resolutionMm, ...
        "volumeShape", volumeShape, ...
        "bregmaUm", bregmaUm, ...
        "bregmaIsKnown", bregmaIsKnown, ...
        "bregmaSource", bregmaSource, ...
        "bregmaVoxel0Based", struct("AP", frame.bregmaVoxel(1), ...
            "DV", frame.bregmaVoxel(2), "ML", frame.bregmaVoxel(3)), ...
        "orientation", "asr");
end
