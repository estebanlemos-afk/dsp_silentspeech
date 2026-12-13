function cfg = dialogoClasificador(def, modelos)
% DIALOGOCLASIFICADOR  Elige clasificador, distancia y k para el botón "classify".
%   def     : cfg previo (configClasificadorDefault)      modelos : struct(mindist, bayes, knn)
%   cfg = [] si se cancela; si no, struct(tipo, distancia, k) igual que cfg.clasificador.
    fondo = [0.0706 0.0784 0.0902];  campo = [0.19 0.21 0.25];  texto = [0.92 0.92 0.92];
    cfg = [];
    d0 = configClasificadorDefault();                 % cfg previo de Bayes trae distancia '' y k []
    if isempty(def.distancia), def.distancia = d0.distancia; end
    if isempty(def.k),         def.k         = d0.k;         end
    datos   = {'mindist', 'bayes', 'knn'};
    nombres = {'Mínima distancia', 'Bayes', 'kNN'};
    for i = 1:3
        if isempty(modelos.(datos{i})), nombres{i} = [nombres{i} ' (sin modelo)']; end
    end

    fig = uifigure('Name', 'Clasificar señales', 'Color', fondo, 'Position', [0 0 340 290], ...
        'WindowStyle', 'modal', 'CloseRequestFcn', @(~,~) cancelar());
    movegui(fig, 'center');
    g = uigridlayout(fig, [7 1], 'RowHeight', {22, 28, 22, 28, 22, 28, 34}, 'RowSpacing', 6, ...
        'Padding', [14 14 14 14], 'BackgroundColor', fondo);

    uilabel(g, 'Text', 'Clasificador', 'FontColor', texto);
    ddTipo = uidropdown(g, 'Items', nombres, 'ItemsData', datos, 'Value', def.tipo, ...
        'BackgroundColor', campo, 'FontColor', texto, 'ValueChangedFcn', @(~,~) visibilidad());
    lbDist = uilabel(g, 'Text', 'Distancia', 'FontColor', texto);
    ddDist = uidropdown(g, 'Items', {'Euclidiana', 'Manhattan', 'Coseno'}, ...
        'ItemsData', {'euclidean', 'cityblock', 'cosine'}, 'Value', def.distancia, ...
        'BackgroundColor', campo, 'FontColor', texto);
    lbK = uilabel(g, 'Text', 'Vecinos (k)', 'FontColor', texto);
    efK = uieditfield(g, 'numeric', 'Limits', [1 99], 'RoundFractionalValues', 'on', ...
        'Value', def.k, 'BackgroundColor', campo, 'FontColor', texto);

    gB = uigridlayout(g, [1 3], 'ColumnWidth', {'1x', 100, 100}, 'Padding', [0 0 0 0], 'BackgroundColor', fondo);
    b1 = uibutton(gB, 'push', 'Text', 'Clasificar', 'BackgroundColor', [0.16 0.58 0.36], ...
        'FontColor', [1 1 1], 'ButtonPushedFcn', @(~,~) aceptar());
    b1.Layout.Column = 2;
    b2 = uibutton(gB, 'push', 'Text', 'Cancelar', 'BackgroundColor', campo, ...
        'FontColor', texto, 'ButtonPushedFcn', @(~,~) cancelar());
    b2.Layout.Column = 3;
    visibilidad();

    uiwait(fig);
    if isvalid(fig), delete(fig); end

    function visibilidad()
        t = ddTipo.Value;
        set([lbDist ddDist], 'Visible', matlab.lang.OnOffSwitchState(any(strcmp(t, {'mindist', 'knn'}))));
        set([lbK efK],       'Visible', matlab.lang.OnOffSwitchState(strcmp(t, 'knn')));
    end

    function aceptar()
        t = ddTipo.Value;
        cfg = struct('tipo', t, 'distancia', '', 'k', []);
        if any(strcmp(t, {'mindist', 'knn'})), cfg.distancia = ddDist.Value; end
        if strcmp(t, 'knn'), cfg.k = efK.Value; end
        uiresume(fig);
    end

    function cancelar()
        cfg = [];
        uiresume(fig);
    end
end