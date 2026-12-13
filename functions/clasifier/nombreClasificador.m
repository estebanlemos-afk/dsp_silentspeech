function txt = nombreClasificador(c)
% NOMBRECLASIFICADOR  Texto legible del clasificador (en vez del id interno "mindist").
    nombres = struct('euclidean', 'Euclidiana', 'cityblock', 'Manhattan', 'cosine', 'Coseno');
    switch c.tipo
        case 'mindist'
            txt = sprintf('Mínima distancia (%s)', nombres.(c.distancia));
        case 'bayes'
            txt = 'Bayes';
        case 'knn'
            txt = sprintf('kNN (k = %d, %s)', c.k, nombres.(c.distancia));
        otherwise
            txt = c.tipo;
    end
end
