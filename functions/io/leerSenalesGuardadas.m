function sen = leerSenalesGuardadas(ruta)
% LEERSENALESGUARDADAS  Devuelve un struct array (nombre, x, fs, cruda, meta) si el .mat fue
% guardado por la app; [] si no (entonces import usa leerArchivoSenal).
%   Reconoce:
%     1) cualquier variable struct (array) con campos x y fs  (p. ej. "senales", de guardarSenales
%        con varias señales y de guardarGrabacionDataset)
%     2) variables sueltas x, fs (+ nombre, cruda, meta opcionales), de guardarSenales con 1 señal
sen = [];
[~, base, ext] = fileparts(ruta);
if ~strcmpi(ext, '.mat'), return; end
try
    S = load(ruta);
catch
    return;
end

nombres = fieldnames(S);
for k = 1:numel(nombres)
    s = S.(nombres{k});
    if isstruct(s) && ~isempty(s) && all(isfield(s, {'x', 'fs'})) ...
            && isnumeric(s(1).x) && isvector(s(1).x) && numel(s(1).x) > 1
        sen = completar(s(:)', base);
        return;
    end
end

if isfield(S, 'x') && isfield(S, 'fs') && isnumeric(S.x) && isvector(S.x) && isscalar(S.fs)
    s = struct('nombre', base, 'x', S.x(:), 'fs', S.fs);
    if isfield(S, 'nombre'), s.nombre = char(S.nombre); end
    if isfield(S, 'cruda'),  s.cruda  = S.cruda;        end
    if isfield(S, 'meta'),   s.meta   = S.meta;         end
    sen = completar(s, base);
end
end

function s = completar(s, base)
% Garantiza los campos que usa el import: nombre, x (columna), fs, cruda, meta.
if ~isfield(s, 'nombre'), [s.nombre] = deal(base); end
if ~isfield(s, 'cruda'),  [s.cruda]  = deal([]);   end
if ~isfield(s, 'meta'),   [s.meta]   = deal([]);   end
for k = 1:numel(s)
    s(k).x = double(s(k).x(:));
    if isempty(s(k).nombre), s(k).nombre = sprintf('%s_%02d', base, k); end
end
end