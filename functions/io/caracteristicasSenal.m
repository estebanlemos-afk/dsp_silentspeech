function c = caracteristicasSenal(x, fs)
% CARACTERISTICASSENAL  Características típicas de sEMG (dominio tiempo y frecuencia) de TODA la señal.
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
        [~, ip] = max(P);
        c.pf  = f(ip);                              % frecuencia pico
        bl = f >= 20  & f < 120;                    % banda baja
        bh = f >= 120 & f <= 450;                   % banda alta
        if any(bl) && any(bh)
            c.bpr = log10((sum(P(bl)) + 1e-30) / (sum(P(bh)) + 1e-30));   % razón de potencia baja/alta
        else
            c.bpr = NaN;
        end
    else
        c.mnf = NaN;  c.mdf = NaN;  c.pf = NaN;  c.bpr = NaN;
    end
end
