
function [items, detalle] = clasificarDatasetImportado( ...
    sg, modelo, metrica, movimientoReal)

% Clasifica todas las ventanas de un dataset importado.
% Dos canales, 400 muestras, salto de 200 muestras.

Fs = 2000;
L = 400;
H = 200;

if mod(numel(sg),2)~=0
    error('El dataset debe contener parejas de canales.');
end

if isempty(modelo)
    error('Primero debes cargar el modelo.');
end

% Normalizar etiqueta real
movimientoReal = normalizarEtiqueta(movimientoReal);

nPares = numel(sg)/2;
nVentanas = zeros(nPares,1);

% Verificar señales y contar ventanas
for p = 1:nPares

    ia = 2*p-1;
    ib = 2*p;

    if sg(ia).fs~=Fs || sg(ib).fs~=Fs
        error('Participante %d: Fs incorrecta.',p);
    end

    if numel(sg(ia).x)~=numel(sg(ib).x)
        error('Participante %d: canales de distinta longitud.',p);
    end

    n = numel(sg(ia).x);

    nVentanas(p) = floor((n-L)/H)+1;

end

total = sum(nVentanas);

if total<=0
    error('No hay ventanas suficientes.');
end

% Reservar resultados
items = cell(total+1,1);

items{1} = sprintf( ...
    'DISTANCIA: %s | TOTAL: %d VENTANAS', ...
    nombreDistancia(metrica),total);

participantes = strings(total,1);
predicciones = strings(total,1);

inicio_s = zeros(total,1);
fin_s = zeros(total,1);

distMinima = zeros(total,1);

Ftotal = zeros(total,8);
Dtotal = zeros(total,numel(modelo.clases));

fila = 0;

% Clasificar cada participante
for p = 1:nPares

    ia = 2*p-1;
    ib = 2*p;

    A = double(sg(ia).x(:));
    B = double(sg(ib).x(:));

    % Identificar participante
    meta = sg(ia).meta;

    if isstruct(meta) && isfield(meta,'nombre') ...
            && ~isempty(meta.nombre)

        nombreP = string(meta.nombre);

    else

        nombreP = "Participante "+p;

    end

    for w = 1:nVentanas(p)

        i1 = (w-1)*H+1;
        i2 = i1+L-1;

        % Construir ventana de dos canales
        seg = [A(i1:i2),B(i1:i2)];

        % Clasificador de minima distancia
        [mov,D,F] = clasificadorMinimaDistancia( ...
            modelo,seg,metrica);

        mov = normalizarEtiqueta(mov);

        fila = fila+1;

        t0 = (i1-1)/Fs;
        t1 = (i1-1+L)/Fs;

        participantes(fila) = nombreP;
        predicciones(fila) = mov;

        inicio_s(fila) = t0;
        fin_s(fila) = t1;

        distMinima(fila) = min(D);

        Ftotal(fila,:) = F;
        Dtotal(fila,:) = D;

        % Registro para el panel derecho
        items{fila+1} = sprintf( ...
            '%s | %.2f-%.2f s | Real: %s | Pred: %s', ...
            nombreP,t0,t1,movimientoReal,mov);

    end

end

% Tabla de resultados y diagnostico
detalle = table( ...
    participantes,inicio_s,fin_s, ...
    repmat(string(movimientoReal),total,1), ...
    predicciones,distMinima, ...
    'VariableNames',{ ...
    'Participante','Inicio_s','Fin_s', ...
    'MovimientoReal','Prediccion','DistanciaMinima'});

% Conservar las ocho caracteristicas
nombresF = {'RMS_A','MAV_A','WL_A','ZC_A', ...
            'RMS_B','MAV_B','WL_B','ZC_B'};

for k = 1:8
    detalle.(nombresF{k}) = Ftotal(:,k);
end

% Conservar distancias a cada centroide
clases = string(modelo.clases(:));

for k = 1:numel(clases)

    nombre = matlab.lang.makeValidName( ...
        ['Dist_' char(clases(k))]);

    detalle.(nombre) = Dtotal(:,k);

end

end

% ==========================================
% FUNCIONES AUXILIARES
% ==========================================

function e = normalizarEtiqueta(e)

e = strtrim(string(e));

switch lower(e)

    case {"puno","puño"}
        e = "Puño";

    case {"extension","extensión"}
        e = "Extension";

    case {"flexion","flexión"}
        e = "Flexion";

    case "reposo"
        e = "Reposo";

end

e = char(e);

end

function nombre = nombreDistancia(m)

switch lower(m)

    case 'cityblock'
        nombre = 'Manhattan';

    case 'euclidean'
        nombre = 'Euclidiana';

    case 'cosine'
        nombre = 'Coseno';

    otherwise
        nombre = m;

end

end
