function [y, est] = filtroEMGEnLinea(x, est, fs)
% FILTROEMGENLINEA  Limpieza causal por bloques: quita offset -> pasa-banda -> notch.
%   x   : M x C (voltios)           est : [] en la primera llamada (se conserva entre bloques)
%   y   : M x C limpia SIN normalizar
%   El offset se estima con el primer bloque; los filtros conservan su estado entre bloques,
%   así la salida es continua aunque los datos lleguen en trozos.
    [M, C] = size(x);
    if isempty(est)
        est.sos    = disenarSOSEMG(fs);
        est.z      = zeros(2, size(est.sos, 1), C);
        est.offset = mean(x(1:min(M, 200), :), 1);
    end
    y = x - est.offset;
    for s = 1:size(est.sos, 1)
        [y, zs] = filter(est.sos(s,1:3), est.sos(s,4:6), y, squeeze(est.z(:,s,:)));
        est.z(:,s,:) = reshape(zs, 2, 1, C);
    end
end
