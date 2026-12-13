function mostrarResultado(grid, R)
% MOSTRARRESULTADO
% Porcentaje de acierto + matriz de confusion con TODAS las celdas pintadas
% (incluye las de clases sin muestras reales, que se muestran en 0).

    delete(grid.Children);

    fondo = [0.102 0.1216 0.149];
    texto = [0.9 0.9 0.9];

    grid.RowHeight = {65, '1x'};
    grid.ColumnWidth = {'1x'};
    grid.Padding = [12 8 12 8];
    grid.RowSpacing = 5;
    grid.BackgroundColor = fondo;

    % ---------------- Porcentaje de acierto ----------------
    if isnan(R.exactitud)
        mensaje = 'Sin etiquetas reales';
        color = [0.95 0.65 0.3];
    else
        mensaje = sprintf('Exito: %.1f %%', 100 * R.exactitud);
        if R.exactitud >= 0.85
            color = [0.4 0.85 0.5];
        elseif R.exactitud >= 0.70
            color = [0.95 0.65 0.3];
        else
            color = [0.9 0.4 0.4];
        end
    end

    lb = uilabel(grid, 'Text', mensaje, 'FontSize', 24, 'FontWeight', 'bold', ...
        'FontColor', color, 'HorizontalAlignment', 'center', 'VerticalAlignment', 'center');
    lb.Layout.Row = 1;
    lb.Layout.Column = 1;

    % ---------------- Matriz de confusion ----------------
    ax = uiaxes(grid);
    ax.Layout.Row = 2;
    ax.Layout.Column = 1;
    dibujarMatriz(ax, R.C, cellstr(R.clasesVisibles), fondo, texto);
end

function dibujarMatriz(ax, C, nom, fondo, texto)
% Cada celda: cuadro de color (verde = diagonal, rojo = error) con la cantidad y el % de su fila.
% La intensidad del color depende del % de la fila real; una celda en 0 queda en gris oscuro, nunca negra.
    K = size(C, 1);
    soporte = sum(C, 2);

    base        = [0.13 0.15 0.19];
    sinMuestras = [0.20 0.22 0.27];
    verde       = [0.16 0.62 0.38];
    rojo        = [0.85 0.30 0.30];

    hold(ax, 'on');
    for i = 1:K
        for j = 1:K
            n = C(i, j);
            if soporte(i) == 0
                col = sinMuestras;
                pct = '-';
            else
                f = n / soporte(i);
                if n == 0, t = 0; else, t = 0.2 + 0.8 * f; end
                if i == j, acento = verde; else, acento = rojo; end
                col = base * (1 - t) + acento * t;
                pct = sprintf('%.1f %%', 100 * f);
            end
            rectangle(ax, 'Position', [j-0.5, i-0.5, 1, 1], 'FaceColor', col, ...
                'EdgeColor', [0.7 0.7 0.7], 'LineWidth', 0.75);
            text(ax, j, i - 0.12, sprintf('%d', n), 'Color', [1 1 1], 'FontSize', 18, ...
                'FontWeight', 'bold', 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle');
            text(ax, j, i + 0.25, pct, 'Color', [0.85 0.85 0.85], 'FontSize', 10, ...
                'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle');
        end
    end
    hold(ax, 'off');

    disableDefaultInteractivity(ax);
    try ax.Toolbar.Visible = 'off'; catch, end
    ax.Color = fondo;
    ax.XColor = texto;  ax.YColor = texto;
    ax.XLim = [0.5 K+0.5];  ax.YLim = [0.5 K+0.5];
    ax.YDir = 'reverse';
    ax.XTick = 1:K;  ax.XTickLabel = nom;
    ax.YTick = 1:K;  ax.YTickLabel = nom;
    ax.TickLabelInterpreter = 'none';
    ax.TickLength = [0 0];
    ax.FontSize = 13;
    ax.Box = 'on';
    grid(ax, 'off');
    title(ax, 'Matriz de confusion', 'Color', texto, 'FontSize', 16);
    xlabel(ax, 'Movimiento predicho', 'Color', texto);
    ylabel(ax, 'Movimiento real', 'Color', texto);
end