function sp = conectarArduino(com)
% CONECTARARDUINO  Abre el puerto serie, comprueba el enlace (PING) y fija Fs = 2 kHz.
%   Devuelve un objeto serialport listo para recibir tramas. Lanza error si falla.
    K  = constantesEMG();
    sp = serialport(com, K.baud, 'Timeout', 1);
    try
        configureTerminator(sp, 'LF');
        pause(K.esperaReinicio);                 % el ESP32 se reinicia al abrir el puerto
        flush(sp);
        pedirRespuesta(sp, 'PING', 'PONG');
        pedirRespuesta(sp, sprintf('FS,%d', K.fs), sprintf('OK,FS,%d', K.fs));
    catch ME
        clear sp
        error('No se pudo comunicar con el Arduino en %s: %s', com, ME.message);
    end
end

function pedirRespuesta(sp, cmd, esperado)
    ws = warning('off', 'serialport:serialport:ReadWarning');
    restaurar = onCleanup(@() warning(ws));
    for intento = 1:3
        flush(sp);
        writeline(sp, cmd);
        t0 = tic;
        while toc(t0) < 1.5
            lin = readline(sp);
            if ~isempty(lin) && strcmp(strtrim(lin), esperado), return; end
        end
    end
    error('Sin respuesta "%s" al comando %s.', esperado, cmd);
end
