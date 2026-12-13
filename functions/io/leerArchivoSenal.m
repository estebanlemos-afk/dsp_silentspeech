function d = leerArchivoSenal(ruta)
% LEERARCHIVOSENAL  Lee un dataset (.mat, .csv, .txt, .wav/.flac/.mp3) y deduce la Fs.
%
%   d.X          matriz N x C (una columna por canal de señal)
%   d.fs         frecuencia de muestreo (NaN solo si no se pudo deducir)
%   d.canales    string 1 x C
%   d.nombre     nombre del archivo sin extensión
%   d.etiquetas  columna "class/label" si el archivo la trae (para el clasificador)
%
%   Orden de deducción de la Fs:
%     1) campo fs dentro del archivo (p. ej. datos.fs en los .mat)
%     2) vector de tiempo (variable tt en .mat, primera columna en .csv/.txt)
%     3) NaN -> la app pregunta al usuario

    PREF_MAT = ["logconv", "lograw", "x"];    % variable a importar en .mat (voltajes primero)

    [~, nombre, ext] = fileparts(ruta);
    d = struct('X', [], 'fs', NaN, 'canales', strings(1,0), ...
               'nombre', string(nombre), 'etiquetas', [],'esADC',[]);
    hdr = strings(1,0);
    t   = [];

    switch lower(ext)
        case {'.wav', '.flac', '.mp3'}
            [X, d.fs] = audioread(ruta);
        case '.mat'
            [X, hdr, t, d.fs] = leerMat(ruta, PREF_MAT);
        case {'.csv', '.txt'}
            [X, hdr] = leerTabla(ruta);
        otherwise
            error('Formato "%s" no soportado.', ext);
    end

    if isempty(X), error('El archivo está vacío.'); end
    X = double(X);

    % Orientación: canales x muestras -> muestras x canales
    if isempty(hdr) && size(X,1) < size(X,2) && size(X,1) <= 64
        X = X.';
    end
    if numel(hdr) ~= size(X,2), hdr = strings(1,0); end

    % Columnas especiales identificadas por el encabezado
    if ~isempty(hdr)
        esEtq = coincide(hdr, '^(class|label|clase|etiqueta)$');
        if any(esEtq)
            d.etiquetas = X(:, find(esEtq, 1));
            X(:, esEtq) = [];  hdr(esEtq) = [];
        end
        esT = coincide(hdr, '^(time|tiempo|tt|t|t_s|t_ms)$');
        if any(esT)
            if isempty(t), t = X(:, find(esT, 1)); end
            X(:, esT) = [];  hdr(esT) = [];
        end
    end

    % Sin encabezado: ¿la primera columna es un vector de tiempo regular?
    if isempty(t) && size(X,2) > 1 && esTiempo(X(:,1))
        t = X(:,1);  X(:,1) = [];
        if ~isempty(hdr), hdr(1) = []; end
    end
    if isempty(X), error('No se encontraron columnas de señal.'); end

    % Fs a partir del vector de tiempo
    if isnan(d.fs) && ~isempty(t)
        dt = diff(t(:));  dt = dt(dt > 0);
        if ~isempty(dt)
            m = median(dt);
            if all(t == round(t)) && m >= 1
                d.fs = 1000 / m;      % tiempo entero con paso >= 1 -> milisegundos
            else
                d.fs = 1 / m;         % tiempo en segundos
            end
        end
    end

    % Detectar columnas que parecen cuentas ADC (enteros): la app preguntará la escala
    d.esADC = false(1, size(X,2));
    for k = 1:size(X,2)
        c = X(isfinite(X(:,k)), k);
        d.esADC(k) = ~isempty(c) && all(c == round(c)) && numel(unique(c)) > 2;
    end

    % Nombres de canal
    if numel(hdr) == size(X,2)
        d.canales = hdr;
    else
        d.canales = "Canal " + (1:size(X,2));
    end
    d.X = X;

end

% ---------------------------------------------------------------------
function [X, hdr, t, fs] = leerMat(ruta, pref)
    S = load(ruta);
    campos = fieldnames(S);
    hdr = strings(1,0);  t = [];  X = [];  tn = "";

    % Metadatos: struct "datos" o cualquier struct que tenga el campo fs
    meta = struct();
    if isfield(S, 'datos') && isstruct(S.datos) && ~isempty(S.datos)
        meta = S.datos(1);
    else
        for k = 1:numel(campos)
            v = S.(campos{k});
            if isstruct(v) && ~isempty(v) && isfield(v, 'fs')
                meta = v(1);  break;
            end
        end
    end
    fs = escalarPositivo(meta, ["fs", "Fs", "FS"]);
    if isnan(fs)
        fs = escalarPositivo(S, ["fs", "Fs", "FS", "fsample", "SamplingRate"]);
    end
    if isfield(meta, 'names') && (iscell(meta.names) || ischar(meta.names) || isstring(meta.names))
        hdr = reshape(string(meta.names), 1, []);
    end

    % Vector de tiempo (tt)
    for nt = ["tt", "t", "time", "tiempo"]
        if isfield(S, nt) && isnumeric(S.(nt)) && isvector(S.(nt)) && numel(S.(nt)) > 1
            t = double(S.(nt)(:));  tn = nt;  break;
        end
    end

    % Matriz de señal: variables preferidas; si no, la numérica más grande
    for p = pref
        if isfield(S, p) && isnumeric(S.(p)) && ~isscalar(S.(p))
            X = S.(p);  break;
        end
    end
    if isempty(X)
        tam = 0;
        for k = 1:numel(campos)
            v = S.(campos{k});
            if strcmp(campos{k}, tn), continue; end
            if isnumeric(v) && ismatrix(v) && numel(v) > max(tam, 1)
                X = v;  tam = numel(v);
            end
        end
    end
    if isempty(X), error('El archivo .mat no contiene ninguna matriz de señal.'); end
end

% ---------------------------------------------------------------------
function [X, hdr] = leerTabla(ruta)
    X = readmatrix(ruta);
    hdr = strings(1,0);
    try
        v = string(detectImportOptions(ruta).VariableNames);
    catch
        v = strings(1,0);
    end
    keep = any(isfinite(X), 1);                  % descarta columnas no numéricas
    if numel(v) == size(X,2), v = v(keep); else, v = strings(1,0); end
    X = X(:, keep);
    if ~isempty(v) && ~all(~cellfun('isempty', regexp(cellstr(v), '^Var\d+$', 'once')))
        hdr = v;                                 % encabezado real (no "Var1, Var2...")
    end
end

% ---------------------------------------------------------------------
function v = escalarPositivo(s, nombres)
    v = NaN;
    for n = nombres
        if isfield(s, n) && isnumeric(s.(n)) && isscalar(s.(n)) && isfinite(s.(n)) && s.(n) > 0
            v = double(s.(n));  return;
        end
    end
end

function m = coincide(hdr, patron)
    m = ~cellfun('isempty', regexpi(cellstr(hdr), patron, 'once'));
end

function ok = esTiempo(c)
    dt = diff(c(:));
    m  = median(dt);
    ok = numel(c) > 2 && m > 0 && all(dt >= 0) && mean(abs(dt - m) <= 1e-2 * m) >= 0.9;
end
