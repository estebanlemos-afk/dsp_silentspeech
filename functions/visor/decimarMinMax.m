function [td, yd] = decimarMinMax(t, y, maxPts)
% DECIMARMINMAX  Reduce a ~maxPts puntos conservando el mín y máx de cada bloque.
    t = t(:);  y = y(:);
    n = numel(y);
    if n <= maxPts, td = t;  yd = y;  return; end
    nb = floor(maxPts / 2);
    L  = floor(n / nb);
    Y  = reshape(y(1:nb*L), L, nb);
    [~, imin] = min(Y, [], 1);
    [~, imax] = max(Y, [], 1);
    base = (0:nb-1) * L;
    idx  = reshape([base + min(imin, imax); base + max(imin, imax)], [], 1);
    td = t(idx);  yd = y(idx);
end
