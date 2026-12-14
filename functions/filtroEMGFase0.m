function y = filtroEMGFase0(x, fs)
% FILTROEMGFASE0  Quita offset + pasa-banda 20-450 Hz + notch 60 Hz SIN desfase (fase cero).
%   x : N x C (voltios)  ->  y : N x C
%   Usa filtfilt (filtra hacia adelante y hacia atrás): el retardo de un pasada se cancela con el de la otra.
%   Solo sirve con la señal completa (offline). Es el mismo SOS de disenarSOSEMG.
%   Costo: 2 pasadas del mismo filtro (milisegundos para 19 s a 2 kHz). Efecto colateral conocido:
%   la respuesta en magnitud se aplica dos veces (-6 dB en los cortes en vez de -3 dB, notch más profundo).
    x = double(x);
    sos = disenarSOSEMG(fs);
    if size(x, 1) < 6 * size(sos, 1) + 10                 % señal demasiado corta para filtfilt
        y = filtroEMGEnLinea(x, [], fs);
        return;
    end
    g = ones(size(sos, 1) + 1, 1);                         % la ganancia ya viene dentro del SOS
    y = filtfilt(sos, g, x - mean(x, 1));
end
