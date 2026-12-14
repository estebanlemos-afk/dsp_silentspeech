function t = textoCaracteristicas(s)
% TEXTOCARACTERISTICAS  Cell (columna) con datos del sujeto (si hay) y características.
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
        sprintf('PF: %.1f Hz', c.pf)
        sprintf('BPR: %.2f', c.bpr)
    };
    m = s.meta;
    if isstruct(m) && all(isfield(m, {'sujeto', 'canal', 'edad', 'genero'}))
        enc = {sprintf('Sujeto: %s | %s', m.sujeto, m.canal)};
        if isfield(m, 'palabra'),   enc{end+1,1} = sprintf('Actividad: %s', m.palabra); end
        enc{end+1,1} = sprintf('Edad: %d | %s', m.edad, m.genero);
        if isfield(m, 'duracion'),  enc{end+1,1} = sprintf('Grabación: %g s', m.duracion); end
        enc{end+1,1} = '---';
        t = [enc; t];
    elseif isstruct(m) && isfield(m, 'nombre')              % archivos antiguos
        t = [{
            sprintf('Participante: %s', m.nombre)
            sprintf('Edad: %d | %s', m.edad, m.genero)
            sprintf('Grabación: %g s', m.duracion)
            '---'
        }; t];
    end
end
