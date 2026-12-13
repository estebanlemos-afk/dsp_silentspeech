function f = extraerCaracteristicasVentanaEMG(seg)
% EXTRAERCARACTERISTICASVENTANAEMG
% Extrae 8 caracteristicas: RMS, MAV, WL y ZC de cada canal.
% Entrada: seg de 400 muestras x 2 canales, ya filtrada y en voltios.
% Salida: vector fila 1 x 8.

    seg = double(seg);
    if size(seg,2) ~= 2
        error('La ventana debe contener exactamente dos canales.');
    end
    if size(seg,1) ~= 400
        error('La ventana debe contener 400 muestras (200 ms a 2000 Hz).');
    end
    if any(~isfinite(seg(:)))
        error('La ventana contiene valores no finitos.');
    end

    f = zeros(1,8);
    for c = 1:2
        x = seg(:,c);
        base = (c-1)*4;
        f(base+1) = sqrt(mean(x.^2));
        f(base+2) = mean(abs(x));
        f(base+3) = sum(abs(diff(x)));
        f(base+4) = sum(x(1:end-1).*x(2:end) < 0);
    end
end
