classdef EMGClasif
    % EMGCLASIF  Toda la lógica de clasificación EMG en UN archivo (métodos estáticos).
    %   Clasificadores: 'mindist' (mínima distancia) | 'bayes' (gaussiano) | 'knn'.
    %
    %   EMGClasif.clasificar(sen, modelo, cfg, tablaReal)  informe offline (botón Classify)
    %   EMGClasif.crearPredictor(modelo, cfg)              @(seg) 'movimiento' para grabar en vivo
    %   EMGClasif.cargarModelo(ruta)                       lee y valida un modelo .mat
    %   EMGClasif.entrenar(tipo, rutaDataset)              entrena 'mindist', 'bayes' o 'knn'
    %   EMGClasif.cargarEtiquetas(raiz)                    CSV de ventanas -> containers.Map
    %   EMGClasif.extraerLote / caracteristicasVentana / predecir / normalizar / visible

    methods (Static)

        % ------------------------------------------------------------------
        function F = extraerLote(A, B, L, H)
            % RMS, MAV, WL y ZC de TODAS las ventanas a la vez (sin bucle por ventana).
            %   A,B canales completos (N x 1); L largo de ventana; H salto.  F: nVentanas x 8
            if nargin < 3, L = 400; end
            if nargin < 4, H = 200; end
            A = double(A(:));  B = double(B(:));
            nv = floor((numel(A) - L) / H) + 1;
            if nv < 1, F = zeros(0, 8); return; end
            idx = (0:H:(nv-1)*H)' + (1:L);               % nv x L
            F = [featCanal(reshape(A(idx(:)), nv, L)), featCanal(reshape(B(idx(:)), nv, L))];
        end

        function f = caracteristicasVentana(seg)
            % Una ventana 400 x 2 -> 1 x 8 (tiempo real). Reemplaza a extraerCaracteristicasVentanaEMG.
            seg = double(seg);
            if size(seg,2) ~= 2,   error('La ventana debe contener exactamente dos canales.'); end
            if size(seg,1) ~= 400, error('La ventana debe contener 400 muestras (200 ms a 2000 Hz).'); end
            if any(~isfinite(seg(:))), error('La ventana contiene valores no finitos.'); end
            f = EMGClasif.extraerLote(seg(:,1), seg(:,2), 400, 400);
        end

        % ------------------------------------------------------------------
        function e = normalizar(e)
            % Id interno ASCII: "puño" -> "Puno", "extensión" -> "Extension". Vectorizado.
            e = lower(strtrim(string(e)));
            originales = ["ñ", "á", "é", "í", "ó", "ú"];
            reemplazos = ["n", "a", "e", "i", "o", "u"];
            for k = 1:numel(originales)
                e = replace(e, originales(k), reemplazos(k));
            end
            noVacias = strlength(e) > 0;
            e(noVacias) = upper(extractBefore(e(noVacias), 2)) + ...
                extractAfter(e(noVacias), 1);
        end

        function v = visible(e)
            % Nombre para la UI ("Puno" -> "Puño").
            v = string(e);
            v(v == "Puno") = "Puño";
        end

        % ------------------------------------------------------------------
        function [idx, puntaje] = predecir(modelo, F, cfg)
            % Clasifica N ventanas de una vez. F: N x 8 características crudas.
            %   idx: N x 1 (posición en modelo.clases)   puntaje: N x K (menor = mejor)
            if nargin < 3 || isempty(cfg), cfg = struct(); end
            Z = (F - modelo.mu) ./ modelo.sigma;
            switch modelo.tipo
                case 'mindist'
                    puntaje = distancias(Z, modelo.centroides, valor(cfg, 'distancia', 'euclidean'));
                    puntaje(~isfinite(puntaje)) = Inf;
                case 'bayes'
                    puntaje = puntajeBayes(Z, modelo);
                case 'knn'
                    puntaje = puntajeKnn(Z, modelo, valor(cfg, 'distancia', 'euclidean'), valor(cfg, 'k', 5));
                otherwise
                    error('Tipo de modelo "%s" no soportado.', modelo.tipo);
            end
            [~, idx] = min(puntaje, [], 2);
        end

        function f = crearPredictor(modelo, cfg)
            % Handle @(seg) 'Movimiento' para la grabación en vivo (cfg = cfg.clasificador).
            nombres = EMGClasif.visible(modelo.clases(:));
            f = @(seg) char(nombres(EMGClasif.predecir(modelo, EMGClasif.caracteristicasVentana(seg), cfg)));
        end

        % ------------------------------------------------------------------
        function M = cargarModelo(ruta)
            % Lee y valida un modelo (variable "modeloFinal") de cualquier tipo.
            v = whos('-file', ruta);
            if ~any(strcmp({v.name}, 'modeloFinal'))
                error('El archivo no contiene la variable modeloFinal.');
            end
            S = load(ruta, 'modeloFinal');
            M = S.modeloFinal;
            if ~isfield(M, 'tipo'), M.tipo = 'mindist'; end
            M.tipo = char(lower(string(M.tipo)));

            chk(all(isfield(M, {'mu', 'sigma', 'clases'})), 'El modelo tiene campos incompletos.');
            chk(numel(M.mu) == 8 && numel(M.sigma) == 8, 'El modelo debe contener ocho características.');
            chk(all(isfinite(M.mu(:))) && all(isfinite(M.sigma(:))) && all(M.sigma(:) > 0), ...
                'El modelo contiene parámetros inválidos.');
            M.mu = M.mu(:)';  M.sigma = M.sigma(:)';
            M.clases = EMGClasif.normalizar(M.clases(:));
            K = numel(M.clases);

            switch M.tipo
                case 'mindist'
                    chk(isfield(M, 'centroides') && isequal(size(M.centroides), [K 8]) ...
                        && all(isfinite(M.centroides(:))), 'Los centroides no coinciden con las clases.');
                case 'bayes'
                    chk(all(isfield(M, {'medias', 'R', 'logdet', 'logPrior'})) ...
                        && isequal(size(M.medias), [K 8]), 'Modelo Bayes incompleto.');
                case 'knn'
                    chk(all(isfield(M, {'Zent', 'yent'})) && size(M.Zent, 2) == 8 ...
                        && numel(M.yent) == size(M.Zent, 1), 'Modelo kNN incompleto.');
                otherwise
                    error('Tipo de modelo "%s" no soportado.', M.tipo);
            end
        end

        function M = entrenar(tipo, rutaDataset)
            % Entrena 'mindist', 'bayes' o 'knn' con Dataset_Caracteristicas_EMG.mat (X, Y, esTrain).
            % Los tres usan el mismo z-score (media/desviación del entrenamiento).
            % En 'mindist' la distancia (euclidean/cityblock/cosine) se elige al clasificar:
            % los centroides son los mismos para las tres.
            S = load(rutaDataset, 'Dataset_Caracteristicas_EMG');
            D = S.Dataset_Caracteristicas_EMG;
            X  = double(D.X);
            Y  = EMGClasif.normalizar(string(D.Y(:)));
            tr = logical(D.esTrain(:));

            clases = unique(Y);                         % alfabético: Extension Flexion Puno Reposo
            [~, yi] = ismember(Y, clases);
            mu = mean(X(tr,:), 1);
            sg = std(X(tr,:), 0, 1);  sg(sg <= 0) = 1;
            Z  = (X(tr,:) - mu) ./ sg;
            yt = yi(tr);
            K  = numel(clases);

            M = struct('tipo', tipo, 'mu', mu, 'sigma', sg, 'clases', clases, ...
                'Fs', 2000, 'nCaracteristicas', 8, 'ventanaMuestras', 400, 'saltoMuestras', 200, ...
                'fechaEntrenamiento', char(datetime('now')));
            try M.participantesPrueba = unique(string(D.sujeto(logical(D.esPrueba(:))))); catch, end

            switch tipo
                case 'bayes'
                    M.medias = zeros(K, 8);  M.R = zeros(8, 8, K);
                    M.logdet = zeros(K, 1);  M.logPrior = zeros(K, 1);
                    for c = 1:K
                        Zc = Z(yt == c, :);
                        M.medias(c,:)  = mean(Zc, 1);
                        Sc = cov(Zc) + 1e-3 * eye(8);   % regularización
                        M.R(:,:,c)     = chol(Sc);
                        M.logdet(c)    = 2 * sum(log(diag(M.R(:,:,c))));
                        M.logPrior(c)  = log(size(Zc, 1) / size(Z, 1));
                    end
                case 'knn'
                    M.Zent = Z;  M.yent = yt;           % k y distancia se eligen al clasificar
                case 'mindist'
                    M.centroides = zeros(K, 8);         % centroide de cada clase en espacio z-score
                    for c = 1:K
                        M.centroides(c,:) = mean(Z(yt == c, :), 1);
                    end
                otherwise
                    error('entrenar solo admite "mindist", "bayes" o "knn".');
            end
        end

        function tabla = cargarEtiquetas(raiz)
            % Ventanas_Etiquetadas_EMG.csv -> containers.Map (participante -> etiquetas por ventana).
            % Devuelve [] si el CSV no existe.
            tabla = [];
            cand = {fullfile(raiz, 'datasets', 'procesados', 'Ventanas_Etiquetadas_EMG.csv'), ...
                fullfile(raiz, 'datasets', 'Ventanas_Etiquetadas_EMG.csv'), ...
                fullfile(raiz, 'Ventanas_Etiquetadas_EMG.csv')};
            k = find(cellfun(@isfile, cand), 1);
            if isempty(k), return; end
            T = readtable(cand{k}, 'TextType', 'string');
            T = sortrows(T, {'Participante', 'NumeroVentana'});
            [ids, ~, g] = unique(T.Participante, 'stable');
            tabla = containers.Map('KeyType', 'char', 'ValueType', 'any');
            et = EMGClasif.normalizar(T.Etiqueta);
            for i = 1:numel(ids)
                tabla(char(ids(i))) = et(g == i);
            end
        end

        % ------------------------------------------------------------------
        function R = clasificar(sen, modelo, cfg, tablaReal)
            % Clasificación offline de parejas de canales (A,B) -> informe completo.
            %   sen: struct array de señales en parejas consecutivas [A B A B ...]
            %   cfg: struct(tipo, distancia, k)    tablaReal: salida de cargarEtiquetas ([] si no hay)
            % Etiqueta real por ventana: 1) "CSV" 2) "global" (meta.movimiento) 3) sin etiqueta.
            % "Transicion" se excluye (no es clase del modelo).
            if nargin < 4, tablaReal = []; end
            K = constantesEMG();
            L = round(K.ventanaSeg * K.fs);
            H = max(1, round(L * (1 - K.solapePct / 100)));

            if isempty(modelo), error('Primero debes cargar el modelo.'); end
            if ~strcmp(cfg.tipo, modelo.tipo), error('El modelo cargado es "%s", no "%s".', modelo.tipo, cfg.tipo); end
            if isempty(sen) || mod(numel(sen), 2) ~= 0
                error('Selecciona parejas de canales (A y B) de cada participante.');
            end
            if ismember(cfg.tipo, {'mindist', 'knn'}) && (~isfield(cfg, 'distancia') || isempty(cfg.distancia))
                cfg.distancia = 'euclidean';
            end
            if strcmp(cfg.tipo, 'knn') && (~isfield(cfg, 'k') || isempty(cfg.k)), cfg.k = 5; end

            nP = numel(sen) / 2;
            clases = string(modelo.clases(:));
            F = cell(nP, 1);  real = cell(nP, 1);
            nombres = strings(nP, 1);  ids = strings(nP, 1);  fuentes = strings(nP, 1);  nv = zeros(nP, 1);

            for p = 1:nP                                  % 1) características (vectorizado por participante)
                a = sen(2*p-1);  b = sen(2*p);
                if abs(a.fs - K.fs) > 0.5 || abs(b.fs - K.fs) > 0.5
                    error('Participante %d: Fs distinta de %g Hz (remuestrea al importar).', p, K.fs);
                end
                if numel(a.x) ~= numel(b.x), error('Participante %d: canales de distinta longitud.', p); end
                F{p}  = EMGClasif.extraerLote(a.x, b.x, L, H);
                nv(p) = size(F{p}, 1);
                [nombres(p), ids(p), real{p}, fuentes(p)] = etiquetasDelPar(a, p, nv(p), tablaReal);
            end
            Fall = vertcat(F{:});
            if isempty(Fall), error('Las señales son más cortas que una ventana (%d muestras).', L); end

            tic;                                          % 2) una sola llamada para TODAS las ventanas
            [idx, puntaje] = EMGClasif.predecir(modelo, Fall, cfg);
            tPred = toc;
            pred  = clases(idx);
            realV = vertcat(real{:});


            % 3) Evaluacion de las predicciones
            realV = realV(:);
            pred  = pred(:);
            ev = ismember(realV, clases);

            M = metricas(realV(ev), pred(ev), clases);

            % 4) Metricas por participante
            fin = cumsum(nv);
            ini = fin - nv + 1;

            nEv = zeros(nP, 1);
            ac = nan(nP, 1);

            for p = 1:nP
                r = ini(p):fin(p);
                e = ev(r);

                nEv(p) = sum(e);

                if nEv(p) > 0
                    ac(p) = 100 * mean(realV(r(e)) == pred(r(e)));
                end
            end

            % 5) Identificadores de participante por ventana
            idsVentana = repelem(ids(:), nv(:));
            idsVentana = idsVentana(:);

            % 6) Exito en participantes reservados para prueba
            accPrueba = NaN;
            nPrueba = 0;

            if isfield(modelo, 'participantesPrueba') && ...
                    ~isempty(modelo.participantesPrueba)

                esP = ismember(idsVentana, ...
                    string(modelo.participantesPrueba(:))) & ev;

                nPrueba = sum(esP);

                if nPrueba > 0
                    accPrueba = mean(realV(esP) == pred(esP));
                end
            end

            % 7) Construccion de vectores por ventana
            t0 = cell2mat(arrayfun(@(n) ...
                (0:n-1)' * H / K.fs, nv, 'UniformOutput', false));

            t0 = t0(:);

            participantesVentana = repelem(nombres(:), nv(:));
            participantesVentana = participantesVentana(:);

            puntajeMin = min(puntaje, [], 2);
            puntajeMin = puntajeMin(:);

            finVentana = t0 + L / K.fs;

            % 8) Verificacion de dimensiones
            nFilas = numel(pred);

            dimensiones = [ ...
                numel(participantesVentana), ...
                numel(t0), ...
                numel(finVentana), ...
                numel(realV), ...
                numel(pred), ...
                numel(puntajeMin)];

            if any(dimensiones ~= nFilas)
                error('EMGClasif:DimensionesTabla', ...
                    'Error de dimensiones. Predicciones: %d. Variables: %s', ...
                    nFilas, mat2str(dimensiones));
            end

            % 9) Construccion del resultado
            R.nombreClasificador = nombreClasificador(cfg);
            R.nombre = sprintf('%s %s', ...
                R.nombreClasificador, textoExito(M.exactitud));

            R.cfg = cfg;

            R.clases = clases;
            R.clasesVisibles = EMGClasif.visible(clases);

            R.C = M.C;
            R.exactitud = M.exactitud;
            R.precision = M.precision;
            R.recall = M.recall;
            R.f1 = M.f1;
            R.soporte = M.soporte;

            R.nVentanas = nFilas;
            R.nEvaluadas = M.n;
            R.nTransicion = sum(realV == "Transicion");
            R.nSinEtiqueta = sum(realV == "");

            R.exactitudPrueba = accPrueba;
            R.tPred = tPred;

            % Tabla por participante
            R.tablaParticipantes = table( ...
                nombres(:), nEv, round(ac, 1), ...
                'VariableNames', {'Participante', 'Ventanas', 'Exito'});

            % Tabla detallada por ventana
            R.tabla = table( ...
                participantesVentana, t0, finVentana, ...
                realV, pred, puntajeMin, ...
                'VariableNames', ...
                {'Participante', 'Inicio_s', 'Fin_s', 'Real', 'Pred', 'Puntaje'});

            R.lineasParticipantes = cellstr( ...
                compose("%s: %.0f%% (%d)", nombres, ac, nEv));


            R.lineasMovimientos = cell(nP, 1);

            for p = 1:nP
                r = ini(p):fin(p);
                predP = pred(r);

                % Excluir las ventanas clasificadas como reposo
                activas = predP(predP ~= "Reposo");
                if isempty(activas)
                    R.lineasMovimientos{p} = sprintf('%s: MOV. REPOSO', char(nombres(p)));
                    continue;
                end

                % Contar las predicciones de cada movimiento
                [movimientos, ~, grupo] = unique(activas);
                cantidades = accumarray(grupo, 1);

                % Encontrar el movimiento predominante
                maximo = max(cantidades);
                ganadores = movimientos(cantidades == maximo);

                if isscalar(ganadores)
                    movimiento = EMGClasif.visible(ganadores);
                    porcentaje = 100 * maximo / numel(activas);
                    R.lineasMovimientos{p} = sprintf('%s: MOV. %s (%.1f%%)',char(nombres(p)),char(movimiento),porcentaje);

                else

                    ganadores = EMGClasif.visible(ganadores);
                    R.lineasMovimientos{p} = sprintf('%s: MOV. AMBIGUO (%s)',char(nombres(p)), char(strjoin(ganadores, ' / ')));
                end
            end



            res = { ['Clasificador: ' R.nombreClasificador]
                sprintf('Participantes: %d | Ventanas: %d', nP, R.nVentanas)
                sprintf('Evaluadas: %d', M.n)
                ['Éxito global: ' textoExito(M.exactitud)] };
            if nPrueba > 0
                res{end+1} = sprintf('Éxito (solo participantes de prueba): %.1f %% (%d)', 100 * accPrueba, nPrueba);
            end
            res = [res; { sprintf('Transición (excluidas): %d', R.nTransicion)
                sprintf('Sin etiqueta real: %d', R.nSinEtiqueta)

                sprintf(['Etiqueta real: programada %d | CSV %d | ' ...
                'global %d | ninguna %d'], ...
                sum(fuentes == "programada"), ...
                sum(fuentes == "CSV"), ...
                sum(fuentes == "global"), ...
                sum(fuentes == "sin etiqueta"))

                sprintf('Predicción: %.1f ms (%.1f µs/ventana)', 1e3 * tPred, 1e6 * tPred / R.nVentanas) }];
            if any(fuentes == "global")
                res{end+1} = 'AVISO: con etiqueta global el reposo cuenta como error; el % es una cota inferior.';
            end
            R.resumenTexto = res;
        end
    end
