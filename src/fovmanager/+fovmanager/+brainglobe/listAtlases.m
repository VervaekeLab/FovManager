function atlasTable = listAtlases()
%LISTATLASES List the brain atlases available from the BrainGlobe archive
%
%   atlasTable = fovmanager.brainglobe.listAtlases() returns a table with
%   the variables Name and Version, describing every atlas published in the
%   BrainGlobe atlas archive.
%
%   The list is read from the archive's "last_versions.conf" file, an
%   INI-style file whose [atlases] section maps each atlas name to its most
%   recent version, for example "allen_mouse_100um = 1.2".
%
%   Requires an internet connection.
%
%   See also fovmanager.brainglobe.downloadAtlas

    configUrl = fovmanager.brainglobe.archiveUrl("last_versions.conf");

    options = weboptions("ContentType", "text", "Timeout", 30);
    configText = webread(configUrl, options);

    lines = strtrim(splitlines(string(configText)));

    % Keep "name = version" entries, skipping section headers, comments and
    % blank lines.
    isEntry = contains(lines, "=") ...
        & ~startsWith(lines, ["#", ";", "["]);
    entries = lines(isEntry);

    if isempty(entries)
        error("fovmanager:brainglobe:NoAtlasesFound", ...
            "No atlas entries were found in the BrainGlobe version file. " + ...
            "Check the connection to %s.", configUrl)
    end

    % extractBefore/extractAfter split on the first "=" only, which keeps
    % the parsing safe if a value ever contains the delimiter.
    names = strtrim(extractBefore(entries, "="));
    versions = strtrim(extractAfter(entries, "="));

    atlasTable = table(names, versions, VariableNames=["Name", "Version"]);
    atlasTable = sortrows(atlasTable, "Name");
end
