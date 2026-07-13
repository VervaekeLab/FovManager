function label = varname2label(name)
%VARNAME2LABEL Convert a qualified MATLAB identifier into a display label.

    arguments
        name (1,1) string
    end

    parts = split(name, ".");
    label = regexprep(parts(end), "([a-z])([A-Z])", "$1 $2");
end
