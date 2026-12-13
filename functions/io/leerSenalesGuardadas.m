function sen = leerSenalesGuardadas(ruta)
% Devuelve el struct array "senales" si el .mat fue guardado por la app; [] si no.
    sen = [];
    if ~strcmpi(ruta(end-3:end), '.mat'), return; end
    v = whos('-file', ruta);
    if ~any(strcmp({v.name}, 'senales')), return; end
    S = load(ruta, 'senales');
    s = S.senales;
    if isstruct(s) && all(isfield(s, {'nombre', 'x', 'fs'}))
        sen = s(:)';
    end
end