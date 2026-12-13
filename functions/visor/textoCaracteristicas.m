function t = textoCaracteristicas(s)
% TEXTOCARACTERISTICAS  Cell (columna) con datos del participante (si hay) y características.
    c = s.car;
    t = {
        sprintf('Fs: %g Hz', s.fs)
        sprintf('Muestras: %d', c.N)
        sprintf('Duración: %.3f s', c.duracion)
        sprintf('Mín: %.4g', c.min)
        sprintf('Máx: %.4g', c.max)
        sprintf('Media: %.4g', c.media)
        sprintf('RMS: %.4g', c.rms)
        sprintf('MAV: %.4g', c.mav)
        sprintf('WL: %.4g', c.wl)
        sprintf('ZC: %d', c.zc)
        sprintf('MNF: %.1f Hz', c.mnf)
        sprintf('MDF: %.1f Hz', c.mdf)
    };
    m = s.meta;
    if isstruct(m) && isfield(m, 'nombre')
        t = [{
            sprintf('Participante: %s', m.nombre)
            sprintf('Edad: %d | %s', m.edad, m.genero)
            sprintf('Grabación: %g s', m.duracion)
            sprintf('Clasificador: %s', nombreClasificador(m.clasificador))
            '---'
        }; t];
    end
end
