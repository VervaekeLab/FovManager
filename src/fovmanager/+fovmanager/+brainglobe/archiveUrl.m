function url = archiveUrl(relativePath)
%ARCHIVEURL Build a download URL for a file in the BrainGlobe atlas archive
%
%   url = fovmanager.brainglobe.archiveUrl(relativePath) returns the full
%   URL of a file stored in the BrainGlobe atlas archive on GIN.
%
%   Input:
%       relativePath - Path of the file relative to the archive root, for
%                      example "last_versions.conf" or
%                      "allen_mouse_100um_v1.2.tar.gz".
%
%   Output:
%       url          - Full URL as a string scalar.

    arguments
        relativePath (1,1) string
    end

    % The BrainGlobe atlases are published as a GIN repository. The "raw"
    % endpoint serves file contents directly rather than the web view.
    baseUrl = "https://gin.g-node.org/BrainGlobe/atlases/raw/master";

    url = baseUrl + "/" + relativePath;
end
