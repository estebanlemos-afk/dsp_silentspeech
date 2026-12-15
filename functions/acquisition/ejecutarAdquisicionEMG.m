function rec = ejecutarAdquisicionEMG(cfg, ui)
% EJECUTARADQUISICIONEMG  Graba cfg.duracion s desde el ESP32 (2 kHz, 2 canales).
%   - Muestra en vivo SOLO la señal limpia y normalizada.
%   - Guarda la señal limpia SIN normalizar (rec.limpia) y la cruda en voltios (rec.cruda).
%   - Segmenta en ventanas rectangulares de 200 ms con 50 % de traslape y llama al clasificador.
%   - Si el usuario pulsa STOP (ui.continuar() = false) devuelve [] y descarta todo.
%
%   ui: struct de function handles -> grid, progreso(t,total), continuar(), segmento(txt), limpiarMov()
K   = constantesEMG();
sp  = cfg.sp;
fs  = K.fs;  nCh = K.nCanales;
N   = round(cfg.duracion * fs);                  % muestras por canal
L   = round(K.ventanaSeg * fs);                  % 400 muestras = 200 ms
H   = max(1, round(L * (1 - K.solapePct / 100)));% 200 muestras de salto (50 %)
winVis = 4;                                      % segundos visibles en vivo
if isfield(cfg, 'modelo'), modelo = cfg.modelo; else, modelo = []; end

rec = [];
cruda  = zeros(N, nCh);                          % voltios sin procesar
limpia = zeros(N, nCh);                          % voltios, sin offset y filtrada (sin normalizar)
n = 0; nSeg = 0;

nVentanas = floor((N - L) / H) + 1;
etiquetas = cell(nVentanas, 1);
predicciones = strings(nVentanas, 1);
etiquetasReales = strings(nVentanas, 1);

tiemposInicio = zeros(nVentanas, 1);
tiemposFin = zeros(nVentanas, 1);
resto = zeros(0, 1);
est = [];

% Modelos sin clase Reposo/Silence (p. ej. palabras): la actividad la decide el VAD y se vota por palabra
usaVad = isstruct(modelo) && isfield(modelo, 'modelo') && EMGClasif.usaVad(modelo.modelo);
if usaVad
    vst   = vadIniciar();
    votos = zeros(2, numel(modelo.modelo.clases));   % fila 1: suma de puntajes, fila 2: votos
end

ui.limpiarMov();
ui.progreso(0, cfg.duracion);
visor = iniciarVisorEnVivo(ui.grid, cellstr(K.canales), winVis);
drawnow;

flush(sp);
guardia = onCleanup(@() cerrarFlujo(sp));        % STOP al terminar, abortar o fallar
writeline(sp, "START");

tPlot = tic;  tDato = tic;
while n < N
    if ~ui.continuar()
        ui.limpiarMov();
        return;                                  % cancelado: todo se descarta
    end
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

    v = cnt(1:m, :) * K.vref / (2^K.bitsADC - 1);        % cuentas -> voltios
    [y, est] = filtroEMGEnLinea(v, est, fs);
    cruda(n+1:n+m, :)  = v;
    limpia(n+1:n+m, :) = y;
    n = n + m;

    % Segmentación: ventana rectangular (un corte directo de la señal limpia)
    while n >= nSeg * H + L
        i1 = nSeg * H + 1;
        i2 = i1 + L - 1;
        seg = limpia(i1:i2, :);
        nSeg = nSeg + 1;
        % Tiempos de la ventana
        ti = (nSeg - 1) * H / fs;
        tf = ti + L / fs;
        tiemposInicio(nSeg) = ti;
        tiemposFin(nSeg) = tf;
        % Clasificacion independiente
        if usaVad
            [mov, vst, votos] = EMGClasif.pasoEnVivo(modelo.modelo, cfg.clasificador, seg, vst, votos);
        else
            mov = string(clasificarSegmento(modelo, seg, cfg.clasificador));
        end
        predicciones(nSeg) = EMGClasif.normalizar(mov);
        % Determinar etiqueta real segun la secuencia fija
        idxPrograma = find( ...
            ti >= K.secuencia.inicio & ...
            tf <= K.secuencia.fin, 1);

        if isempty(idxPrograma)
            real = "Transicion";
        else
            real = K.secuencia.movimiento(idxPrograma);
        end

        etiquetasReales(nSeg) = real;

        % Historial de predicciones
        etiquetas{nSeg, 1} = sprintf( ...
            'Ventana %d: %s', nSeg, char(mov));

        % Mostrar solamente el movimiento detectado
        txt = upper(char(EMGClasif.visible(mov)));

        ui.segmento(txt);
    end

    if toc(tPlot) > 0.1
        tPlot = tic;
        i1 = max(1, n - round(winVis * fs) + 1);
        refrescarVisorEnVivo(visor, ((i1:n)' - 1) / fs, limpia(i1:n, :), n / fs, winVis);
        ui.progreso(n / fs, cfg.duracion);
    end
    drawnow limitrate;                           % deja pasar el clic en STOP
end
ui.progreso(cfg.duracion, cfg.duracion);

% Señal final de FASE CERO (filtfilt) desde la cruda: es la que se guarda, se ve y se clasifica offline.
% (En vivo se usa el filtro causal por bloques, que es lo único posible en tiempo real.)
limpia = filtroEMGFase0(cruda, fs);

hora   = char(datetime('now', 'Format', 'HHmmss'));   % hora de fin de la grabación (distingue grabaciones repetidas)
id     = cfg.participante.nombre;                      % 'S01'
reales = etiquetasReales(1:nSeg);
nombres = cell(1, nCh);
for c = 1:nCh
    nombres{c} = sprintf('%s - %s - %s (%s)', id, K.canales(c), cfg.actividad, hora);
    m = struct('sujeto', id, 'nombre', id, 'edad', cfg.participante.edad, ...
        'genero', cfg.participante.genero, 'palabra', cfg.actividad, ...
        'canal', char(K.canales(c)), 'duracion', cfg.duracion, ...
        'clasificador', cfg.clasificador, 'etiquetasReales', {reales}, ...
        'secuencia', K.secuencia);
    if c == 1, meta = m; else, meta(c) = m; end %#ok<AGROW>
end
rec.limpia    = limpia;
rec.cruda     = cruda;
rec.fs        = fs;
rec.nombres   = nombres;
rec.segmentos = etiquetas(1:nSeg);
rec.predicciones = predicciones(1:nSeg);
rec.etiquetasReales = reales;
rec.tiemposInicio = tiemposInicio(1:nSeg);
rec.tiemposFin = tiemposFin(1:nSeg);
rec.meta      = meta;
end

function cerrarFlujo(sp)
try
    writeline(sp, "STOP");
    pause(0.15);
    flush(sp);
catch
end
end