function cfg = dialogoGrabacion()
% DIALOGOGRABACION  Diálogo modal previo a la grabación en vivo.
%   Izquierda: participante, duración total, puerto COM y conexión con el Arduino.
%   Derecha:   clasificador (mínima distancia / Bayes / kNN) con parámetros dinámicos.
%
%   cfg = [] si se cancela. Si se acepta:
%     cfg.participante  struct(nombre, edad, genero)
%     cfg.duracion      s
%     cfg.com, cfg.fs   puerto y Fs (2 kHz)
%     cfg.sp            serialport ya conectado (PING + FS verificados)
%     cfg.clasificador  struct(tipo, distancia, k)  [distancia solo mindist, k solo knn]

    K     = constantesEMG();
    def   = configClasificadorDefault();
    fondo = [0.0706 0.0784 0.0902];
    panel = [0.102 0.1216 0.149];
    campo = [0.19 0.21 0.25];
    texto = [0.92 0.92 0.92];

    cfg = [];  sp = [];  conectado = false;

    fig = uifigure('Name', 'Nueva grabación', 'Color', fondo, ...
        'Position', [0 0 700 400], 'WindowStyle', 'modal', ...
        'CloseRequestFcn', @(~,~) cancelar());
    movegui(fig, 'center');

    g = uigridlayout(fig, [2 2], 'RowHeight', {'1x', 38}, 'ColumnWidth', {'1x', '1x'}, ...
        'Padding', [12 12 12 12], 'BackgroundColor', fondo);

    % ------------------------- Panel izquierdo -------------------------
    pIzq = uipanel(g, 'Title', 'Participante y adquisición', ...
        'BackgroundColor', panel, 'ForegroundColor', texto);
    pIzq.Layout.Row = 1;  pIzq.Layout.Column = 1;
    gI = uigridlayout(pIzq, [8 2], 'ColumnWidth', {95, '1x'}, ...
        'RowHeight', {28, 28, 28, 28, 28, 30, 40, '1x'}, 'RowSpacing', 8, ...
        'Padding', [10 10 10 10], 'BackgroundColor', panel);

    etiq(gI, 1, 1, 'Nombre');
    efNombre = uieditfield(gI, 'text', 'BackgroundColor', campo, 'FontColor', texto);
    efNombre.Layout.Row = 1;  efNombre.Layout.Column = 2;

    etiq(gI, 2, 1, 'Edad [años]');
    efEdad = uieditfield(gI, 'numeric', 'Limits', [1 120], 'RoundFractionalValues', 'on', ...
        'Value', 25, 'BackgroundColor', campo, 'FontColor', texto);
    efEdad.Layout.Row = 2;  efEdad.Layout.Column = 2;

    etiq(gI, 3, 1, 'Género');
    ddGenero = uidropdown(gI, 'Items', {'Masculino', 'Femenino'}, ...
        'BackgroundColor', campo, 'FontColor', texto);
    ddGenero.Layout.Row = 3;  ddGenero.Layout.Column = 2;

    etiq(gI, 4, 1, 'Duración [s]');
    efDur = uieditfield(gI, 'numeric', 'Limits', [1 3600], 'Value', 15, ...
        'BackgroundColor', campo, 'FontColor', texto);
    efDur.Layout.Row = 4;  efDur.Layout.Column = 2;

    etiq(gI, 5, 1, 'Puerto COM');
    [puertos, hallados] = listarPuertos();
    ddCom = uidropdown(gI, 'Items', puertos, 'Editable', 'on', ...
        'BackgroundColor', campo, 'FontColor', texto);
    ddCom.Layout.Row = 5;  ddCom.Layout.Column = 2;

    gB = uigridlayout(gI, [1 2], 'Padding', [0 0 0 0], 'ColumnSpacing', 8, ...
        'BackgroundColor', panel);
    gB.Layout.Row = 6;  gB.Layout.Column = [1 2];
    uibutton(gB, 'push', 'Text', 'Actualizar puertos', 'BackgroundColor', campo, ...
        'FontColor', texto, 'ButtonPushedFcn', @(~,~) actualizarPuertos());
    btnCon = uibutton(gB, 'push', 'Text', 'Conectar', 'BackgroundColor', campo, ...
        'FontColor', texto, 'ButtonPushedFcn', @(~,~) alternarConexion());

    lblEstado = uilabel(gI, 'Text', '', 'FontColor', [0.95 0.65 0.3], 'WordWrap', 'on');
    lblEstado.Layout.Row = 7;  lblEstado.Layout.Column = [1 2];
    if hallados
        lblEstado.Text = 'Sin conexión';
    else
        lblEstado.Text = 'Sin puertos detectados: escribe el COM a mano.';
    end

    % ------------------------- Panel derecho -------------------------
    pDer = uipanel(g, 'Title', 'Clasificador', ...
        'BackgroundColor', panel, 'ForegroundColor', texto);
    pDer.Layout.Row = 1;  pDer.Layout.Column = 2;
    gD = uigridlayout(pDer, [5 1], 'RowHeight', {22, 28, 62, 62, '1x'}, 'RowSpacing', 8, ...
    'Padding', [10 10 10 10], 'BackgroundColor', panel);

    lb = uilabel(gD, 'Text', 'Tipo de clasificador', 'FontColor', texto);
    lb.Layout.Row = 1;
    ddTipo = uidropdown(gD, 'Items', {'Mínima distancia', 'Bayes', 'kNN'}, ...
        'ItemsData', {'mindist', 'bayes', 'knn'}, 'Value', def.tipo, ...
        'BackgroundColor', campo, 'FontColor', texto, ...
        'ValueChangedFcn', @(~,~) actualizarParametros());
    ddTipo.Layout.Row = 2;

    % Parámetros: dos paneles en la MISMA celda; solo uno visible a la vez
    pDist = uipanel(gD, 'BorderType', 'none', 'BackgroundColor', panel);
    pDist.Layout.Row = 3;
    gP1 = uigridlayout(pDist, [2 1], 'RowHeight', {22, 28}, 'RowSpacing', 8, ...
        'Padding', [0 0 0 0], 'BackgroundColor', panel);
    uilabel(gP1, 'Text', 'Distancia', 'FontColor', texto);
    ddDist = uidropdown(gP1, 'Items', {'Euclidiana', 'Manhattan', 'Coseno'}, ...
        'ItemsData', {'euclidean', 'cityblock', 'cosine'}, 'Value', def.distancia, ...
        'BackgroundColor', campo, 'FontColor', texto);

    pK = uipanel(gD, 'BorderType', 'none', 'BackgroundColor', panel);
    pK.Layout.Row = 4;
    gP2 = uigridlayout(pK, [2 1], 'RowHeight', {22, 28}, 'RowSpacing', 8, ...
        'Padding', [0 0 0 0], 'BackgroundColor', panel);
    uilabel(gP2, 'Text', 'Vecinos (k)', 'FontColor', texto);
    efK = uieditfield(gP2, 'numeric', 'Limits', [1 99], 'RoundFractionalValues', 'on', ...
        'Value', def.k, 'BackgroundColor', campo, 'FontColor', texto);

    actualizarParametros();

    % ------------------------- Botones inferiores -------------------------
    gBot = uigridlayout(g, [1 3], 'ColumnWidth', {'1x', 110, 110}, ...
        'Padding', [0 0 0 0], 'BackgroundColor', fondo);
    gBot.Layout.Row = 2;  gBot.Layout.Column = [1 2];
    b1 = uibutton(gBot, 'push', 'Text', 'Aceptar', 'BackgroundColor', [0.16 0.58 0.36], ...
        'FontColor', [1 1 1], 'ButtonPushedFcn', @(~,~) aceptar());
    b1.Layout.Column = 2;
    b2 = uibutton(gBot, 'push', 'Text', 'Cancelar', 'BackgroundColor', campo, ...
        'FontColor', texto, 'ButtonPushedFcn', @(~,~) cancelar());
    b2.Layout.Column = 3;

    uiwait(fig);
    if isvalid(fig), delete(fig); end

    % ===================== Funciones anidadas =====================
    function lb = etiq(padre, fila, col, txt)
        lb = uilabel(padre, 'Text', txt, 'FontColor', texto);
        lb.Layout.Row = fila;  lb.Layout.Column = col;
    end

    function actualizarParametros()
        tipo = ddTipo.Value;
        pDist.Visible = matlab.lang.OnOffSwitchState(any(strcmp(tipo, {'mindist', 'knn'})));
        pK.Visible    = matlab.lang.OnOffSwitchState(strcmp(tipo, 'knn'));
        % Bayes: no tiene parámetros, no se muestra nada
    end

    function actualizarPuertos()
        if conectado, return; end
        [p, ok] = listarPuertos();
        ddCom.Items = p;
        ddCom.Value = p{1};
        if ok
            lblEstado.Text = 'Sin conexión';
        else
            lblEstado.Text = 'Sin puertos detectados: escribe el COM a mano.';
        end
    end

    function alternarConexion()
        if conectado                      % desconectar
            sp = [];  conectado = false;  % al soltar el objeto se cierra el puerto
            btnCon.Text = 'Conectar';
            ddCom.Enable = 'on';
            lblEstado.Text = 'Sin conexión';
            lblEstado.FontColor = [0.95 0.65 0.3];
            return;
        end
        com = char(strtrim(ddCom.Value));
        btnCon.Enable = 'off';
        lblEstado.FontColor = [0.95 0.65 0.3];
        lblEstado.Text = 'Conectando...';
        drawnow;
        try
            sp = conectarArduino(com);
            conectado = true;
            btnCon.Text = 'Desconectar';
            ddCom.Enable = 'off';
            lblEstado.FontColor = [0.4 0.85 0.5];
            lblEstado.Text = sprintf('Conectado a %s | Fs = %d Hz', com, K.fs);
        catch ME
            sp = [];  conectado = false;
            lblEstado.Text = 'Sin conexión';
            uialert(fig, ME.message, 'Error de conexión');
        end
        btnCon.Enable = 'on';
    end

    function aceptar()
        nombre = strtrim(efNombre.Value);
        if isempty(nombre)
            uialert(fig, 'Ingresa el nombre del participante.', 'Dato requerido');
            return;
        end
        if ~conectado
            uialert(fig, 'Conecta con el Arduino antes de continuar.', 'Sin conexión');
            return;
        end
        clasif = struct('tipo', ddTipo.Value, 'distancia', '', 'k', []);
        switch ddTipo.Value
            case 'mindist', clasif.distancia = ddDist.Value;
            case 'knn',     clasif.distancia = ddDist.Value;  clasif.k = efK.Value;
        end
        cfg = struct( ...
            'participante', struct('nombre', nombre, 'edad', efEdad.Value, ...
                                   'genero', ddGenero.Value), ...
            'duracion', efDur.Value, ...
            'com', char(strtrim(ddCom.Value)), ...
            'fs', K.fs, ...
            'sp', sp, ...
            'clasificador', clasif);
        uiresume(fig);
    end

    function cancelar()
        cfg = [];
        sp = [];  conectado = false;      % cierra el puerto si se había abierto
        uiresume(fig);
    end
end

function [p, hallados] = listarPuertos()
    try
        l = serialportlist("available");
    catch
        l = strings(0);
    end
    hallados = ~isempty(l);
    if hallados, p = cellstr(l(:)'); else, p = {'COM3'}; end
end
