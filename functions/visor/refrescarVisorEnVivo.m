function refrescarVisorEnVivo(visor, t, Y, tFin, ventana)
% REFRESCARVISORENVIVO  Dibuja la señal limpia en voltios (sin normalizar) de la ventana visible.
    for k = 1:numel(visor.lineas)
        y = Y(:, k);
        [td, yd] = decimarMinMax(t, y, 1000);
        set(visor.lineas{k}, 'XData', td, 'YData', yd);

        % Eje Y autoescalado con simetría respecto a 0 (la señal está sin offset)
        esc = max(abs(y));
        if ~isfinite(esc) || esc < 1e-9, esc = 1e-3; end
        visor.ejes{k}.YLim = [-1 1] * esc * 1.1;

        visor.ejes{k}.XLim = [max(0, tFin - ventana), max(ventana, tFin)];
    end
end