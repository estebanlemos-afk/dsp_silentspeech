
function k = constantesEMG()
% CONSTANTESEMG  Parametros fijos del sistema EMG.

    k.fs             = 2000;
    k.baud           = 230400;
    k.nCanales       = 2;
    k.canales        = ["Canal A", "Canal B"];
    k.esperaReinicio = 2;
    k.bitsADC        = 12;
    k.vref           = 3.3;

    % Segmentacion
    k.ventanaSeg = 0.2;
    k.solapePct  = 50;

    % Secuencia experimental fija
    k.secuencia.movimiento = [ ...
        "Reposo"
        "Puno"
        "Reposo"
        "Flexion"
        "Reposo"
        "Extension"
        "Reposo"];

    k.secuencia.inicio = [0; 3; 6; 8; 11; 13; 16];
    k.secuencia.fin    = [3; 6; 8; 11; 13; 16; 19];

    k.duracionSecuencia = 19;
end