end

% ======================= funciones locales (solo visibles aquí) =======================
function f = featCanal(W)
f = [sqrt(mean(W.^2, 2)), mean(abs(W), 2), sum(abs(diff(W, 1, 2)), 2), ...
    sum(W(:, 1:end-1) .* W(:, 2:end) < 0, 2)];
end

function D = distancias(Z, C, metrica)
switch lower(metrica)
    case 'euclidean'
        D = sqrt(max(sum(Z.^2, 2) + sum(C.^2, 2)' - 2 * (Z * C'), 0));
    case 'cityblock'
        D = zeros(size(Z,1), size(C,1));
        for j = 1:size(Z,2)
            D = D + abs(Z(:,j) - C(:,j)');
        end
    case 'cosine'
        Zn = Z ./ max(vecnorm(Z, 2, 2), eps);
        Cn = C ./ max(vecnorm(C, 2, 2), eps);
        D  = 1 - Zn * Cn';
    otherwise
        error('Distancia "%s" no válida. Use cityblock, euclidean o cosine.', metrica);
end
end

function P = puntajeBayes(Z, M)
% Gaussiana multivariada por clase: -log posterior (sin constantes). Sigma_k = R_k' * R_k.
K = numel(M.clases);
P = zeros(size(Z,1), K);
for c = 1:K
    d = (Z - M.medias(c,:)) / M.R(:,:,c);
    P(:,c) = 0.5 * (sum(d.^2, 2) + M.logdet(c)) - M.logPrior(c);
end
end

function P = puntajeKnn(Z, M, metrica, k)
% Votos de los k vecinos, por bloques de 500 ventanas (evita una matriz n x Ntrain enorme).
n = size(Z,1);  K = numel(M.clases);
P = zeros(n, K);
k = min(k, size(M.Zent, 1));
for a = 1:500:n
    b = min(a + 499, n);
    D = distancias(Z(a:b,:), M.Zent, metrica);
    [~, I] = mink(D, k, 2);
    Y = M.yent(I);
    for c = 1:K
        P(a:b, c) = -sum(Y == c, 2);
    end
end
end

function M = metricas(real, pred, clases)
% Matriz de confusión (filas = real, columnas = predicho) y métricas por clase.
K = numel(clases);
[~, ir] = ismember(string(real), clases);
[~, ip] = ismember(string(pred), clases);
ok = ir > 0 & ip > 0;
C  = accumarray([ir(ok) ip(ok)], 1, [K K]);
d  = diag(C);
sop = sum(C, 2);  np = sum(C, 1)';
rec = d ./ sop;   rec(sop == 0) = NaN;
pre = d ./ np;    pre(np  == 0) = NaN;
f1  = 2 * pre .* rec ./ (pre + rec);
n   = sum(C(:));
if n > 0, acc = sum(d) / n; else, acc = NaN; end
M = struct('C', C, 'n', n, 'exactitud', acc, 'precision', pre, 'recall', rec, 'f1', f1, 'soporte', sop);
end

function [nombre, id, real, fuente] = etiquetasDelPar(s, p, nv, tabla)
m = s.meta;  tieneMeta = isstruct(m);
nombre = "Participante " + p;
if tieneMeta && isfield(m, 'nombre') && ~isempty(m.nombre), nombre = string(m.nombre); end
id = nombre;  real = strings(nv, 1);  fuente = "sin etiqueta";

if tieneMeta && isfield(m, 'etiquetasReales') && ...
        numel(m.etiquetasReales) == nv

    real = EMGClasif.normalizar(m.etiquetasReales(:));
    fuente = "programada";
    return;
end

if tieneMeta && all(isfield(m, {'archivo', 'par'})) && isa(tabla, 'containers.Map')
    [~, base] = fileparts(char(m.archivo));
    clave = sprintf('%s_P%02d', base, m.par);
    id = string(clave);
    if isKey(tabla, clave) && numel(tabla(clave)) == nv
        real = tabla(clave);  fuente = "CSV";  return;
    end
end
if tieneMeta && isfield(m, 'movimiento') && ~isempty(m.movimiento) ...
        && ~strcmpi(strtrim(string(m.movimiento)), "sin etiqueta")
    real(:) = EMGClasif.normalizar(m.movimiento);  fuente = "global";
end
end

function s = textoExito(acc)
if isnan(acc), s = 's/etq'; else, s = sprintf('%.1f%%', 100 * acc); end
end

% function s = abreviatura(cfg)
%     d = struct('euclidean', 'Euc', 'cityblock', 'Man', 'cosine', 'Cos');
%     switch cfg.tipo
%         case 'mindist', s = ['MD ' d.(cfg.distancia)];
%         case 'knn',     s = sprintf('kNN%d %s', cfg.k, d.(cfg.distancia));
%         otherwise,      s = 'Bayes';
%     end
% end

function v = valor(cfg, campo, def)
if isfield(cfg, campo) && ~isempty(cfg.(campo)), v = cfg.(campo); else, v = def; end
end

function chk(cond, msg)
if ~cond, error('%s', msg); end
end