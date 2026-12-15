function [act, st] = vadEMG(rms2, st)
% VADEMG  Detector de actividad (habla) por energía, con estado. Costo O(1) por ventana.
%   rms2 : n x 2  RMS de cada canal por ventana (columnas 1 y 9 del vector de 16 características)
%   st   : estado de vadIniciar (se devuelve actualizado; en tiempo real se llama ventana a ventana)
%   act  : n x 1 lógico, true = ventana con actividad
%   Regla: razón r = max(RMS ./ piso). Se activa con r >= on, sigue activo mientras r >= off
%   (más "hold" ventanas de gracia). El piso solo se actualiza en silencio.
%   Es EL MISMO algoritmo en entrenamiento, importadas y grabación en vivo.
    n   = size(rms2, 1);
    act = false(n, 1);
    for i = 1:n
        v = rms2(i, :);
        if ~st.listo                                   % calibración (solo tiempo real)
            st.buf = [st.buf; v];
            if size(st.buf, 1) >= st.nIni
                st.piso  = max(median(st.buf, 1), 1e-9);
                st.listo = true;
            end
            continue;
        end
        r = max(v ./ st.piso);
        if ~st.activo
            if r >= st.on
                st.activo = true;  st.cuenta = st.hold;
            end
        elseif r >= st.off
            st.cuenta = st.hold;
        else
            st.cuenta = st.cuenta - 1;
            if st.cuenta <= 0, st.activo = false; end
        end
        if ~st.activo
            st.piso = (1 - st.alfa) * st.piso + st.alfa * max(v, 1e-9);
        end
        act(i) = st.activo;
    end
end
