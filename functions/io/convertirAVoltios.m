function V = convertirAVoltios(X, esc)
% Cuentas ADC -> voltios (o 0-1 si la escala es desconocida).
    V = X;
    for k = 1:size(X, 2)
        x = X(:, k);
        if esc.conocida
            if min(x, [], 'omitnan') < 0          % con signo: rango +-Vref
                V(:, k) = x * esc.vref / 2^(esc.bits - 1);
            else                                  % sin signo: 0..Vref
                V(:, k) = x * esc.vref / (2^esc.bits - 1);
            end
        else
            a = min(x, [], 'omitnan');  b = max(x, [], 'omitnan');
            V(:, k) = (x - a) / max(b - a, eps);
        end
    end
end