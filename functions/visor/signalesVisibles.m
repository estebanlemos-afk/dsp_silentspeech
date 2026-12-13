function v = signalesVisibles(sel, n, filas)
% SIGNALESVISIBLES  Decide qué señales se ven a la vez (máx. "filas").
%   - Si hay entre 2 y "filas" señales seleccionadas -> se comparan esas.
%   - Si no -> se muestra la "página" que contiene la última seleccionada.
    if n == 0, v = []; return; end
    sel = unique(sel(sel >= 1 & sel <= n));
    if numel(sel) >= 2 && numel(sel) <= filas
        v = sel;  return;
    end
    if isempty(sel), ref = 1; else, ref = sel(end); end
    pag = ceil(ref / filas);
    v = (pag-1)*filas + 1 : min(pag*filas, n);
end
