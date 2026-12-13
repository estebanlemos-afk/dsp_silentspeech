function [limpia, cruda, fs] = procesarSenalImportada(X, fs, fsDestino, remuestrear)
% X en voltios (N x C). Devuelve la señal limpia (sin offset, pasa-banda + notch)
% y la "cruda" (voltios, ya remuestreada si se pidió).
    X = double(X);
    X(isinf(X)) = NaN;
    for k = 1:size(X, 2)
        if all(isnan(X(:, k)))
            error('El canal %d no contiene datos válidos.', k);
        end
        X(:, k) = fillmissing(X(:, k), 'linear', 'EndValues', 'nearest');
    end

    if remuestrear && abs(fs - fsDestino) > 0.5
        [p, q] = rat(fsDestino / fs, 1e-6);
        m = mean(X, 1);
        X = resample(X - m, p, q) + m;        % filtro anti-alias incluido
        fs = fsDestino;
    end

    cruda  = X;
    limpia = filtroEMGEnLinea(X - mean(X, 1), [], fs);   % mismo filtro que la grabación en vivo
end