function c = caracteristicasSenal(x, fs)
% CARACTERISTICASSENAL  Características típicas de sEMG (dominio tiempo y frecuencia).
    x = x(:);
    N = numel(x);
    c.N        = N;
    c.duracion = N / fs;
    c.min      = min(x);
    c.max      = max(x);
    c.media    = mean(x);
    c.rms      = sqrt(mean(x.^2));
    c.mav      = mean(abs(x));
    c.wl       = sum(abs(diff(x)));                 % longitud de forma de onda
    c.zc       = sum(x(1:end-1) .* x(2:end) < 0);   % cruces por cero

    P = abs(fft(x - mean(x))).^2;
    K = floor(N/2) + 1;
    P = P(1:K);
    f = (0:K-1)' * fs / N;
    if sum(P) > 0
        c.mnf = sum(f .* P) / sum(P);               % frecuencia media
        cp    = cumsum(P);
        c.mdf = f(find(cp >= cp(end)/2, 1));        % frecuencia mediana
    else
        c.mnf = NaN;  c.mdf = NaN;
    end
end
