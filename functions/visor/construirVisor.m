function visor = construirVisor(gl, sen)
% CONSTRUIRVISOR  Crea un eje (plot) por cada señal visible dentro del grid layout "gl".
%   Solo se llama cuando cambia el conjunto de señales visibles.
    n = numel(sen);
    gl.RowHeight   = repmat({'1x'}, 1, n);
    gl.ColumnWidth = {'1x'};
    visor.ejes   = cell(1, n);
    visor.lineas = cell(1, n);
    fondo = [0.102 0.1216 0.149];
    gris  = [0.75 0.75 0.75];

    for k = 1:n
        s  = sen(k);
        ax = uiaxes(gl);
        ax.Layout.Row = k;  ax.Layout.Column = 1;

        % IMPORTANTE: graficar primero (resetea propiedades) y dar estilo después
        ln = plot(ax, NaN, NaN, 'LineWidth', 1, 'Marker', 'none', 'MarkerSize', 3);

        disableDefaultInteractivity(ax);
        ax.Interactions = dataTipInteraction;      % clic = lee (t, amplitud)
        try ax.Toolbar.Visible = 'off'; catch, end
        ax.Color = fondo;  ax.XColor = gris;  ax.YColor = gris;
        ax.GridColor = [1 1 1];  ax.GridAlpha = 0.15;
        ax.FontSize = 10;  ax.Box = 'on';
        grid(ax, 'on');
        tit = regexprep(s.nombre, '\s*\(\d{6}\)\s*$', '');   % sin la hora de grabación
        title(ax, tit, ...
            'FontSize', 10, 'Interpreter', 'none', 'Color', [0.9 0.9 0.9]);
        if k == n, xlabel(ax, 'Tiempo [s]', 'Color', gris); end

        % Rango en Y calculado una sola vez: [centro, semi-rango]
        lo = min(s.x);  hi = max(s.x);
        if lo == hi, lo = lo - 1;  hi = hi + 1; end
        c0 = (lo + hi) / 2;
        ax.UserData = [c0, (hi - lo) / 2 * 1.1];

        visor.ejes{k}   = ax;
        visor.lineas{k} = ln;
    end
end