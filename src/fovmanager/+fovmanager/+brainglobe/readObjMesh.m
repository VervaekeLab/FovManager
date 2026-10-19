function [vertices, faces] = readObjMesh(filePath)
%READOBJMESH Read vertices and triangular faces from a Wavefront OBJ file
%
%   [vertices, faces] = fovmanager.brainglobe.readObjMesh(filePath) reads
%   the surface mesh stored in an OBJ file.
%
%   Outputs:
%       vertices - N-by-3 matrix of vertex coordinates.
%       faces    - M-by-3 matrix of 1-based vertex indices, suitable for
%                  passing directly to patch.
%
%   Only the "v" (vertex) and "f" (face) records are read. Vertex normals
%   and texture coordinates are ignored, because patch recomputes normals
%   for lighting anyway. This keeps the reader free of any toolbox
%   dependency, unlike readSurfaceMesh.
%
%   The BrainGlobe meshes are fully triangulated, so a non-triangular face
%   is treated as an error rather than being silently reinterpreted.

    arguments
        filePath (1,1) string {mustBeFile}
    end

    lines = string(splitlines(fileread(filePath)));

    % Records are identified by a leading keyword followed by whitespace.
    vertexLines = lines(startsWith(lines, "v "));
    faceLines = lines(startsWith(lines, "f "));

    if isempty(vertexLines) || isempty(faceLines)
        error("fovmanager:brainglobe:EmptyMesh", ...
            "The file '%s' contains no vertex or face records.", filePath)
    end

    % sscanf over the whole block is far faster than parsing line by line.
    vertexText = join(extractAfter(vertexLines, 1), newline);
    vertices = reshape(sscanf(vertexText, "%f"), 3, []).';

    % Each whitespace run separates two fields, so a triangle ("f a b c")
    % has exactly three runs. Checking per line catches a mesh of quads,
    % which a check on the total index count would let through whenever the
    % total happened to be divisible by three.
    verticesPerFace = count(strtrim(faceLines), whitespacePattern);

    if any(verticesPerFace ~= 3)
        error("fovmanager:brainglobe:NonTriangularMesh", ...
            "The file '%s' contains faces that are not triangles. " + ...
            "Triangulate the mesh before reading it.", filePath)
    end

    % A face vertex may be written as "v", "v/vt", "v//vn" or "v/vt/vn".
    % Only the vertex index is needed, so drop everything from the first
    % slash of each entry onwards.
    faceText = join(extractAfter(faceLines, 1), newline);
    faceText = regexprep(faceText, "/\S*", "");

    faces = reshape(sscanf(faceText, "%d"), 3, []).';
end
