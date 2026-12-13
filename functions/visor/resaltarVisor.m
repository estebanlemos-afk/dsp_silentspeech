function resaltarVisor(visor, visibles, seleccion)
% RESALTARVISOR  Colorea en naranja las señales seleccionadas en la lista.
    base    = [0 0.447 0.741];
    resalte = [0.93 0.49 0.19];
    gris    = [0.6 0.6 0.6];
    for k = 1:numel(visibles)
        if ismember(visibles(k), seleccion)
            c = resalte;  w = 2;  borde = resalte;  lw = 1.5;
        else
            c = base;     w = 1;  borde = gris;     lw = 0.5;
        end
        set(visor.lineas{k}, 'Color', c, 'MarkerFaceColor', c, ...
            'MarkerEdgeColor', c, 'LineWidth', w);
        ax = visor.ejes{k};
        ax.XColor = borde;  ax.YColor = borde;  ax.LineWidth = lw;
    end
end
