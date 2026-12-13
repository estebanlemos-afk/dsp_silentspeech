function actualizarVentana(visor, sen, t0, ventana, escY, posY)
% ACTUALIZARVENTANA  Ruta rápida: solo cambia XData/YData y límites (sin crear objetos).
%   t0, ventana : segundos      escY : zoom vertical (>=1)      posY : [-1, 1]
    for k = 1:numel(sen)
        s = sen(k);
        n = numel(s.x);
        i0 = max(1, floor(t0 * s.fs) + 1);
        if i0 > n
            set(visor.lineas{k}, 'XData', NaN, 'YData', NaN);
        else
            i1 = min(n, i0 + round(ventana * s.fs) - 1);
            t  = ((i0:i1)' - 1) / s.fs;
            [t, y] = decimarMinMax(t, s.x(i0:i1), 2000);
            % Con pocas muestras visibles se dibujan los puntos; con muchas, solo la línea
            if i1 - i0 + 1 <= 200, mk = 'o'; else, mk = 'none'; end
            set(visor.lineas{k}, 'XData', t, 'YData', y, 'Marker', mk);
        end
        ax = visor.ejes{k};
        ax.XLim = [t0, t0 + ventana];

        c0 = ax.UserData(1);  H = ax.UserData(2);
        mitad = H / escY;
        c = c0 + posY * (H - mitad);
        ax.YLim = [c - mitad, c + mitad];
    end
    drawnow limitrate;
end