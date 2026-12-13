function esc = dialogoEscalaADC(nombre, nCanales)
% Pregunta resolución y rango del ADC. esc = [] si se cancela.
%   esc.conocida = true  -> esc.bits, esc.vref
%   esc.conocida = false -> se normaliza a 0-1
    K   = constantesEMG();
    esc = [];
    fondo = [0.0706 0.0784 0.0902];  campo = [0.19 0.21 0.25];  texto = [0.92 0.92 0.92];

    fig = uifigure('Name', 'Escala de los datos', 'Color', fondo, ...
        'Position', [0 0 400 260], 'WindowStyle', 'modal', 'CloseRequestFcn', @(~,~) cancelar());
    movegui(fig, 'center');
    g = uigridlayout(fig, [5 2], 'RowHeight', {60, 28, 28, '1x', 32}, ...
        'ColumnWidth', {130, '1x'}, 'Padding', [14 14 14 14], 'RowSpacing', 8, ...
        'BackgroundColor', fondo);

    lb = uilabel(g, 'WordWrap', 'on', 'FontColor', texto, 'Text', sprintf( ...
        '"%s": %d canal(es) parecen cuentas ADC (enteros). Indica la resolución y el rango para pasarlos a voltios.', ...
        nombre, nCanales));
    lb.Layout.Row = 1;  lb.Layout.Column = [1 2];

    l1 = uilabel(g, 'Text', 'Resolución', 'FontColor', texto);
    l1.Layout.Row = 2;  l1.Layout.Column = 1;
    ddBits = uidropdown(g, 'Items', {'8 bits', '10 bits', '12 bits', '14 bits', '16 bits', '24 bits', 'No la conozco'}, ...
        'ItemsData', [8 10 12 14 16 24 0], 'Value', K.bitsADC, ...
        'BackgroundColor', campo, 'FontColor', texto, 'ValueChangedFcn', @(~,~) alCambiar());
    ddBits.Layout.Row = 2;  ddBits.Layout.Column = 2;

    l2 = uilabel(g, 'Text', 'Rango Vref [V]', 'FontColor', texto);
    l2.Layout.Row = 3;  l2.Layout.Column = 1;
    efV = uieditfield(g, 'numeric', 'Limits', [0 Inf], 'LowerLimitInclusive', 'off', ...
        'Value', K.vref, 'BackgroundColor', campo, 'FontColor', texto);
    efV.Layout.Row = 3;  efV.Layout.Column = 2;

    nota = uilabel(g, 'WordWrap', 'on', 'FontColor', [0.95 0.65 0.3], 'Text', '');
    nota.Layout.Row = 4;  nota.Layout.Column = [1 2];

    gB = uigridlayout(g, [1 3], 'ColumnWidth', {'1x', 100, 100}, 'Padding', [0 0 0 0], ...
        'BackgroundColor', fondo);
    gB.Layout.Row = 5;  gB.Layout.Column = [1 2];
    b1 = uibutton(gB, 'push', 'Text', 'Aceptar', 'BackgroundColor', [0.16 0.58 0.36], ...
        'FontColor', [1 1 1], 'ButtonPushedFcn', @(~,~) aceptar());
    b1.Layout.Column = 2;
    b2 = uibutton(gB, 'push', 'Text', 'Cancelar', 'BackgroundColor', campo, ...
        'FontColor', texto, 'ButtonPushedFcn', @(~,~) cancelar());
    b2.Layout.Column = 3;

    uiwait(fig);
    if isvalid(fig), delete(fig); end

    function alCambiar()
        desconocida = ddBits.Value == 0;
        efV.Enable = matlab.lang.OnOffSwitchState(~desconocida);
        if desconocida
            nota.Text = 'Se normalizará cada canal a 0-1 (la amplitud no tendrá unidades reales).';
        else
            nota.Text = '';
        end
    end

    function aceptar()
        esc = struct('conocida', ddBits.Value > 0, 'bits', ddBits.Value, 'vref', efV.Value);
        uiresume(fig);
    end

    function cancelar()
        esc = [];
        uiresume(fig);
    end
end