function c = configClasificadorDefault()
% CONFIGCLASIFICADORDEFAULT  Clasificador por defecto si el usuario no elige otro.
%   tipo:      'mindist' | 'bayes' | 'knn'
%   distancia: 'euclidean' | 'cityblock' | 'cosine'   (solo mindist)
%   k:         número de vecinos                        (solo knn)
    c = struct('tipo', 'mindist', 'distancia', 'euclidean', 'k', 5);
end
