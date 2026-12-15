function st = vadIniciar(rms2)
% VADINICIAR  Estado inicial del detector de actividad (VAD) por energía de ventana.
%   st = vadIniciar()      TIEMPO REAL: el piso de ruido se calibra con las primeras st.nIni ventanas
%                          (supone que la grabación empieza en silencio; ~0.6 s con ventanas de 200 ms / salto 100 ms)
%   st = vadIniciar(rms2)  OFFLINE: rms2 = nv x 2 (RMS de A y B de todas las ventanas);
%                          piso = percentil 20 de cada canal (robusto aunque la palabra empiece pronto)
%   Parámetros ajustables: on / off (umbrales = veces el piso, histéresis), hold (ventanas que se mantiene
%   activo tras caer bajo "off"), alfa (velocidad con que el piso sigue al ruido), nIni.
    st = struct('on', 2.5, 'off', 1.7, 'hold', 2, 'alfa', 0.05, 'nIni', 5, ...
                'piso', [], 'listo', false, 'activo', false, 'cuenta', 0, 'buf', zeros(0, 2));
    if nargin >= 1 && ~isempty(rms2)
        st.piso  = max(prctile(rms2, 20, 1), 1e-9);
        st.listo = true;
    end
end
