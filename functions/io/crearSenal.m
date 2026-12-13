function s = crearSenal(x, fs, nombre, cruda, meta)
% CREARSENAL  Construye el struct estándar de una señal (1 canal).
%   Campos: nombre, x (columna), fs, car (características), cruda (voltios sin procesar o []),
%           meta (datos del participante/grabación o []).
    if nargin < 4, cruda = []; end
    if nargin < 5, meta  = []; end
    x = double(x(:));
    if numel(x) < 2
        error('La señal debe tener al menos 2 muestras.');
    end
    if ~isscalar(fs) || ~isfinite(fs) || fs <= 0
        error('La frecuencia de muestreo debe ser un número mayor que 0.');
    end
    x(isinf(x)) = NaN;
    if all(isnan(x))
        error('La señal no contiene datos válidos.');
    end
    if any(isnan(x))
        x = fillmissing(x, 'linear', 'EndValues', 'nearest');
    end
    if ~isempty(cruda), cruda = double(cruda(:)); end
    s = struct('nombre', char(nombre), 'x', x, 'fs', fs, ...
               'car', caracteristicasSenal(x, fs), 'cruda', cruda, 'meta', meta);
end
