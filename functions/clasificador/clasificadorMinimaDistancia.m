function [movimiento, distancias, caracteristicas] = clasificadorMinimaDistancia(modelo, seg, metrica)
% CLASIFICADORMINIMADISTANCIA
% Clasifica una ventana EMG de 400 x 2 usando centroides entrenados.
% metrica: 'cityblock' (Manhattan), 'euclidean' o 'cosine'.

    if nargin < 3 || isempty(metrica)
        metrica = 'cityblock';
    end

    requeridos = {'mu','sigma','centroides','clases'};
    for k = 1:numel(requeridos)
        if ~isfield(modelo,requeridos{k})
            error('El modelo no contiene el campo %s.',requeridos{k});
        end
    end

    permitidas = {'cityblock','euclidean','cosine'};
    if ~any(strcmpi(metrica,permitidas))
        error('Distancia no valida. Use cityblock, euclidean o cosine.');
    end

    caracteristicas = extraerCaracteristicasVentanaEMG(seg);
    xz = (caracteristicas-modelo.mu)./modelo.sigma;
    distancias = pdist2(xz,modelo.centroides,lower(metrica));
    distancias(~isfinite(distancias)) = Inf;

    [~,idx] = min(distancias,[],2);
    clases = string(modelo.clases(:));
    movimiento = char(clases(idx));
end
