function k = constantesEMG()
% CONSTANTESEMG  Parámetros fijos del sistema (una sola fuente de verdad).
%   Deben coincidir con el sketch del ESP32 (EMG_ESP32_2kHz.ino).
    k.fs             = 2000;                      % Hz, fija en hardware y software
    k.baud           = 230400;                    % baudios del puerto serie
    k.nCanales       = 2;                         % AD8232 x2
    k.canales        = ["Canal A", "Canal B"];
    k.esperaReinicio = 2;                         % s: el ESP32 se reinicia al abrir el puerto
    k.bitsADC        = 12;
    k.vref           = 3.3;                       % V, rango con atenuación 11 dB
    k.ventanaSeg     = 0.2;                       % s, ventana de segmentación (rectangular)
    k.solapePct      = 50;                        % % de traslape entre ventanas
end
