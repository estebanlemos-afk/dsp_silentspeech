function rec = ejecutarAdquisicionDataset(cfg, ui)
% EJECUTARADQUISICIONDATASET  Graba cfg.duracion s (2 canales, Fs de constantesEMG) sin clasificar.
%   Misma cadena que ejecutarAdquisicionEMG: cuentas -> voltios -> filtro causal por bloques.
%   Si el usuario pulsa STOP (ui.continuar() = false) devuelve [] y descarta todo.
%   rec: limpia, cruda, fs, nombres, meta (struct 1 x nCh con sujeto/palabra/canal/edad/genero)
    K  = constantesEMG();
    sp = cfg.sp;
    fs = K.fs;  nCh = K.nCanales;
    N  = round(cfg.duracion * fs);
    winVis = min(4, cfg.duracion);

    rec = [];
    cruda  = zeros(N, nCh);
    limpia = zeros(N, nCh);
    n = 0;  resto = zeros(0, 1);  est = [];

    ui.progreso(0, cfg.duracion);
    visor = iniciarVisorEnVivo(ui.grid, cellstr(K.canales), winVis);
    drawnow;

    flush(sp);
    guardia = onCleanup(@() cerrarFlujo(sp)); %#ok<NASGU>
    writeline(sp, "START");

    tPlot = tic;  tDato = tic;
    while n < N
        if ~ui.continuar(), return; end
        pause(0.02);
        nb = sp.NumBytesAvailable;
        if nb == 0
            if toc(tDato) > 3
                error('El ESP32 dejó de enviar datos (3 s sin tramas). Revisa el cable y el sketch.');
            end
            drawnow limitrate;
            continue;
        end
        tDato = tic;
        bytes = read(sp, nb, "uint8");
        [cnt, resto] = decodificarBufferEMG([resto; bytes(:)], nCh);
        m = min(size(cnt, 1), N - n);
        if m == 0, drawnow limitrate; continue; end

        v = cnt(1:m, :) * K.vref / (2^K.bitsADC - 1);
        [y, est] = filtroEMGEnLinea(v, est, fs);
        cruda(n+1:n+m, :)  = v;
        limpia(n+1:n+m, :) = y;
        n = n + m;

        if toc(tPlot) > 0.1
            tPlot = tic;
            i1 = max(1, n - round(winVis * fs) + 1);
            refrescarVisorEnVivo(visor, ((i1:n)' - 1) / fs, limpia(i1:n, :), n / fs, winVis);
            ui.progreso(n / fs, cfg.duracion);
        end
        drawnow limitrate;
    end
    ui.progreso(cfg.duracion, cfg.duracion);

    % Señal final de fase cero (filtfilt) desde la cruda; en vivo solo se ve la causal
    limpia = filtroEMGFase0(cruda, fs);

    hora = char(datetime('now', 'Format', 'HHmmss'));
    nombres = cell(1, nCh);
    for c = 1:nCh
        % Este texto es el que se ve en la lista de señales y como título en el visor
        nombres{c} = sprintf('%s - %s - %s (%s)', cfg.id, K.canales(c), cfg.palabra, hora);
        m = struct('sujeto', cfg.id, 'edad', cfg.edad, 'genero', cfg.genero, ...
                   'palabra', cfg.palabra, 'canal', char(K.canales(c)), ...
                   'duracion', cfg.duracion);
        if c == 1, meta = m; else, meta(c) = m; end %#ok<AGROW>
    end
    rec.limpia  = limpia;
    rec.cruda   = cruda;
    rec.fs      = fs;
    rec.nombres = nombres;
    rec.meta    = meta;
end

function cerrarFlujo(sp)
    try
        writeline(sp, "STOP");
        pause(0.15);
        flush(sp);
    catch
    end
end
