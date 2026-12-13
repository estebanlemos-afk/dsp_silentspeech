function [ok, destino] = guardarSenales(sen, carpeta)
% GUARDARSENALES  Guarda una o varias señales (struct array) en .mat o .csv.
%   .mat  una señal: variables x, fs, nombre  |  varias: struct array "senales"
%   .csv  un archivo por señal, columnas t_s y amplitud (reimportable con Fs)
    ok = false;  destino = '';
    if isempty(sen), return; end
    if isscalar(sen)
        sugerido = matlab.lang.makeValidName(sen.nombre);
    else
        sugerido = 'senales_seleccionadas';
    end
    [f, p, idx] = uiputfile({'*.mat', 'MAT-file (*.mat)'; '*.csv', 'CSV (*.csv)'}, ...
        'Guardar señal(es)', fullfile(carpeta, [sugerido '.mat']));
    if isequal(f, 0), return; end
    [~, base] = fileparts(f);

    if idx == 1
        destino = fullfile(p, [base '.mat']);
        if isscalar(sen)
            x = sen.x;  fs = sen.fs;  nombre = sen.nombre; %#ok<NASGU>
            cruda = sen.cruda;  meta = sen.meta; %#ok<NASGU>
            save(destino, 'x', 'fs', 'nombre', 'cruda', 'meta');
        else
            senales = rmfield(sen, 'car'); %#ok<NASGU>
            save(destino, 'senales');
        end
    else
        destino = p;
        for k = 1:numel(sen)
            if isscalar(sen), nom = base; else, nom = sprintf('%s_%02d', base, k); end
            t = (0:numel(sen(k).x)-1)' / sen(k).fs;
            tab = table(t, sen(k).x, 'VariableNames', {'t_s', 'amplitud'});
            if ~isempty(sen(k).cruda), tab.cruda_V = sen(k).cruda; end
            writetable(tab, fullfile(p, [nom '.csv']));
        end
    end
    ok = true;
end
