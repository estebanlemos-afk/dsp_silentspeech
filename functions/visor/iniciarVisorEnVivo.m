function visor = iniciarVisorEnVivo(gl, nombres, ventana)
% INICIARVISORENVIVO  Crea un eje (plot) por canal para la grabación.
    delete(gl.Children);
    n = numel(nombres);
    gl.RowHeight   = repmat({'1x'}, 1, n);
    gl.ColumnWidth = {'1x'};
    visor.ejes   = cell(1, n);
    visor.lineas = cell(1, n);
    fondo = [0.102 0.1216 0.149];
    gris  = [0.75 0.75 0.75];
    for k = 1:n
        ax = uiaxes(gl);
        ax.Layout.Row = k;  ax.Layout.Column = 1;
        ln = plot(ax, NaN, NaN, 'LineWidth', 0.75);
        disableDefaultInteractivity(ax);
        try ax.Toolbar.Visible = 'off'; catch, end
        ax.Color = fondo;  ax.XColor = gris;  ax.YColor = gris;
        ax.GridColor = [1 1 1];  ax.GridAlpha = 0.15;
        ax.FontSize = 10;  ax.Box = 'on';
        grid(ax, 'on');
        ax.YLim = [-1 1] * 1e-3; 
        ax.XLim = [0 ventana];
        title(ax, sprintf('%s [V]', nombres{k}), 'FontSize', 10, ...
            'Interpreter', 'none', 'Color', [0.9 0.9 0.9]);
        if k == n, xlabel(ax, 'Tiempo [s]', 'Color', gris); end
        visor.ejes{k}   = ax;
        visor.lineas{k} = ln;
    end
end