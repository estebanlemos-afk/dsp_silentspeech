function cfg = dialogoDataset(carpetaPrevia)
% DIALOGODATASET  Diálogo modal para grabar una palabra de un sujeto (2 canales).
%   carpetaPrevia : última carpeta usada (la app la recuerda entre grabaciones).
%   cfg = [] si se cancela. Si se acepta:
%     cfg.sujeto (número), cfg.id ('S01'), cfg.edad, cfg.genero, cfg.palabra,
%     cfg.carpeta, cfg.duracion (s, se cambia en constantesEMG), cfg.com, cfg.fs,
%     cfg.sp (serialport ya conectado)

    K = constantesEMG();
    if nargin < 1 || isempty(carpetaPrevia), carpetaPrevia = pwd; end
    fondo = [0.0706 0.0784 0.0902];
    panel = [0.102 0.1216 0.149];
    campo = [0.19 0.21 0.25];
    texto = [0.92 0.92 0.92];

    cfg = [];  sp = [];  conectado = false;

    fig = uifigure('Name', 'Grabación de dataset', 'Color', fondo, ...
        'Position', [0 0 420 430], 'WindowStyle', 'modal', ...
        'CloseRequestFcn', @(~,~) cancelar());
    movegui(fig, 'center');

    g = uigridlayout(fig, [2 1], 'RowHeight', {'1x', 38}, ...
        'Padding', [12 12 12 12], 'BackgroundColor', fondo);

    pn = uipanel(g, 'Title', 'Sujeto y adquisición', ...
        'BackgroundColor', panel, 'ForegroundColor', texto);
    pn.Layout.Row = 1;
    gI = uigridlayout(pn, [8 2], 'ColumnWidth', {95, '1x'}, ...
        'RowHeight', {28, 28, 28, 28, 28, 28, 30, '1x'}, 'RowSpacing', 8, ...
        'Padding', [10 10 10 10], 'BackgroundColor', panel);

    etiq(gI, 1, 'Sujeto (Nº)');
    efSujeto = uieditfield(gI, 'numeric', 'Limits', [1 99], 'RoundFractionalValues', 'on', ...
        'Value', 1, 'ValueDisplayFormat', 'S%02d', ...
        'BackgroundColor', campo, 'FontColor', texto);
    efSujeto.Layout.Row = 1;  efSujeto.Layout.Column = 2;

    etiq(gI, 2, 'Edad [años]');
    efEdad = uieditfield(gI, 'numeric', 'Limits', [1 120], 'RoundFractionalValues', 'on', ...
        'Value', 25, 'BackgroundColor', campo, 'FontColor', texto);
    efEdad.Layout.Row = 2;  efEdad.Layout.Column = 2;

    etiq(gI, 3, 'Género');
    ddGenero = uidropdown(gI, 'Items', {'Masculino', 'Femenino'}, ...
        'BackgroundColor', campo, 'FontColor', texto);
    ddGenero.Layout.Row = 3;  ddGenero.Layout.Column = 2;

    etiq(gI, 4, 'Palabra');
    ddPalabra = uidropdown(gI, 'Items', cellstr(K.palabras), ...
        'BackgroundColor', campo, 'FontColor', texto);
    ddPalabra.Layout.Row = 4;  ddPalabra.Layout.Column = 2;

    etiq(gI, 5, 'Carpeta');
    gC = uigridlayout(gI, [1 2], 'ColumnWidth', {'1x', 32}, 'ColumnSpacing', 4, ...
        'Padding', [0 0 0 0], 'BackgroundColor', panel);
    gC.Layout.Row = 5;  gC.Layout.Column = 2;
    efCarpeta = uieditfield(gC, 'text', 'Value', carpetaPrevia, ...
        'BackgroundColor', campo, 'FontColor', texto);
    uibutton(gC, 'push', 'Text', '...', 'BackgroundColor', campo, ...
        'FontColor', texto, 'ButtonPushedFcn', @(~,~) elegirCarpeta());

    etiq(gI, 6, 'Puerto COM');
    [puertos, hallados] = listarPuertos();
    ddCom = uidropdown(gI, 'Items', puertos, 'Editable', 'on', ...
        'BackgroundColor', campo, 'FontColor', texto);
    ddCom.Layout.Row = 6;  ddCom.Layout.Column = 2;

    gB = uigridlayout(gI, [1 2], 'Padding', [0 0 0 0], 'ColumnSpacing', 8, ...
        'BackgroundColor', panel);
    gB.Layout.Row = 7;  gB.Layout.Column = [1 2];
    uibutton(gB, 'push', 'Text', 'Actualizar puertos', 'BackgroundColor', campo, ...
        'FontColor', texto, 'ButtonPushedFcn', @(~,~) actualizarPuertos());
    btnCon = uibutton(gB, 'push', 'Text', 'Conectar', 'BackgroundColor', campo, ...
        'FontColor', texto, 'ButtonPushedFcn', @(~,~) alternarConexion());

    lblEstado = uilabel(gI, 'FontColor', [0.95 0.65 0.3], 'WordWrap', 'on');
    lblEstado.Layout.Row = 8;  lblEstado.Layout.Column = [1 2];
    if hallados
        lblEstado.Text = 'Sin conexión';
    else
        lblEstado.Text = 'Sin puertos detectados: escribe el COM a mano.';
    end

    gBot = uigridlayout(g, [1 3], 'ColumnWidth', {'1x', 110, 110}, ...
        'Padding', [0 0 0 0], 'BackgroundColor', fondo);
    gBot.Layout.Row = 2;
    b1 = uibutton(gBot, 'push', 'Text', 'Grabar', 'BackgroundColor', [0.16 0.58 0.36], ...
        'FontColor', [1 1 1], 'ButtonPushedFcn', @(~,~) aceptar());
    b1.Layout.Column = 2;
    b2 = uibutton(gBot, 'push', 'Text', 'Cancelar', 'BackgroundColor', campo, ...
        'FontColor', texto, 'ButtonPushedFcn', @(~,~) cancelar());
    b2.Layout.Column = 3;

    uiwait(fig);
    if isvalid(fig), delete(fig); end

    % ===================== Funciones anidadas =====================
    function etiq(padre, fila, txt)
        lb = uilabel(padre, 'Text', txt, 'FontColor', texto);
        lb.Layout.Row = fila;  lb.Layout.Column = 1;
    end

    function elegirCarpeta()
        ini = efCarpeta.Value;
        if ~isfolder(ini), ini = pwd; end
        d = uigetdir(ini, 'Carpeta donde se guardarán las señales');
        figure(fig);
        if ~isequal(d, 0), efCarpeta.Value = d; end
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
        if conectado
            sp = [];  conectado = false;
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
        if ~conectado
            uialert(fig, 'Conecta con el Arduino antes de continuar.', 'Sin conexión');
            return;
        end
        carpeta = strtrim(efCarpeta.Value);
        if isempty(carpeta)
            uialert(fig, 'Indica la carpeta donde se guardarán las señales.', 'Dato requerido');
            return;
        end
        if ~isfolder(carpeta)
            [ok, msg] = mkdir(carpeta);
            if ~ok
                uialert(fig, msg, 'No se pudo crear la carpeta');
                return;
            end
        end
        cfg = struct( ...
            'sujeto',  efSujeto.Value, ...
            'id',      sprintf('S%02d', efSujeto.Value), ...
            'edad',    efEdad.Value, ...
            'genero',  ddGenero.Value, ...
            'palabra', ddPalabra.Value, ...
            'carpeta', carpeta, ...
            'duracion', K.duracionPalabra, ...
            'com',     char(strtrim(ddCom.Value)), ...
            'fs',      K.fs, ...
            'sp',      sp);
        uiresume(fig);
    end

    function cancelar()
        cfg = [];
        sp = [];  conectado = false;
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
